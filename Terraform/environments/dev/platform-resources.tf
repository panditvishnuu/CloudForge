import {
  to = module.eks.aws_eks_cluster.this
  id = "${var.project_name}-${var.environment}"
}

import {
  to = module.eks.aws_eks_node_group.this
  id = "${var.project_name}-${var.environment}:${var.project_name}-${var.environment}-workers"
}

import {
  to = aws_iam_role.eks_cluster
  id = element(reverse(split("/", var.eks_cluster_role_arn)), 0)
}

import {
  to = aws_iam_role.eks_node
  id = element(reverse(split("/", var.eks_node_role_arn)), 0)
}

import {
  to = aws_ecr_repository.cloudforge
  id = var.ecr_repository_name
}

data "aws_iam_role" "eks_cluster_existing" {
  name = element(reverse(split("/", var.eks_cluster_role_arn)), 0)
}

data "aws_iam_role" "eks_node_existing" {
  name = element(reverse(split("/", var.eks_node_role_arn)), 0)
}

resource "aws_iam_role" "eks_cluster" {
  name                 = data.aws_iam_role.eks_cluster_existing.name
  path                 = data.aws_iam_role.eks_cluster_existing.path
  description          = data.aws_iam_role.eks_cluster_existing.description
  assume_role_policy   = data.aws_iam_role.eks_cluster_existing.assume_role_policy
  max_session_duration = data.aws_iam_role.eks_cluster_existing.max_session_duration
  permissions_boundary = data.aws_iam_role.eks_cluster_existing.permissions_boundary
  tags                 = data.aws_iam_role.eks_cluster_existing.tags

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_iam_role" "eks_node" {
  name                 = data.aws_iam_role.eks_node_existing.name
  path                 = data.aws_iam_role.eks_node_existing.path
  description          = data.aws_iam_role.eks_node_existing.description
  assume_role_policy   = data.aws_iam_role.eks_node_existing.assume_role_policy
  max_session_duration = data.aws_iam_role.eks_node_existing.max_session_duration
  permissions_boundary = data.aws_iam_role.eks_node_existing.permissions_boundary
  tags                 = data.aws_iam_role.eks_node_existing.tags

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_ecr_repository" "cloudforge" {
  name                 = var.ecr_repository_name
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = merge(var.tags, {
    Name        = var.ecr_repository_name
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  })

  lifecycle {
    prevent_destroy = true
  }
}

locals {
  name = "${var.project_name}-${var.environment}"

  tags = merge(var.tags, {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  })

  relay_secret_name  = "${var.project_name}/${var.environment}/relay"
  alerts_secret_name = "${var.project_name}/${var.environment}/alerts"
}

resource "aws_secretsmanager_secret" "relay" {
  name                    = local.relay_secret_name
  recovery_window_in_days = 7
  tags                    = local.tags

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_secretsmanager_secret" "alerts" {
  name                    = local.alerts_secret_name
  recovery_window_in_days = 7
  tags                    = local.tags

  lifecycle {
    prevent_destroy = true
  }
}

data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

data "aws_region" "current" {}

resource "aws_iam_openid_connect_provider" "github" {
  count          = var.create_github_oidc_provider ? 1 : 0
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
  tags           = local.tags
}

data "aws_iam_policy_document" "github_actions_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.create_github_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn : "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:oidc-provider/token.actions.githubusercontent.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:panditvishnuu@131610734/terraform-aws-eks-gitops-platform@1411406093:ref:refs/heads/master"]
    }
  }
}

resource "aws_iam_role" "github_actions" {
  name               = "${local.name}-github-actions"
  assume_role_policy = data.aws_iam_policy_document.github_actions_trust.json
  tags               = local.tags
}

data "aws_iam_policy_document" "github_actions_ecr" {
  statement {
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:DescribeImageScanFindings",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart"
    ]
    resources = [aws_ecr_repository.cloudforge.arn]
  }
}

resource "aws_iam_role_policy" "github_actions_ecr" {
  name   = "${local.name}-github-actions-ecr"
  role   = aws_iam_role.github_actions.id
  policy = data.aws_iam_policy_document.github_actions_ecr.json
}

data "aws_iam_policy_document" "pod_identity_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole", "sts:TagSession"]

    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values = [
        "arn:${data.aws_partition.current.partition}:eks:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:podidentityassociation/${module.eks.cluster_name}/*"
      ]
    }
  }
}

resource "aws_iam_role" "external_secrets" {
  name               = "${local.name}-external-secrets"
  assume_role_policy = data.aws_iam_policy_document.pod_identity_trust.json
  tags               = local.tags

  lifecycle {
    prevent_destroy = true
  }
}

data "aws_iam_policy_document" "external_secrets" {
  statement {
    effect  = "Allow"
    actions = ["secretsmanager:DescribeSecret", "secretsmanager:GetSecretValue"]
    resources = [
      aws_secretsmanager_secret.relay.arn,
      aws_secretsmanager_secret.alerts.arn
    ]
  }
}

resource "aws_iam_role_policy" "external_secrets" {
  name   = "${local.name}-external-secrets-read"
  role   = aws_iam_role.external_secrets.id
  policy = data.aws_iam_policy_document.external_secrets.json
}

resource "aws_iam_role" "ebs_csi" {
  name               = "${local.name}-ebs-csi"
  assume_role_policy = data.aws_iam_policy_document.pod_identity_trust.json
  tags               = local.tags

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_iam_role_policy_attachment" "ebs_csi" {
  role       = aws_iam_role.ebs_csi.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
}

resource "aws_eks_addon" "vpc_cni" {
  cluster_name                = module.eks.cluster_name
  addon_name                  = "vpc-cni"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "PRESERVE"
  configuration_values = jsonencode({
    enableNetworkPolicy = "true"
  })
  tags = local.tags
}

resource "aws_eks_addon" "coredns" {
  cluster_name                = module.eks.cluster_name
  addon_name                  = "coredns"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "PRESERVE"
  tags                        = local.tags
}

resource "aws_eks_addon" "kube_proxy" {
  cluster_name                = module.eks.cluster_name
  addon_name                  = "kube-proxy"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "PRESERVE"
  tags                        = local.tags
}

resource "aws_eks_addon" "pod_identity_agent" {
  cluster_name                = module.eks.cluster_name
  addon_name                  = "eks-pod-identity-agent"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "PRESERVE"
  tags                        = local.tags
}

resource "aws_eks_addon" "ebs_csi" {
  cluster_name                = module.eks.cluster_name
  addon_name                  = "aws-ebs-csi-driver"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "PRESERVE"
  tags                        = local.tags
  depends_on                  = [aws_eks_pod_identity_association.ebs_csi]
}

resource "aws_eks_pod_identity_association" "external_secrets" {
  cluster_name    = module.eks.cluster_name
  namespace       = "external-secrets"
  service_account = "external-secrets"
  role_arn        = aws_iam_role.external_secrets.arn

  depends_on = [aws_eks_addon.pod_identity_agent]
}

resource "aws_eks_pod_identity_association" "ebs_csi" {
  cluster_name    = module.eks.cluster_name
  namespace       = "kube-system"
  service_account = "ebs-csi-controller-sa"
  role_arn        = aws_iam_role.ebs_csi.arn

  depends_on = [
    aws_eks_addon.pod_identity_agent,
    aws_iam_role_policy_attachment.ebs_csi
  ]
}
