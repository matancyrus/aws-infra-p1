output "application_url" {
  description = "Public HTTP URL for the application."
  value       = "http://${aws_lb.web_app.dns_name}"
}

output "health_check_url" {
  description = "Public health-check URL."
  value       = "http://${aws_lb.web_app.dns_name}/health"
}

output "ecr_image_uri" {
  description = "ECR image used by the launch template."
  value       = local.image_uri
}

output "autoscaling_group_name" {
  description = "ASG name used for later deployments and instance refreshes."
  value       = aws_autoscaling_group.web_app.name
}

output "github_actions_role_arn" {
  description = "IAM role assumed by GitHub Actions"
  value       = aws_iam_role.github_actions.arn
}