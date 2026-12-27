output "eks_cluster_name" {
  description = "Name of the EKS cluster"
  value       = module.eks.cluster_name
}

output "github_actions_role_arn" {
  description = "IAM role ARN for GitHub Actions on the master branch"
  value       = aws_iam_role.github_actions.arn
}

output "eks_cluster_endpoint" {
  description = "Kubernetes API server endpoint"
  value       = module.eks.cluster_endpoint
}

output "eks_node_group_name" {
  description = "Name of the managed node group"
  value       = module.eks.node_group_name
}
