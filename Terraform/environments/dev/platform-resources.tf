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
