from prometheus_client import Counter, Gauge, Histogram, make_asgi_app

TEMPERATURE_GAUGE = Gauge(
    "hivebox_temperature_average_celsius",
    "The most recent average temperature fetched from openSenseMap"
)

TEMPERATURE_REQUEST_LATENCY = Histogram(
    "hivebox_temperature_request_duration_in_seconds",
    "Time spent getting and processing temperature data from all sense boxes",
    buckets=(10.0, 15.0, 20.0)
)   

CACHE_HIT_COUNT = Counter(
    name="hivebox_cache_hits_total",
    documentation="Total number of /temperature cache hits",
    labelnames=["endpoint"]
)

metrics_app = make_asgi_app()