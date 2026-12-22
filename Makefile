.DEFAULT_GOAL := help

.PHONY: help up down logs smoke clean

help: ## Show this help
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | awk -F ':.*## ' '{printf "  %-8s %s\n", $$1, $$2}'

.env:
	cp .env.example .env

up: .env ## Build and start everything on http://localhost:8080
	docker compose up --build --detach --wait db backend frontend
	@echo "Task Manager is running on http://localhost:8080"

down: ## Stop the containers and keep the data
	docker compose down

logs: ## Follow the logs
	docker compose logs --follow

smoke: ## Test the running stack end to end
	./scripts/smoke-test.sh http://localhost:8080

clean: ## Stop the containers and delete the local data
	docker compose down --volumes
