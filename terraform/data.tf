data "aws_ecr_repository" "web_app_ecr" {
  name = var.ecr_repository_name
}

data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-kernel-6.1-x86_64"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }

  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}

data "aws_iam_policy_document" "ec2_assume_role_policy" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "rds_secret_read" {
  statement {
    effect = "Allow"

    actions = [
      "secretsmanager:GetSecretValue"
    ]

    resources = [
      aws_db_instance.web_app_db.master_user_secret[0].secret_arn
    ]
  }
}

data "aws_iam_policy_document" "github_actions_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type = "Federated"
      identifiers = [
        aws_iam_openid_connect_provider.github.arn
      ]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "repo:matancyrus@80647968/compie-assignment@1328997431:ref:refs/heads/main"
      ]
    }
  }
}

data "aws_iam_policy_document" "github_actions_permissions" {
  statement {
    sid    = "ECRAuthentication"
    effect = "Allow"

    actions = [
      "ecr:GetAuthorizationToken"
    ]

    resources = ["*"]
  }

  statement {
    sid    = "PushImageToECR"
    effect = "Allow"

    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:CompleteLayerUpload",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart",
      "ecr:BatchGetImage"
    ]

    resources = [
      data.aws_ecr_repository.web_app_ecr.arn
    ]
  }

  statement {
    sid    = "StartInstanceRefresh"
    effect = "Allow"

    actions = [
      "autoscaling:StartInstanceRefresh"
    ]

    resources = [
      aws_autoscaling_group.web_app.arn
    ]
  }

  statement {
    sid    = "CheckInstanceRefresh"
    effect = "Allow"

    actions = [
      "autoscaling:DescribeInstanceRefreshes"
    ]

    resources = ["*"]
  }
}
locals {
  ecr_registry = split("/", data.aws_ecr_repository.web_app_ecr.repository_url)[0]
  image_uri    = "${data.aws_ecr_repository.web_app_ecr.repository_url}:${var.image_tag}"
}
