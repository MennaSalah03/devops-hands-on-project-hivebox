[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/MennaSalah03/devops-hands-on-project-hivebox/badge)](https://scorecard.dev/viewer/?uri=github.com/MennaSalah03/devops-hands-on-project-hivebox)
![CI](https://github.com/MennaSalah03/devops-hands-on-project-hivebox/actions/workflows/hivebox-ci.yml/badge.svg)
![Python 3.12](https://img.shields.io/badge/python-3.12-3776AB?logo=python&logoColor=white)

# HiveBox - DevOps End-to-End Hands-On Project

<!-- <p align="center">
<a href="https://devopsroadmap.io/projects/hivebox" style="display: block; padding: .5em 0; text-align: center;">
<img alt="HiveBox - DevOps End-to-End Hands-On Project" border="0" width="90%" src="https://devopsroadmap.io/img/projects/hivebox-devops-end-to-end-project.png" />
</a>
</p> -->

HiveBox is a containerized environmental telemetry service that ingests real-time global temperature data from the [openSenseMap API](https://github.com/sensebox/openSenseMap-API/tree/master), caches it for low-latency reads, and archives historical snapshots in an S3-compatible storage.

The Goal: Rather than stopping at a working API, HiveBox is engineered to solve the operational problems of running a backend service in production decoupling client requests from slow upstream APIs, validating data freshness via Kubernetes readiness probes (/readyz), exposing Prometheus metrics, and automating the path from commit to cluster through security-scanned CI/CD pipelines.

> **Scope:** everything here runs locally as a development environment. It is designed with production in mind, but nothing is deployed to a real cloud.

If you are attempting to do this project or a similar one, I have compiled most of the resources that helped me throughout my journey, you can find it in the `docs/RESOURCES.md` file or [here](https://github.com/MennaSalah03/devops-hands-on-project-hivebox/blob/main/docs/RESOURCES.md)


Architecture diagram:

```mermaid
flowchart LR
    Client([Client])
    OSM[(openSenseMap API)]
    TF[Terraform]

    subgraph Kind [KIND cluster]
        Ingress[Traefik Ingress]
        App[HiveBox API<br/>FastAPI]
        Prom[Prometheus]
        Graf[Grafana]
    end

    subgraph Floci [Floci - local AWS emulator]
        Cache[(ElastiCache<br/>Valkey)]
        S3[(S3 bucket)]
    end

    Client -->|HTTP| Ingress
    Ingress --> App
    Ingress --> Graf
    App <-->|read / write cache| Cache
    App -->|store JSON snapshots| S3
    App -->|fetch on cache miss| OSM
    Prom -->|scrape /metrics| App
    Graf -->|PromQL| Prom
    TF -.->|provisions| Cache
    TF -.->|provisions| S3
```


## Repository structure:

```
.
├── docs
│   ├── DEVLOG.md
│   └── RESOURCES.md
├── infra
│   ├── envs
│   │   ├── dev
│   │   │   ├── main.tf
│   │   │   └── provider.tf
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
├── Makefile
├── docker-compose.yaml
├── Dockerfile
├── pyproject.toml
├── README.md
└── uv.lock
```

## Tech Stack:
- Backend: Python 3.12, FastAPI
- Package Manager: uv
- Testing: Pytest, unittest
- Cache: Floci ElastiCache on Kubernetes, Valkey in Docker Compose
- Storage: Floci S3 on Kubernetes, MinIO in Docker Compose
- Ingress: Traefik
- CI/CD: GitHub Actions
- Observability: Prometheus, Grafana
- Infrastructure as Code: Terraform with Floci (AWS)
- Security: OpenSSF Scorecard
- Linting: Ruff, Hadolint
- Orchestration: Kubernetes
- Registry: GitHub Container Registry (ghcr.io)

## Design Decisions

**Liveness and readiness check different things**
Liveness calls `/version`, so it only asks whether the process responds.
Readiness calls `/readyz`, which checks cache and storage freshness and sensor
health. A dependency problem takes a pod out of traffic without restarting it,
since a restart wouldn't fix it.
*Trade-off:* all replicas share these dependencies, so they can all become
unready at once.

**Storage backends are swappable through configuration**
The app uses the MinIO SDK against the S3 API, so moving from MinIO to Floci S3
only required new environment variables, not new code.
*Trade-off:* it relies on S3-compatible features only.

**`latest` means "passed a deployment test"**
CI publishes a versioned image. CD deploys that same image to a temporary kind
cluster and tags it `latest` only if the smoke tests pass (on version tags).
*Trade-off:* a slower pipeline, and it doesn't prove behaviour in a long-running
environment.


## How to Use the App

### Run on Kubernetes (recommended)

Runs the whole app locally on a kind cluster, with [Floci](https://floci.io) emulating storage and cache. No cloud account needed.

**Prerequisites:** Docker, [kind](https://kind.sigs.k8s.io/), kubectl, [Helm](https://helm.sh/), [Terraform](https://developer.hashicorp.com/terraform/install) and make.

```bash
git clone https://github.com/MennaSalah03/devops-hands-on-project-hivebox.git
cd devops-hands-on-project-hivebox
make setup
```

Type `yes` when Terraform asks for confirmation. Then open:

| Service | URL |
|---|---|
| API | http://localhost:8000/version |
| API docs | http://localhost:8000/docs |
| Grafana | http://grafana.localhost:8000 |

**After changing the code:**

```bash
make deploy
```

**To know what's wrong**

```bash
kubectl get pods
kubectl logs deployment/hivebox
docker logs floci --tail 40
```

**Clean up:**
Destroy the created infrastructure, floci service and the cluster we created.

```bash
terraform -chdir=infra/envs/dev destroy   # needs Floci running
docker rm -f floci
kind delete cluster --name dev
```


### Local development
You can try things out locally, but you need [uv](https://docs.astral.sh/uv/getting-started/installation/) and Docker.

```bash
uv sync                      # install dependencies
uv run pytest                # run tests
docker compose up --build    # build and run with Docker Compose
```
Note that the endpoints are not exactly the same as the kubernetes deployment. That's because my docker compose configuration mapped port 8080 because I was testing with docker compose and kubernetes at the same time without having to shut one down to use the other. Also, the Grafana dashboard can be accessed at port 3000.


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

**Example**
```bash
$ curl http://localhost:8000/temperature
```
```json
{"average_temperature":6.370246457366195,"status":"Too Cold","timestamp":"2026-12-29T21:12:53.105345+00:00","total_boxes":56971,"accessible_boxes":56766}
```