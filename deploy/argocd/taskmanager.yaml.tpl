# Rendered by scripts/bootstrap-cluster.sh. The Azure IDs come from the Terraform outputs,
# so they are not stored in Git.
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: taskmanager-${ENVIRONMENT}
  namespace: argocd
spec:
  project: default
  source:
    repoURL: git@github.com:abdullah001bit/taskmanager-devops.git
    targetRevision: main
    path: deploy/helm/taskmanager
    helm:
      releaseName: taskmanager
      valueFiles:
        - ../../envs/${ENVIRONMENT}.yaml
      valuesObject:
        image:
          registry: ${REGISTRY}
        metrics:
          enabled: true
        keyVault:
          enabled: true
          name: ${KEY_VAULT}
          tenantId: ${TENANT_ID}
          clientId: ${CLIENT_ID}
          secretName: db-password-${ENVIRONMENT}
  destination:
    server: https://kubernetes.default.svc
    namespace: ${ENVIRONMENT}
  syncPolicy:
    ${SYNC_MODE}
    retry:
      limit: 10
    syncOptions:
      - CreateNamespace=true
