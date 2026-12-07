# Echoes of Logic — AWS Infrastructure

Terraform configuration for the client-server architecture:

- **VPC** `10.0.0.0/16` with public, private application and private data subnets across two AZs.
- **Public subnet:** Application Load Balancer + AWS WAF.
- **Private application subnet:** Auto-scaling ECS Fargate services (API + Moderation Worker).
- **Private data subnet:** Multi-AZ RDS PostgreSQL + ElastiCache Redis.
- **S3:** Cloud save archives & media bucket (versioned).
- **CloudFront:** CDN in front of S3.

## Usage

### 1. Install Terraform (Windows)

```powershell
winget install Hashicorp.Terraform
```

### 2. Build and push the backend image to ECR

```powershell
docker build -t echoes-backend:latest backend
docker tag echoes-backend:latest 773005956465.dkr.ecr.us-east-1.amazonaws.com/echoes-of-logic-backend:latest
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin 773005956465.dkr.ecr.us-east-1.amazonaws.com
docker push 773005956465.dkr.ecr.us-east-1.amazonaws.com/echoes-of-logic-backend:latest
```

```bash
cd backend
docker build -t echoes-backend:latest .
docker tag echoes-backend:latest 773005956465.dkr.ecr.us-east-1.amazonaws.com/echoes-of-logic-backend:latest
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin 773005956465.dkr.ecr.us-east-1.amazonaws.com
docker push 773005956465.dkr.ecr.us-east-1.amazonaws.com/echoes-of-logic-backend:latest
```

### 3. Initialize and apply Terraform

```powershell
cd infra/aws
terraform init
terraform apply -var="db_password=..." -var="jwt_secret=..." -var="container_image=773005956465.dkr.ecr.us-east-1.amazonaws.com/echoes-of-logic-backend:latest"
```

```bash
cd infra/aws
terraform init
terraform apply -var="db_password=..." -var="jwt_secret=..." -var="container_image=773005956465.dkr.ecr.us-east-1.amazonaws.com/echoes-of-logic-backend:latest"
```

## Notes

- Container image must be pushed to ECR and `container_image` variable updated.
- Secrets should be sourced from AWS Secrets Manager in production.
- The backend runs in two roles (`SERVER_ROLE=api` / `SERVER_ROLE=worker`); both use the same image.
