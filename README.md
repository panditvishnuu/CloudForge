<h1 align="center">CloudForge</h1>

<p align="center"><strong>Automated AWS EKS Infrastructure &amp; GitOps Platform</strong></p>

CloudForge is an end-to-end DevOps platform built to automate infrastructure provisioning, container builds, security scanning, GitOps deployments, and monitoring on AWS EKS. I used **Relay**, a real-time chat application, to demonstrate how a code change travels from GitHub to a running Kubernetes workload without manually deploying it.

## Architecture

```mermaid
flowchart TD
    A["GitHub → GitHub Actions · Build & Test"] --> C["ECR · Push & Scan Images"]
    C -->|No critical findings| D["GitOps · Update Image Tags"]
    C -->|Critical findings| X["Block Deployment"]
    D --> F["Argo CD → EKS · Relay"]
    T["Terraform · VPC, IAM & EKS"] --> F
    S["AWS Secrets Manager → External Secrets"] --> F
    F --> P["Prometheus"]
    P --> G["Grafana"]
    P --> H["Alertmanager → Slack"]
```

## How It Works

1. **Infrastructure:** Terraform provisions the AWS VPC, EKS resources, IAM roles, ECR repositories, secrets, and EKS add-ons.
2. **Continuous Integration:** GitHub Actions checks Terraform formatting, builds the frontend, and tests the backend.
3. **Container Security:** Docker images are pushed to Amazon ECR and scanned. Deployment is blocked if critical vulnerabilities are detected.
4. **GitOps:** CI updates image tags in `GitOps/app/kustomization.yaml` and commits the changes to Git.
5. **Continuous Deployment:** Argo CD detects the new desired state and automatically syncs the workloads to EKS.
6. **Observability:** Prometheus collects metrics, Grafana visualizes them, and Alertmanager sends notifications to Slack.

## Technology Stack

- **Infrastructure & Containers:** AWS EKS · VPC · IAM · ECR · Terraform · Docker · Kubernetes
- **CI/CD & GitOps:** GitHub Actions · Argo CD · Kustomize
- **Security & Secrets:** ECR Image Scanning · AWS Secrets Manager · External Secrets Operator
- **Monitoring & Testing:** Prometheus · Grafana · Alertmanager · Slack · k6
- **Application:** React · Vite · Node.js · Express · Socket.IO · MongoDB

## Challenges I Faced

- **ECR Image Scanning:** The image builds produced an image index with attestations that ECR could not scan in my pipeline. I adjusted both builds using `--provenance=false` and `--sbom=false`.
- **Critical Container Vulnerabilities:** The frontend image initially had nine critical findings. I switched the runtime to `nginxinc/nginx-unprivileged:alpine-slim` and added `apk upgrade --no-cache` to address them.
- **Automating Image Tag Updates:** Hardcoded tags meant Argo CD would not deploy new builds automatically. I integrated Kustomize image-tag updates into CI and had to account for the risk of automated Git commits triggering the pipeline again.
- **Alertmanager & Slack Integration:** Prometheus was firing alerts, but Slack was not receiving them. Debugging revealed an undefined `null` receiver and a missing webhook secret mount, which required inspecting operator logs, generated configurations, and Kubernetes secret volumes.

## Platform in Action

*Click any screenshot to view it at full size.*

<table>
  <tr>
    <td width="50%" align="center"><strong>CI/CD Pipeline</strong><br><a href="docs/Screenshot%202026-12-03%20132641.png"><img src="docs/Screenshot%202026-12-03%20132641.png" alt="GitHub Actions build and push workflow" width="400"></a></td>
    <td width="50%" align="center"><strong>Container Registry & Image Scanning</strong><br><a href="docs/Screenshot%202026-12-04%20175327.png"><img src="docs/Screenshot%202026-12-04%20175327.png" alt="Amazon ECR images" width="400"></a></td>
  </tr>
  <tr>
    <td width="50%" align="center"><strong>GitOps Deployment</strong><br><a href="docs/Screenshot%202026-12-03%20130647.png"><img src="docs/Screenshot%202026-12-03%20130647.png" alt="Argo CD application tree" width="400"></a></td>
    <td width="50%" align="center"><strong>Monitoring Dashboard</strong><br><a href="docs/Screenshot%202026-12-03%20130723.png"><img src="docs/Screenshot%202026-12-03%20130723.png" alt="Grafana dashboard" width="400"></a></td>
  </tr>
  <tr>
    <td width="50%" align="center"><strong>Slack Alerts</strong><br><a href="docs/Screenshot%202026-12-03%20130611.png"><img src="docs/Screenshot%202026-12-03%20130611.png" alt="Slack alert notifications" width="400"></a></td>
    <td width="50%" align="center"><strong>Load Testing</strong><br><a href="docs/Screenshot%202026-12-03%20130841.png"><img src="docs/Screenshot%202026-12-03%20130841.png" alt="k6 load test results" width="400"></a></td>
  </tr>
</table>