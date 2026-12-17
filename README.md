[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/MennaSalah03/devops-hands-on-project-hivebox/badge)](https://scorecard.dev/viewer/?uri=github.com/MennaSalah03/devops-hands-on-project-hivebox)
![CI](https://github.com/MennaSalah03/devops-hands-on-project-hivebox/actions/workflows/hivebox-ci.yml/badge.svg)
![Python 3.12](https://img.shields.io/badge/python-3.12-3776AB?logo=python&logoColor=white)

# HiveBox - DevOps End-to-End Hands-On Project

<!-- <p align="center">
<a href="https://devopsroadmap.io/projects/hivebox" style="display: block; padding: .5em 0; text-align: center;">
<img alt="HiveBox - DevOps End-to-End Hands-On Project" border="0" width="90%" src="https://devopsroadmap.io/img/projects/hivebox-devops-end-to-end-project.png" />
</a>
</p> -->

HiveBox is a containerized environmental telemetry service that ingests real-time global temperature data from the [openSenseMap API](https://github.com/sensebox/openSenseMap-API/tree/master), caches it in Valkey for low-latency reads, and archives historical snapshots to MinIO.

The Goal: Rather than stopping at a working API, HiveBox is engineered to solve the operational problems of running a backend service in production decoupling client requests from slow upstream APIs, validating data freshness via Kubernetes readiness probes (/readyz), exposing Prometheus metrics, and automating the path from commit to cluster through security-scanned CI/CD pipelines.

If you are attempting to do this project or a similar one, I have compiled most of the resources that helped me throughout my journey, you can find it in the `docs/RESOURCES.md` file or [here](https://github.com/MennaSalah03/devops-hands-on-project-hivebox/blob/main/docs/RESOURCES.md)

The final architecture of the project:


```mermaid
flowchart LR
    Client([Client])
    Dev([Developer / CI])
    OSM[(openSenseMap API)]

    subgraph Deploy [Deploy time]
        Base[kustomize base]
        Overlay[overlays dev / prod]
    end

    subgraph K8s [Kubernetes Cluster]
        Ingress[Ingress]
        App[HiveBox API<br/>FastAPI]
        Valkey[(Valkey<br/>Cache)]
        MinIO[(MinIO<br/>Object Storage)]
        Prom[Prometheus]
        Graf[Grafana<br/>Dashboard]
    end

    Client -->|HTTP| Ingress
    Ingress -->|"/temperature, /readyz, /version"| App
    App <-->|"read / write cache"| Valkey
    App -->|"fetch on cache miss"| OSM
    App -->|"put_object: raw JSON payload"| MinIO
    Prom -->|"scrape /metrics"| App
    Graf -->|PromQL| Prom

    Dev -->|"kubectl apply -k"| Overlay
    Base -.-> Overlay
    Overlay -.->|renders manifests| K8s
```

## Repository structure:

```
.
├── docker-compose.yaml
├── Dockerfile
├── docs
│   ├── DEVLOG.md
│   └── RESOURCES.md
├── .github
│   └── workflows
│       ├── hivebox-cd.yml
│       ├── hivebox-ci.yml
│       └── scorecard.yml
├── .gitignore
├── k8s_manifests
│   ├── base
│   │   ├── hivebox-configmap.yaml
│   │   ├── hivebox-deployment.yaml
│   │   ├── hivebox-ingress.yaml
│   │   ├── hivebox-service.yaml
│   │   ├── kustomization.yaml
│   │   ├── minio.yaml
│   │   └── valkey.yaml
│   ├── kind.yaml
│   └── overlays
│       ├── dev
│       │   └── kustomization.yaml
│       └── prod
│           └── kustomization.yaml├── pyproject.toml
├── README.md
├── src
│   ├── config.py
│   ├── main.py
│   ├── metrics.py
│   ├── services.py
│   └── temperature.py
├── tests
│   ├── conftest.py
│   ├── __init__.py
│   ├── test_integration_app.py
│   └── test_unit_app.py
└── uv.lock
```

## Tech Stack:
- Backend: Python 3.12, FastAPI
- Package Manager: uv
- Testing: Pytest, unittest
- Cache: Valkey
- Storage: MinIO
- CI/CD: GitHub Actions
- Observability: Prometheus
- Security: OpenSSF Scorecard
- Linting: Ruff, Hadolint
- Orchestration: Kubernetes
- Registry: GitHub Container Registry (ghcr.io)

### How to Use the App
For developer local setup:
1. Install [uv](https://docs.astral.sh/uv/getting-started/installation/#standalone-installer) if not already installed.
2. Install dependencies:
```bash
uv sync
```
1. Run Tests using pytest:
```bash
uv run pytest
```
3. Build app and run the containers using docker compose:
```bash
docker compose up --build
```


```
kubectl scale deployment hivebox --replicas=0
kubectl apply -k k8s_manifests/overlays/dev
kubectl get pods,svc,endpoints
kubectl port-forward svc/hivebox-service 8000:80
pkill -f "port-forward"

kubectl create secret generic hivebox-secret \
  --from-literal=MINIO_ACCESS_KEY=minioadmin \
  --from-literal=MINIO_SECRET_KEY=minioadmin \
  --dry-run=client -o yaml | kubectl apply -f -
```

### App's API Endpoints:
**`GET` endpoints:**
- `/`: redirected to `/readyz`
- `/version`: RetuReturns the running APP_VERSION (dev, sha-\<hash\>, or SemVer tag).
- `/temperature`: Returns cached global average temperature, status, and timestamp
- `/metrics`: Exposes Prometheus metrics (request counter, average temperature gauge, fetch interval).
- `/readyz`: Kubernetes readiness probe—verifies Valkey freshness, MinIO freshness, and sensor health ratio (200 or 503).

**`POST` endpoints:**
- `/cache`: Triggers an on-demand refresh of the Valkey cache
- `/store`: Archives the current temperature snapshot to MinIO

