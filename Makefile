# Makefile (repo root)
IMAGE   = ghcr.io/mennasalah03/hivebox:dev
CLUSTER = dev

deploy:
	docker build -t $(IMAGE) .
	kind load docker-image $(IMAGE) --name $(CLUSTER)
	kubectl rollout restart deployment/hivebox