variable "region" {
  description = "Region del plan gratuito de la cuenta."
  type        = string
  default     = "us-east-2"
}

variable "web_domain" {
  type    = string
  default = "aws.apugo.lat"
}

variable "api_domain" {
  type    = string
  default = "api-aws.apugo.lat"
}

variable "alert_email" {
  description = "Correo para alertas de gasto y disponibilidad."
  type        = string
}

variable "github_repo" {
  type    = string
  default = "Juanjo166/apugo-quechua"
}

variable "firebase_project_id" {
  type    = string
  default = "apugo-a6a3e"
}

variable "api_min" {
  type    = number
  default = 2
}

variable "api_max" {
  type    = number
  default = 6
}

variable "db_secret_version" {
  description = "Incrementar para rotar la contrasena de PostgreSQL."
  type        = number
  default     = 1
}
