variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "project_name" {
  type    = string
  default = "echoes-of-logic"
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "container_image" {
  type    = string
  default = "echoes-backend:latest"
}

variable "db_username" {
  type    = string
  default = "echoes"
}

variable "db_password" {
  type      = string
  sensitive = true
}

variable "jwt_secret" {
  type      = string
  sensitive = true
}

variable "single_az_dev" {
  type    = bool
  default = true
}

variable "aws_session_token" {
  type      = string
  default   = ""
  sensitive = true
}
