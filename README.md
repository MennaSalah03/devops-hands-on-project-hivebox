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

> **Scope:** everything here runs locally as a development environment. It is designed with production in mind, but nothing is deployed to a real cloud.

If you are attempting to do this project or a similar one, I have compiled most of the resources that helped me throughout my journey, you can find it in the `docs/RESOURCES.md` file or [here](https://github.com/MennaSalah03/devops-hands-on-project-hivebox/blob/main/docs/RESOURCES.md)


The target architecture of the project:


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
├── infra
│   ├── envs
│   │   ├── dev
│   │   │   ├── main.tf
│   │   │   ├── provider.tf
│   │   │   ├── terraform.tfstate
│   │   │   └── terraform.tfstate.backup
│   │   └── prod
│   └── modules
│       ├── main.tf
│       ├── output.tf
│       └── variables.tf
├── k8s_manifests
│   ├── base
│   │   ├── grafana-ingress.yaml
│   │   ├── hivebox-configmap.yaml
│   │   ├── hivebox-deployment.yaml
│   │   ├── hivebox-ingress.yaml
│   │   ├── hivebox-service.yaml
│   │   ├── kustomization.yaml
│   │   ├── minio.yaml
│   │   ├── observability.yaml
│   │   ├── prometheus.yml
│   │   └── valkey.yaml
│   ├── kind.yaml
│   ├── overlays
│   │   ├── dev
│   │   │   └── kustomization.yaml
│   │   └── prod
│   │       └── kustomization.yaml
│   └── traefik-values.yaml
├── Makefile
├── pyproject.toml
├── README.md
├── src
│   ├── config.py
│   ├── logging_config.py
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
- Ingress: Traefik
- CI/CD: GitHub Actions
- Observability: Prometheus, Grafana
- Infrastructure as Code: Terraform, with Floci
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
 
### Run on Kubernetes (kind)
Needs Docker, kind, kubectl and Helm.
 
```bash
kind create cluster --config k8s_manifests/kind.yaml
 
helm repo add traefik https://traefik.github.io/charts
helm repo update
helm install traefik traefik/traefik -n traefik --create-namespace -f k8s_manifests/traefik-values.yaml
 
kubectl create secret generic hivebox-secret \
  --from-literal=MINIO_ACCESS_KEY=hivebox-minio \
  --from-literal=MINIO_SECRET_KEY=MINIO_h1veb0x \
  --dry-run=client -o yaml | kubectl apply -f -
 
kubectl apply -k k8s_manifests/overlays/dev
kubectl get pods,svc,ingress -A
```

| Service | URL |
|---|---|
| API | http://localhost:8000 |
| API docs | http://localhost:8000/docs |
| Grafana | http://grafana.localhost:8000 |


```bash
docker run -d --name floci -p 4566:4566 \
  -v /var/run/docker.sock:/var/run/docker.sock -u root \
  -e FLOCI_HOSTNAME=floci floci/floci:latest
docker network connect kind floci
 
cd infra/envs/dev
terraform init
terraform plan
terraform apply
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

