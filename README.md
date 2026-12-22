# Task Manager on AKS

A small task manager used to practise a full DevOps workflow: containers, CI, and (in
progress) Terraform, Helm, Argo CD and monitoring on Azure Kubernetes Service.

| Part     | Technology                   |
| -------- | ---------------------------- |
| Frontend | React, served by nginx       |
| Backend  | Python, FastAPI, SQLAlchemy  |
| Database | PostgreSQL                   |
| CI       | GitHub Actions               |

## Run it locally

You need Docker with Compose, and `make`.

```sh
make up      # build and start, then open http://localhost:8080
make smoke   # end-to-end check (needs curl and jq)
make down    # stop and keep the data
make clean   # stop and delete the data
```

## Backend endpoints

| Path         | Purpose                                              |
| ------------ | ---------------------------------------------------- |
| `/api/tasks` | Create, list, update and delete tasks                |
| `/api/docs`  | OpenAPI documentation                                |
| `/health`    | Liveness. Does not touch the database                |
| `/ready`     | Readiness. Returns 503 when the database is down     |
| `/metrics`   | Prometheus metrics. Not reachable through the frontend |

The planned Azure setup is in [docs/architecture.md](docs/architecture.md).

## CI

Every push to `main` and every pull request runs [`ci.yaml`](.github/workflows/ci.yaml):

1. Backend: Ruff, then pytest against a real PostgreSQL, then a check for missing migrations.
2. Frontend: ESLint, Vitest and a production build.
3. Security: Gitleaks on the full Git history, Trivy on configuration, Hadolint on Dockerfiles.
4. Images: start the Compose stack, run the smoke test, check for non-root users, and scan
   the images with Trivy. A fixable HIGH or CRITICAL finding fails the build.
