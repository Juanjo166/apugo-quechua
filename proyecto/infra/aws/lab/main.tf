# Laboratorio temporal de carga de escritura. Estado propio: se crea para el
# ensayo y se elimina con "terraform destroy" sin afectar a la aplicacion.
terraform {
  required_version = ">= 1.11"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 6.0" }
  }
}

provider "aws" {
  region = "us-east-2"
  default_tags { tags = { Project = "apugo", Purpose = "write-lab" } }
}

variable "replicas" {
  type    = number
  default = 2
}

variable "cpu" {
  type    = number
  default = 256
}

variable "memory" {
  type    = number
  default = 512
}

data "aws_vpc" "main" {
  tags = { Name = "apugo" }
}

data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.main.id]
  }
  tags = { Name = "apugo-public-*" }
}

data "aws_security_group" "api" {
  vpc_id = data.aws_vpc.main.id
  name   = "apugo-api"
}

data "aws_ecr_repository" "api" {
  name = "apugo-api"
}

data "aws_iam_role" "execution" {
  name = "apugo-api-execution"
}

data "aws_secretsmanager_secret" "database_url" {
  name = "apugo/database-url"
}

data "aws_elasticache_replication_group" "main" {
  replication_group_id = "apugo"
}

# El balanceador interno, las copias y k6 comparten el grupo de la API.
resource "aws_vpc_security_group_ingress_rule" "self" {
  for_each                     = toset(["80", "3000"])
  security_group_id            = data.aws_security_group.api.id
  referenced_security_group_id = data.aws_security_group.api.id
  ip_protocol                  = "tcp"
  from_port                    = tonumber(each.value)
  to_port                      = tonumber(each.value)
}

resource "aws_lb" "lab" {
  name               = "apugo-writelab"
  internal           = true
  load_balancer_type = "application"
  subnets            = data.aws_subnets.public.ids
  security_groups    = [data.aws_security_group.api.id]
}

resource "aws_lb_target_group" "lab" {
  name                 = "apugo-writelab"
  port                 = 3000
  protocol             = "HTTP"
  target_type          = "ip"
  vpc_id               = data.aws_vpc.main.id
  deregistration_delay = 5
  health_check {
    path              = "/health/live"
    interval          = 15
    timeout           = 10
    healthy_threshold = 2
    # No expulsar copias saturadas a mitad del ensayo.
    unhealthy_threshold = 10
  }
}

resource "aws_lb_listener" "lab" {
  load_balancer_arn = aws_lb.lab.arn
  port              = 80
  protocol          = "HTTP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.lab.arn
  }
}

locals {
  logs = {
    logDriver = "awslogs"
    options = {
      awslogs-group         = "/apugo/api"
      awslogs-region        = "us-east-2"
      awslogs-stream-prefix = "lab"
    }
  }
}

resource "aws_ecs_task_definition" "lab" {
  family                   = "apugo-writelab"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.cpu
  memory                   = var.memory
  execution_role_arn       = data.aws_iam_role.execution.arn
  container_definitions = jsonencode([{
    name            = "api"
    image           = "${data.aws_ecr_repository.api.repository_url}:writelab"
    essential       = true
    command         = ["node", "test/write-scale-aws.manual.mjs", "serve"]
    portMappings    = [{ containerPort = 3000 }]
    linuxParameters = { initProcessEnabled = true }
    environment = [
      { name = "APUGO_CONFIRM_LAB", value = "write-scale-aws" },
      { name = "DATABASE_SSL_CA_BASE64", value = filebase64("${path.module}/../certs/rds-us-east-2.pem") },
      { name = "REDIS_URL", value = "rediss://${data.aws_elasticache_replication_group.main.primary_endpoint_address}:6379" },
    ]
    secrets          = [{ name = "DATABASE_URL", valueFrom = data.aws_secretsmanager_secret.database_url.arn }]
    logConfiguration = local.logs
  }])
}

resource "aws_ecs_service" "lab" {
  name                              = "apugo-writelab"
  cluster                           = "apugo"
  task_definition                   = aws_ecs_task_definition.lab.arn
  launch_type                       = "FARGATE"
  desired_count                     = var.replicas
  wait_for_steady_state             = true
  health_check_grace_period_seconds = 60
  network_configuration {
    subnets          = data.aws_subnets.public.ids
    security_groups  = [data.aws_security_group.api.id]
    assign_public_ip = true
  }
  load_balancer {
    target_group_arn = aws_lb_target_group.lab.arn
    container_name   = "api"
    container_port   = 3000
  }
  depends_on = [aws_lb_listener.lab]
}

resource "aws_ecs_task_definition" "k6" {
  family                   = "apugo-k6"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 4096
  memory                   = 8192
  execution_role_arn       = data.aws_iam_role.execution.arn
  container_definitions = jsonencode([{
    name       = "k6"
    image      = "${data.aws_ecr_repository.api.repository_url}:k6lab"
    essential  = true
    entryPoint = ["sh", "-c"]
    command    = ["k6 run --quiet --summary-export=/tmp/s.json /scripts/write-scale.k6.js; c=$?; echo SUMMARY; tr -d '\\n' < /tmp/s.json; echo; exit $c"]
    ulimits    = [{ name = "nofile", softLimit = 65536, hardLimit = 65536 }]
    environment = [
      { name = "APUGO_CONFIRM_LOCAL_LOAD", value = "write-scale-aws" },
      { name = "APUGO_WRITE_TARGET", value = "http://${aws_lb.lab.dns_name}" },
      { name = "K6_NO_USAGE_REPORT", value = "true" },
    ]
    logConfiguration = local.logs
  }])
}

output "red" {
  value = "awsvpcConfiguration={subnets=[${join(",", data.aws_subnets.public.ids)}],securityGroups=[${data.aws_security_group.api.id}],assignPublicIp=ENABLED}"
}
