variable "aws_region" {
  description = "AWS region used by the assignment stack."
  type        = string
  default     = "us-east-1"
}

variable "ecr_repository_name" {
  description = "Name of the existing ECR repository."
  type        = string
  default     = "web-app"
}

variable "image_tag" {
  description = "Existing ECR image tag that EC2 should run."
  type        = string
  default     = "latest"
}

variable "instance_type" {
  description = "EC2 instance type used by the Auto Scaling Group."
  type        = string
  default     = "t3.micro"
}
