# Architecture

```mermaid
flowchart LR
  user([User]) -->|HTTP| lb[Azure Load Balancer]
  dev([Developer]) -->|git push| repo[GitHub repository]
  repo --> ci[GitHub Actions]
  ci -->|OIDC, no stored secret| acr[(Container Registry)]

  subgraph azure[Azure, Belgium Central]
    lb --> traefik
    acr -->|kubelet identity pulls images| aks
    kv[(Key Vault)] -->|workload identity| aks
    subgraph aks[AKS Free tier, 2 nodes]
      argocd[Argo CD]
      traefik[Traefik ingress]
      subgraph envs[Namespaces dev and prod]
        frontend[React on nginx]
        backend[FastAPI, HPA]
        db[(PostgreSQL)]
      end
      monitoring[Prometheus, Grafana, Loki, Alertmanager]
    end
  end

  traefik -->|/| frontend
  traefik -->|/api| backend
  backend --> db
  repo -->|desired state| argocd
  argocd -->|sync| envs
  monitoring -.->|metrics and logs| backend
```

## What the subscription allows

Checked on 2026-12-22 with the Azure CLI on an Azure for Students subscription.

| Check                     | Result                                                          |
| ------------------------- | --------------------------------------------------------------- |
| Allowed regions           | Austria East, Spain Central, India South Central, Belgium Central, Germany West Central |
| vCPU limit per region     | 6                                                               |
| Newer D-series (v5, v6)   | Limit of 0, so they cannot be used                              |
| `Standard_D2as_v4`        | Limit of 4 vCPUs, offered in Belgium Central and India South Central |
| Creating app registrations | Blocked by the tenant                                          |

## Decisions that follow

- **Two `Standard_D2as_v4` nodes in Belgium Central** (4 vCPUs and 16 GiB in total). B-series
  sizes are cheaper, but AKS does not support them for system node pools.
- **User-assigned managed identity with a federated credential** for GitHub Actions, because the
  tenant does not let students create app registrations.
- **Traefik as the ingress controller.** The community Ingress-NGINX project is retired.
- **dev and prod are namespaces in one cluster.** A second cluster does not fit the vCPU limit or
  the budget. A production system would separate them.
