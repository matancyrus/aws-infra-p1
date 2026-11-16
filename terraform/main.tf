# Networking

resource "aws_vpc" "assignment_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "assignment-vpc"
  }
}

resource "aws_subnet" "public_1" {
  vpc_id            = aws_vpc.assignment_vpc.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "${var.aws_region}a"

  tags = {
    Name = "public_1"
  }
}

resource "aws_subnet" "public_2" {
  vpc_id            = aws_vpc.assignment_vpc.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "${var.aws_region}b"

  tags = {
    Name = "public_2"
  }
}

resource "aws_subnet" "private_1" {
  vpc_id            = aws_vpc.assignment_vpc.id
  cidr_block        = "10.0.11.0/24"
  availability_zone = "${var.aws_region}a"

  tags = {
    Name = "private_1"
  }
}

resource "aws_subnet" "private_2" {
  vpc_id            = aws_vpc.assignment_vpc.id
  cidr_block        = "10.0.12.0/24"
  availability_zone = "${var.aws_region}b"

  tags = {
    Name = "private_2"
  }
}

resource "aws_internet_gateway" "main_gw" {
  vpc_id = aws_vpc.assignment_vpc.id

  tags = {
    Name = "main_gw"
  }
}

resource "aws_eip" "elastic_ip_1" {
  domain = "vpc"

  tags = {
    Name = "nat-eip"
  }
}

resource "aws_nat_gateway" "gw_nat" {
  allocation_id = aws_eip.elastic_ip_1.id
  subnet_id     = aws_subnet.public_1.id

  tags = {
    Name = "assignment-nat"
  }

  depends_on = [aws_internet_gateway.main_gw]
}

resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.assignment_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main_gw.id
  }

  tags = {
    Name = "public_rt"
  }
}

resource "aws_route_table" "private_rt" {
  vpc_id = aws_vpc.assignment_vpc.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.gw_nat.id
  }

  tags = {
    Name = "private_rt"
  }
}

resource "aws_route_table_association" "public_rt_association_1" {
  subnet_id      = aws_subnet.public_1.id
  route_table_id = aws_route_table.public_rt.id
}

resource "aws_route_table_association" "public_rt_association_2" {
  subnet_id      = aws_subnet.public_2.id
  route_table_id = aws_route_table.public_rt.id
}

resource "aws_route_table_association" "private_rt_association_1" {
  subnet_id      = aws_subnet.private_1.id
  route_table_id = aws_route_table.private_rt.id
}

resource "aws_route_table_association" "private_rt_association_2" {
  subnet_id      = aws_subnet.private_2.id
  route_table_id = aws_route_table.private_rt.id
}

# Security groups

resource "aws_security_group" "alb_sg" {
  name        = "assignment-alb-sg"
  description = "Controls traffic to and from the public ALB"
  vpc_id      = aws_vpc.assignment_vpc.id

  tags = {
    Name = "alb_sg"
  }
}

resource "aws_security_group" "app_sg" {
  name        = "assignment-app-sg"
  description = "Controls traffic to and from the private application instances"
  vpc_id      = aws_vpc.assignment_vpc.id

  tags = {
    Name = "app_sg"
  }
}

resource "aws_security_group" "rds_sg" {
  name        = "assignment-rds-sg"
  description = "Controls traffic to RDS from the private application instances"
  vpc_id      = aws_vpc.assignment_vpc.id

  tags = {
    Name = "rds_sg"
  }
}

