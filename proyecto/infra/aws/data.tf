# La contrasena es efimera y de solo escritura: no queda en el estado.
ephemeral "random_password" "db" {
  length  = 32
  special = false
}

resource "aws_db_subnet_group" "main" {
  name       = local.name
  subnet_ids = aws_subnet.private[*].id
}

resource "aws_db_instance" "main" {
  identifier                = local.name
  engine                    = "postgres"
  engine_version            = "17"
  instance_class            = "db.t4g.micro"
  allocated_storage         = 20
  storage_type              = "gp3"
  storage_encrypted         = true
  db_name                   = "apugo"
  username                  = "apugo"
  password_wo               = ephemeral.random_password.db.result
  password_wo_version       = var.db_secret_version
  db_subnet_group_name      = aws_db_subnet_group.main.name
  vpc_security_group_ids    = [aws_security_group.data.id]
  publicly_accessible       = false
  backup_retention_period   = 1
  copy_tags_to_snapshot     = true
  skip_final_snapshot       = false
  final_snapshot_identifier = "${local.name}-final"
}

resource "aws_secretsmanager_secret" "database_url" {
  name                    = "${local.name}/database-url"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "database_url" {
  secret_id                = aws_secretsmanager_secret.database_url.id
  secret_string_wo         = "postgresql://apugo:${ephemeral.random_password.db.result}@${aws_db_instance.main.endpoint}/apugo"
  secret_string_wo_version = var.db_secret_version
}

# Vacios: el titular de la cuenta carga los valores.
resource "aws_secretsmanager_secret" "firebase" {
  name                    = "${local.name}/firebase-service-account-base64"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret" "groq" {
  name                    = "${local.name}/groq-api-key"
  recovery_window_in_days = 0
}

resource "aws_elasticache_subnet_group" "main" {
  name       = local.name
  subnet_ids = aws_subnet.private[*].id
}

# Valkey es compatible con el protocolo Redis. Un nodo basta: la API es
# fail-open y sigue con PostgreSQL si la cache cae.
resource "aws_elasticache_replication_group" "main" {
  replication_group_id       = local.name
  description                = "Cache compartida de ApuGO"
  engine                     = "valkey"
  node_type                  = "cache.t4g.micro"
  num_cache_clusters         = 1
  automatic_failover_enabled = false
  transit_encryption_enabled = true
  at_rest_encryption_enabled = true
  subnet_group_name          = aws_elasticache_subnet_group.main.name
  security_group_ids         = [aws_security_group.data.id]
}
