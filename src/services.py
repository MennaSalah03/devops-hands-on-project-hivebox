import io
import json

import redis.asyncio as redis
import structlog
from minio import Minio

from config import config

logger = structlog.get_logger()

valkey_client = redis.from_url(config.valkey_url, decode_responses=True)

minio_client = Minio(
    config.minio_endpoint,
    access_key=config.minio_access_key,
    secret_key=config.minio_secret_key,
    secure=False  # HTTP
)

async def save_to_cache(payload: dict) -> None:
    try:
        await valkey_client.set("temperature", json.dumps(payload), ex=config.expiration_time)
    except redis.RedisError as e:
        logger.error("valkey_write_failed", key="temperature", error=str(e))
        raise
    logger.info("valkey_write_ok", key="temperature", ttl=config.expiration_time)


# save to MinIO bucket
def save_to_storage(payload: dict) -> None:
    data = json.dumps(payload).encode("utf-8")
    object_name = f"temperature_{payload['timestamp']}.json"
    try:
        minio_client.put_object(
            bucket_name=config.minio_bucket,  # was hardcoded
            object_name=object_name,
            data=io.BytesIO(data),
            length=len(data),
            content_type="application/json",
        )
    except Exception as e:
        logger.error("minio_write_failed", bucket=config.minio_bucket,
                     object=object_name, error=str(e))
        raise
    logger.info("minio_write_ok", bucket=config.minio_bucket,
                object=object_name, size=len(data))