# Security Group Rules
resource "aws_vpc_security_group_ingress_rule" "alb_ingress" {
  security_group_id = aws_security_group.alb_sg.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "alb_egress" {
  security_group_id            = aws_security_group.alb_sg.id
  referenced_security_group_id = aws_security_group.app_sg.id
  from_port                    = 80
  to_port                      = 80
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "app_ingress" {
  security_group_id            = aws_security_group.app_sg.id
  referenced_security_group_id = aws_security_group.alb_sg.id
  from_port                    = 80
  to_port                      = 80
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "app_egress" {
  security_group_id = aws_security_group.app_sg.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_vpc_security_group_ingress_rule" "rds_ingress" {
  security_group_id            = aws_security_group.rds_sg.id
  referenced_security_group_id = aws_security_group.app_sg.id
  from_port                    = 3306
  to_port                      = 3306
  ip_protocol                  = "tcp"
}

# EC2 identity

resource "aws_iam_role" "app_instance_role" {
  name               = "assignment-app-instance-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role_policy.json

  tags = {
    Name = "assignment-app-instance-role"
  }
}

#Github Actions role
resource "aws_iam_role" "github_actions" {
  name               = "github-actions-deployment-role"
  description        = "Role assumed by the assignment repository's GitHub Actions workflow"
  assume_role_policy = data.aws_iam_policy_document.github_actions_trust.json

  tags = {
    Name = "github-actions-deployment-role"
  }
}


resource "aws_iam_role_policy" "github_actions_deployment" {
  name = "github-actions-deployment-policy"
  role = aws_iam_role.github_actions.id

  policy = data.aws_iam_policy_document.github_actions_permissions.json
}

resource "aws_iam_role_policy" "rds_secret_read" {
  name   = "assignment-rds-secret-read"
  role   = aws_iam_role.app_instance_role.name
  policy = data.aws_iam_policy_document.rds_secret_read.json
}


resource "aws_iam_role_policy_attachment" "ecr_pull" {
  role       = aws_iam_role.app_instance_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPullOnly"
}

resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.app_instance_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}


resource "aws_iam_role_policy_attachment" "cloudwatch_agent" {
  role       = aws_iam_role.app_instance_role.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

resource "aws_iam_instance_profile" "app_instance_profile" {
  name = "assignment-app-instance-profile"
  role = aws_iam_role.app_instance_role.name
}

# Compute

resource "aws_launch_template" "web_app" {
  name_prefix            = "assignment-web-app-"
  image_id               = data.aws_ami.amazon_linux_2023.id
  instance_type          = var.instance_type
  update_default_version = true

  iam_instance_profile {
    name = aws_iam_instance_profile.app_instance_profile.name
  }

  network_interfaces {
    device_index                = 0
    associate_public_ip_address = false
    delete_on_termination       = true
    security_groups             = [aws_security_group.app_sg.id]
  }

  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      delete_on_termination = true
      encrypted             = true
      volume_size           = 8
      volume_type           = "gp3"
    }
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  user_data = base64encode(<<-EOF
    #!/bin/bash
    set -euxo pipefail

    #Install Docker
    yum install -y docker
    usermod -a -G docker ec2-user

    #Install Cloudwatch agent
    cd /tmp
    wget https://amazoncloudwatch-agent.s3.amazonaws.com/amazon_linux/amd64/latest/amazon-cloudwatch-agent.rpm
    rpm -U ./amazon-cloudwatch-agent.rpm

    cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json <<'CWAGENT'
    {
      "logs": {
        "logs_collected": {
          "files": {
            "collect_list": [
              {
                "file_path": "/var/log/cloud-init-output.log",
                "log_group_name": "${aws_cloudwatch_log_group.instance_logs.name}",
                "log_stream_name": "{instance_id}"
              }
            ]
          }
        }
      }
    }
    CWAGENT

    /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
      -a fetch-config \
      -m ec2 \
      -s \
      -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json

    systemctl enable --now docker
    aws ecr get-login-password --region ${var.aws_region} \
      | docker login --username AWS --password-stdin ${local.ecr_registry}

    docker pull ${local.image_uri}
    docker run --detach \
      --name web-app \
      --restart unless-stopped \
      --publish 80:8000 \
      --env "DB_HOST=${aws_db_instance.web_app_db.address}" \
      --env "DB_PORT=3306" \
      --env "DB_NAME=webapp" \
      --env "DB_SECRET_ARN=${aws_db_instance.web_app_db.master_user_secret[0].secret_arn}" \
      --env "AWS_REGION=${var.aws_region}" \
      ${local.image_uri}

  EOF
  )

  tag_specifications {
    resource_type = "instance"

    tags = {
      Name = "assignment-web-app"
    }
  }

  tag_specifications {
    resource_type = "volume"

    tags = {
      Name = "assignment-web-app-root"
    }
  }

  tags = {
    Name = "assignment-web-app-launch-template"
  }
}

# Load balancing

resource "aws_lb_target_group" "web_app" {
  name        = "assignment-web-app-tg"
  port        = 80
  protocol    = "HTTP"
  target_type = "instance"
  vpc_id      = aws_vpc.assignment_vpc.id

  deregistration_delay = 30

  health_check {
    enabled             = true
    path                = "/health"
    port                = "traffic-port" #port 80 because of load balancer
    protocol            = "HTTP"
    matcher             = "200"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }

  tags = {
    Name = "assignment-web-app-tg"
  }
}
resource "aws_lb" "web_app" {
  name               = "assignment-web-app-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb_sg.id]
  subnets = [
    aws_subnet.public_1.id,
    aws_subnet.public_2.id
  ]

  tags = {
    Name = "assignment-web-app-alb"
  }

  depends_on = [
    aws_route_table_association.public_rt_association_1,
    aws_route_table_association.public_rt_association_2
  ]
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.web_app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.web_app.arn
  }
}

resource "aws_autoscaling_group" "web_app" {
  name                      = "assignment-web-app-asg"
  min_size                  = 1
  desired_capacity          = 1
  max_size                  = 5
  health_check_type         = "ELB"
  health_check_grace_period = 300

  vpc_zone_identifier = [
    aws_subnet.private_1.id,
    aws_subnet.private_2.id
  ]

  target_group_arns = [aws_lb_target_group.web_app.arn]

  launch_template {
    id      = aws_launch_template.web_app.id
    version = aws_launch_template.web_app.latest_version
  }

  instance_refresh {
    strategy = "Rolling"

    preferences {
      instance_warmup        = 180
      min_healthy_percentage = 100
      max_healthy_percentage = 200
    }
  }

  tag {
    key                 = "Name"
    value               = "assignment-web-app"
    propagate_at_launch = true
  }

  depends_on = [
    aws_iam_role_policy_attachment.ecr_pull,
    aws_iam_role_policy_attachment.ssm_core,
    aws_lb_listener.http,
    aws_route_table_association.private_rt_association_1,
    aws_route_table_association.private_rt_association_2,
    aws_iam_role_policy.rds_secret_read
  ]
}

#Subnet group for RDS
resource "aws_db_subnet_group" "rds_subnet_group" {
  name       = "assignment-web-app-db-subnets"
  subnet_ids = [aws_subnet.private_1.id, aws_subnet.private_2.id]

  tags = {
    Name = "rds_subnet_group"
  }
}

#RDS Instance
resource "aws_db_instance" "web_app_db" {
  engine                      = "mariadb"
  identifier                  = "assignment-web-app-rds"
  instance_class              = "db.t3.micro"
  storage_type                = "gp3"
  allocated_storage           = 20
  db_subnet_group_name        = aws_db_subnet_group.rds_subnet_group.name
  vpc_security_group_ids      = [aws_security_group.rds_sg.id]
  publicly_accessible         = false
  manage_master_user_password = true
  username                    = "webapp_admin"
  db_name                     = "webapp"
  storage_encrypted           = true
  skip_final_snapshot         = true
}

#OIDC for github actions
#https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws#configuring-the-role-and-trust-policy
resource "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
  client_id_list = [
    "sts.amazonaws.com"
  ]
  tags = {
    Name = "github-actions-oidc-provider"
  }
}

#cloudwatch
resource "aws_cloudwatch_log_group" "instance_logs" {
  name              = "/assignment/web-app/instance"
  retention_in_days = 7
}


#SNS
resource "aws_sns_topic" "alerts" {
  name = "web-app-alerts"
}

resource "aws_sns_topic_subscription" "placeholder" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "https"
  endpoint  = "https://example.com/alerts"
}

resource "aws_cloudwatch_metric_alarm" "unhealthy_targets" {
  alarm_name          = "unhealthy-alb-targets"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "UnHealthyHostCount"
  statistic           = "Minimum"
  period              = 60
  evaluation_periods  = 2
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0

  dimensions = {
    LoadBalancer = aws_lb.web_app.arn_suffix
    TargetGroup  = aws_lb_target_group.web_app.arn_suffix
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
}