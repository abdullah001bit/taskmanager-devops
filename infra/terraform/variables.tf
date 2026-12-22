variable "subscription_id" {
  description = "Azure subscription to deploy to."
  type        = string
}

variable "location" {
  description = "Azure region. It must be allowed by the policy of the subscription."
  type        = string
  default     = "belgiumcentral"
}

variable "kubernetes_version" {
  description = "AKS minor version. AKS picks the patch version."
  type        = string
  default     = "1.36"
}

variable "node_size" {
  description = "VM size of the nodes. B-series sizes are not supported for system node pools."
  type        = string
  default     = "Standard_D2as_v4"
}

variable "node_count" {
  type    = number
  default = 2
}

variable "environments" {
  description = "Namespaces of the application. Each one gets its own identity and database password."
  type        = set(string)
  default     = ["dev", "prod"]
}

variable "github_subject" {
  description = "OIDC subject of the workflow that may push images. Repositories created after 2026-07-15 include immutable IDs."
  type        = string
  default     = "repo:abdullah001bit@318944655/taskmanager-devops@1507037687:ref:refs/heads/main"
}

variable "budget_amount" {
  description = "Monthly budget in the billing currency of the subscription."
  type        = number
  default     = 15
}

variable "budget_start" {
  description = "First day of the month in which the budget starts."
  type        = string
  default     = "2026-12-01T00:00:00Z"
}
