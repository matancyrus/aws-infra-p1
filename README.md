# aws-infra-p1

# Structure
This project deploys a small containerized web application to AWS using Terraform and GitHub Actions.

The application runs on private EC2 instances managed by an Auto Scaling Group (ASG). A public Application Load Balancer (ALB) exposes the application, while the database and compute resources remain private. The solution also includes ECR, IAM separation, Secrets Manager, CloudWatch logging, an unhealthy-target alarm, and SNS notification wiring.

## The structure of the folder is as follows:

```
aws-infra-p1
    ├── .git
    │   ├── logs
    ├── .github
    │   └── workflows
    │       └── deploy.yml ------------> CICD PIPELINE
    ├── .gitignore
    ├── Dockerfile
    ├── README
    ├── app
    │   ├── main.py ------------> APP
    │   └── requirements.txt
    ├── screenshots
    │   ├── :-browser.png
    │   ├── :db-test-browser.png
    │   ├── :health-browser.png
    │   ├── ALB-ROUTE.pdf
    │   ├── alb-aws-ui-1.png
    │   ├── asg-aws-integration-ui-2.png
    │   ├── asg-aws-ui-1.png
    │   ├── cloudwatch-logs-aws-ui.png
    │   ├── cloudwatcvh-logs-dashboard-aws-ui.png
    │   ├── ecr-repo.png
    │   ├── terraform apply.png
    │   └── tg-aws-ui-1.png
    └── terraform
        ├── .terraform.lock.hcl
        ├── data.tf
        ├── main.tf
        ├── outputs.tf
        ├── provider.tf
        ├── terraform.tfstate
        ├── terraform.tfstate.backup
        └── variables.tf
```

## Run the application locally

From the directory containing the Dockerfile:

docker build -t web-app .
docker run --rm --publish 8000:8000 web-app

Test both endpoints:

```bash
curl http://localhost:8000/
curl http://localhost:8000/health
```
## Deploy the infrastructure

Initialize, validate, and deploy:

cd terraform
terraform init
terraform fmt 
terraform validate
terraform plan
terraform apply

After the apply completes, Terraform prints the public application and health-check URLs. They can also be retrieved with:

terraform output application_url
terraform output health_check_url

Verify the deployment:

curl "$(terraform output -raw application_url)"
curl "$(terraform output -raw health_check_url)"


## CI/CD pipeline

The GitHub Actions workflow is triggered by a push to the `main` branch.

The deployment flow is:

1. GitHub Actions authenticates to AWS through OIDC. No long-lived AWS access keys are stored in GitHub.
2. The workflow builds the Docker image.
3. The image is tagged with the commit SHA and `latest`.
4. Both tags are pushed to ECR.
5. The workflow starts an ASG instance refresh with skip matching disabled.
6. The ASG launches a replacement EC2 instance.
7. The new instance runs `user_data`, pulls the new `latest` image, and starts the container.
8. The ALB sends traffic to the instance after `/health` becomes healthy.

## Capacity and scaling

The ASG is configured with:

| Setting | Value |
|---|---:|
| Minimum capacity | 1 |
| Desired capacity | 1 |
| Maximum capacity | 2 |

Instances can be placed in either private subnet. A rolling instance refresh may temporarily run two instances so the replacement becomes healthy before the previous instance is removed.


## Security

- EC2 and RDS have no public IP addresses.
- The ALB accepts public HTTP traffic on port `80`.
- The application security group accepts port `80` only from the ALB security group.
- The database security group accepts MySQL traffic only from the application security group.
- Database credentials are generated and stored in AWS Secrets Manager instead of the image or repository.
- The EC2 instance profile can pull from ECR, read the application secret, publish logs, and use SSM.
- The GitHub Actions role can push images and start an ASG rollout, but cannot read the application secret.
- GitHub Actions uses OIDC instead of stored AWS access keys.


## Logging and monitoring

The CloudWatch Agent runs on each ASG instance and sends this startup log to CloudWatch Logs:

```text
/var/log/cloud-init-output.log
```

The log is stored in:

```text
/assignment/web-app/instance
```

CloudWatch also monitors the ALB metric `UnHealthyHostCount`. The alarm enters the `ALARM` state when unhealthy targets are detected for the configured evaluation periods, then publishes the state-change notification to an SNS topic.

The SNS topic contains a placeholder HTTPS subscription:

```text
https://example.com/alerts
```

The placeholder remains `PendingConfirmation`, so it demonstrates the notification connection but does not receive real alerts. In a real environment, it would be replaced with a confirmed endpoint such as a webhook, to a dedicated Alarms/Alerts channel, such as a Slack channel.

## Screenshots

Evidence from the live environment is included in the screenshots/ directory, including the running application and CloudWatch logs.

## Design trade-offs and possible improvements

The implementation intentionally favors a small and understandable assignment solution.

- The public endpoint uses HTTP. Production traffic should use HTTPS with an ACM certificate.
- Desired capacity is one and there is no automatic scaling policy.
- The SNS endpoint is only a placeholder and cannot deliver notifications until confirmed.
- A production setup should use remote Terraform state with locking and separate environments.
- the Terraform folder structure is not representing a production-grade module, and a lot of things are hard-coded, which could be improved by using more variables.
- Logging could have been made better by extracting app logs to cloudwatch (possibly by exporting logs from the app to a certain path and make cloudwatch read that)

