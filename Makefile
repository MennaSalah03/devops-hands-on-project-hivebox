# Makefile (repo root)
IMAGE   = ghcr.io/mennasalah03/hivebox:dev
CLUSTER = dev
K8S     = k8s_manifests
KUBECTL = kubectl --context kind-$(CLUSTER)

.PHONY: setup cluster traefik floci infra secret build apply deploy

setup: cluster traefik floci infra secret build apply

# Create cluster if not created
cluster:
	kind get clusters | grep -qx $(CLUSTER) || kind create cluster --config $(K8S)/kind.yaml

traefik:
	helm repo add traefik https://traefik.github.io/charts --force-update
	helm upgrade --install traefik traefik/traefik --kube-context kind-$(CLUSTER) \
	  -n traefik --create-namespace -f $(K8S)/traefik-values.yaml --wait

floci:
	docker run -d --name floci -p 4566:4566 \
	-v /var/run/docker.sock:/var/run/docker.sock -u root \
	-e FLOCI_HOSTNAME=floci floci/floci:latest

	docker network connect kind floci 2>/dev/null || true
	timeout 60 sh -c 'until curl -s localhost:4566 >/dev/null; do sleep 2; done'

infra:
	terraform -chdir=infra/envs/dev init
	terraform -chdir=infra/envs/dev apply
secret: 
	kubectl create secret generic hivebox-secret \
	--from-literal=MINIO_ACCESS_KEY=hivebox-minio \
	--from-literal=MINIO_SECRET_KEY=MINIO_h1veb0x \
	--dry-run=client -o yaml | kubectl apply -f -

build:
	docker build -t $(IMAGE) .
	kind load docker-image $(IMAGE) --name $(CLUSTER)

apply:
	$(KUBECTL) apply -k $(K8S)/overlays/dev
	$(KUBECTL) rollout status deployment/hivebox

deploy: build
	$(KUBECTL) rollout restart deployment/hivebox
	$(KUBECTL) rollout status deployment/hivebox