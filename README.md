# CloudForge

CloudForge is a chat application deployed to Amazon EKS with Terraform-managed AWS infrastructure and Argo CD GitOps.

## Repository layout

- `Application/client` and `Application/server`: web client and API.
- `GitOps/app`: application workloads and MongoDB.
- `GitOps/argocd`: Argo CD bootstrap and child applications.
- `GitOps/monitoring`: kube-prometheus-stack values, alert rules, and Grafana dashboard.
- `Terraform`: VPC, EKS, IAM, ECR, Secrets Manager, and EKS add-ons.
- `k6`: staged HTTP load test.

## Prerequisites

- Node.js 22 and npm.
- Terraform 1.5 or later and AWS credentials for the configured account.
- An EKS cluster, AWS Load Balancer / ingress setup, and Argo CD installed.
- `kubectl`, `kustomize`, `helm`, and k6 for deployment validation and load testing.

## Backend

```powershell
cd Application/server
npm ci
npm test
```

The API exposes `/api/health/live` for liveness and `/api/health/ready` for readiness. Readiness returns HTTP 503 until MongoDB is connected.

## GitOps and secrets

Apply `GitOps/argocd/bootstrap.yaml` once to an Argo CD installation. The bootstrap application tracks the child applications and they reconcile the relay app, External Secrets Operator, and monitoring stack with pruning and self-healing enabled. Update the repository URL in the Argo CD manifests if this repository is forked or moved.

Terraform creates the Secrets Manager secret containers `cloudforge/dev/relay` and `cloudforge/dev/alerts`; it does not store secret values. Populate those secrets as JSON before syncing the workloads:

- `cloudforge/dev/relay`: `MONGO_ROOT_USERNAME`, `MONGO_ROOT_PASSWORD`, `MONGO_URI`, `ACCESS_TOKEN_SECRET`, `REFRESH_TOKEN_SECRET`, plus any Cloudinary configuration used by the backend. Set `MONGO_URI` to `mongodb://<username>:<url-encoded-password>@relay-db:27017/relay?authSource=admin`.
- `cloudforge/dev/alerts`: `SLACK_API_URL`, `GRAFANA_ADMIN_USER`, and `GRAFANA_ADMIN_PASSWORD`.

Use strong, generated passwords and URL-encode MongoDB credentials in `MONGO_URI`. The External Secrets controller receives access only to these two secret ARNs through EKS Pod Identity. Do not commit secret values to Git.

Provision the `relay` namespace, `relay-secrets` and `relay-db-auth` Kubernetes Secrets, a `cloudforge-aws-secrets` ClusterSecretStore for monitoring, and the `gp3-encrypted` StorageClass separately; this repository does not create them. Configure the StorageClass for encrypted gp3 volumes and retention as needed. The EBS CSI managed add-on and its Pod Identity role are provisioned by Terraform. Network policies are not included.

## Terraform

The dev environment has import blocks for the existing EKS cluster, its worker group, the `Terraform-EKS-Role`, `Terraform-EKS-Node-Role`, and `cloudforge/cloudforge-ecr`. The EKS cluster resource address and configuration remain unchanged, and its lifecycle prevents Terraform from destroying or replacing it. Review all import and infrastructure actions before any apply:

```powershell
cd Terraform/environments/dev
terraform init
terraform plan -var-file=terraform.tfvars
```

Do not apply a plan until the import actions are confirmed and every proposed change has been reviewed. Terraform state should use an access-controlled remote backend for team use; the checked-in environment configuration does not configure one.

## CI and load testing

The GitHub Actions workflow runs Terraform formatting, the frontend build, and backend tests. On the default branch it builds and pushes ECR images, blocks GitOps updates if either image scan reports HIGH or CRITICAL findings, and then updates the GitOps image tags. Configure the `AWS_ROLE_ARN` secret and `AWS_REGION` repository variable for that workflow.

Run the staged k6 test against a deployed endpoint:

```powershell
k6 run -e BASE_URL=https://your-hostname.example k6/load.js
```
