# Echoes of Logic — AWS Infrastructure

Terraform configuration for the client-server architecture:

- **VPC** `10.0.0.0/16` with public, private application and private data subnets across two AZs.
- **Public subnet:** Application Load Balancer + AWS WAF.
- **Private application subnet:** Auto-scaling ECS Fargate services (API + Moderation Worker).
- **Private data subnet:** Multi-AZ RDS PostgreSQL + ElastiCache Redis.
- **S3:** Cloud save archives & media bucket (versioned).
- **CloudFront:** CDN in front of S3.

## Usage

```bash
cd infra/aws
terraform init
terraform plan -var="db_password=..." -var="jwt_secret=..."
terraform apply -var="db_password=..." -var="jwt_secret=..."
```

## Notes

- Container image must be pushed to ECR and `container_image` variable updated.
- Secrets should be sourced from AWS Secrets Manager in production.
- The backend runs in two roles (`SERVER_ROLE=api` / `SERVER_ROLE=worker`); both use the same image.
