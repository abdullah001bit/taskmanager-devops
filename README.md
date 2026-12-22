# Task Manager on AKS

A small task manager with a complete delivery pipeline around it: containers, CI, Terraform,
GitOps with Argo CD, monitoring, and a practised failure and recovery on Azure Kubernetes Service.

It is a personal learning project. The app is simple on purpose, so the focus stays on how it
is built, deployed and operated.

> **The Azure environment no longer runs.** It was deleted on 2026-12-22 to save cost, after the
> tests below. [Terraform can build it again](#rebuild-the-azure-environment), and the app runs
> locally with `make up`.

![The app running on AKS](docs/screenshots/01-app-running.png)

| Part           | Technology                                                    |
| -------------- | ------------------------------------------------------------- |
| App            | React on nginx, FastAPI, PostgreSQL                           |
| CI             | GitHub Actions, Trivy, Gitleaks, Hadolint                     |
| Images         | Multi-stage, non-root, stored in Azure Container Registry     |
| Infrastructure | Terraform, state in Azure Storage                             |
| Deployment     | Helm chart, Argo CD, one namespace each for dev and prod      |
| Secrets        | Azure Key Vault, read with workload identity                  |
| Monitoring     | Prometheus, Grafana, Alertmanager, Loki, Grafana Alloy        |

## Run it locally

You need Docker with Compose, and `make`.

```sh
make up      # build and start, then open http://localhost:8080
make smoke   # end-to-end check (needs curl and jq)
make down    # stop and keep the data
make clean   # stop and delete the data
```

| Path         | Purpose                                                |
| ------------ | ------------------------------------------------------ |
| `/api/tasks` | Create, list, update and delete tasks                  |
| `/api/docs`  | OpenAPI documentation                                  |
| `/health`    | Liveness. Does not touch the database                  |
| `/ready`     | Readiness. Returns 503 when the database is down       |
| `/metrics`   | Prometheus metrics. Not reachable from outside         |

## How a change reaches production

```mermaid
flowchart LR
  push[Push to main] --> ci[CI: tests, scans, kind]
  ci --> release[Build, scan and push images]
  release -->|commits the new tag| dev[Argo CD deploys dev]
  dev -->|promote workflow| prod[Manual sync to prod]
  prod -.->|rollback| previous[Previous version]
```

1. [`ci.yaml`](.github/workflows/ci.yaml) runs the unit tests against a real PostgreSQL, scans
   the code, configuration and images, and installs the Helm chart on a kind cluster.
2. [`release.yaml`](.github/workflows/release.yaml) signs in to Azure with OIDC, pushes the images
   and commits the new tag to `deploy/envs/dev.yaml`. Argo CD does the rest. It ran after every
   successful CI run while Azure was up, and is started by hand now.
3. [`promote.yaml`](.github/workflows/promote.yaml) copies the tag from dev to prod. Prod waits for
   a manual sync, so it can also be rolled back.

The full diagram and the limits of the subscription are in [docs/architecture.md](docs/architecture.md).

## The run on Azure

The environment ran on 2026-12-22. The screenshots come from that run, with IDs, addresses and
account names covered.

**Infrastructure.** Terraform created 25 resources: the cluster, registry, Key Vault, network,
identities, role assignments and a budget alert.

![End of terraform apply](docs/screenshots/04-terraform-apply.png)
![The resource group in the Azure portal](docs/screenshots/05-azure-resources.png)
![The running AKS cluster](docs/screenshots/06-aks-overview.png)
![All pods running](docs/screenshots/07-kubectl-pods.png)

**Pipeline and scans.** Every push runs the full pipeline.

![All CI jobs passed](docs/screenshots/02-ci-pipeline.png)
![Gitleaks and Trivy results](docs/screenshots/03-security-scan.png)

**GitOps.** Version 2 went to dev, then prod. Prod was then rolled back to version 1.

![dev and prod are synced and healthy](docs/screenshots/08-argocd-apps.png)
![Deployment history after the rollback](docs/screenshots/09-argocd-rollback.png)

**Load and scaling.** A 15-minute [k6 test](scripts/load-test/load.js) with up to 40 users sent 41,242
requests. None failed, although version 2 was deployed in the middle of it. The 95th percentile was 53 ms,
and the autoscaler went from 2 to 4 backend pods.

![Dashboard during the load test](docs/screenshots/10-grafana-dashboard.png)
![The autoscaler adds pods](docs/screenshots/13-hpa-scaling.png)
![Request logs in Loki](docs/screenshots/11-loki-logs.png)

**Failure and recovery.** Stopping the prod database raised an alert after 2 minutes, and a sync from Git
ended the outage. A second drill deleted all tasks and restored them from a backup. The details are in the
[postmortem](docs/postmortem-2026-12-22.md).

![The alert is firing](docs/screenshots/12-alert-firing.png)

**Clean-up.** `terraform destroy` removed the same 25 resources.

![End of terraform destroy](docs/screenshots/14-terraform-destroy.png)

## Rebuild the Azure environment

You need a subscription with 4 free vCPUs for `Standard_D2as_v4`. Two nodes, a load balancer and a
registry cost about $0.31 per hour. Run this in Azure Cloud Shell:

```sh
./scripts/bootstrap-state.sh                 # storage for the Terraform state
export TF_VAR_subscription_id=$(az account show --query id -o tsv)
terraform -chdir=infra/terraform apply
./scripts/bootstrap-cluster.sh <key-file>    # Argo CD, which installs the rest
```

1. Set `github_subject` in [`variables.tf`](infra/terraform/variables.tf) and the repository address in
   `deploy/argocd` to your own repository.
2. Add a read-only deploy key to the repository. Its private half is the `<key-file>`.
3. Add the repository variables `ACR_LOGIN_SERVER`, `AZURE_CLIENT_ID` and `AZURE_TENANT_ID` from the
   Terraform outputs.
4. Run the workflows "Release to dev" and "Promote dev to prod", then sync prod in Argo CD.

Delete everything with `terraform -chdir=infra/terraform destroy`, then delete the resource group
`rg-taskmanager-tfstate`.

## Technical decisions

| Decision | Why |
| -------- | --- |
| Managed identity with a federated credential for GitHub | No Azure secret is stored in GitHub, and the university tenant does not allow app registrations. |
| Argo CD deploys, not the pipeline | The cluster pulls its state from Git. The pipeline has no access to the cluster, and Git shows what runs where. |
| dev syncs by itself, prod by hand | Changes are tested in dev first. Argo CD can only roll back an app that does not sync by itself. |
| dev and prod as namespaces | A second cluster does not fit the 6 vCPU limit or the budget. Real production should have its own cluster. |
| PostgreSQL in the cluster | Cheap, and good practice for volumes, backups and network policies. A managed database is the better choice for real data. |
| Same tag for both images | They are built from the same commit, so one value describes a release. |
| Loki in single-binary mode | One small pod is enough for this amount of logs. |
| HTTP only | The environment lived for a short time and held no real data. A longer-lived one needs a certificate. |

### Security

- The images run as non-root users with a read-only file system and no Linux capabilities.
- Network policies let only the backend reach the database, and only Prometheus read the metrics.
- Terraform generates the database passwords as ephemeral values and writes them to Key Vault, so
  they never enter the state file, Git or the logs.
- AKS uses Entra ID with Azure RBAC, and local cluster accounts are off.
- GitHub Actions are pinned to a commit and tools to a version and digest.
- Two Trivy findings are accepted, with the reason next to the code: the AKS API and the Key Vault
  have no IP allow list, because Azure Cloud Shell has no fixed address. Both still need an Entra ID sign-in.

## Problems and solutions

| Problem | Cause | Solution |
| ------- | ----- | -------- |
| Trivy failed the images with HIGH findings | Old libraries bundled with pip, and an outdated BusyBox package | Removed pip from the runtime image and upgraded the Alpine packages during the build |
| The first requests on kind returned 503 | The pods were ready before Traefik had seen them | The test waits for the routes before it starts |
| Loki did not render in Argo CD | The chart enables its scalable components even in single-binary mode | Set those replica counts to 0 |
| A release run failed with "nothing to commit" | It compared with the tag in its own commit, not with the tag in `main` | It reads the current tag from `main` |
