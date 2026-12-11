# ApuGO en AWS

Entorno del trabajo final, en paralelo a Vercel/Railway/Supabase (Sprint 3).
Region `us-east-2`; el plan gratuito de la cuenta bloquea otras regiones salvo
el certificado de CloudFront (`us-east-1`).

| Componente | Servicio |
|---|---|
| Web `aws.apugo.lat` | S3 privado + CloudFront |
| API `api-aws.apugo.lat` | ALB + ECS Fargate: 2 a 6 copias en 2 zonas, segun CPU |
| PostgreSQL 17 | RDS en subred privada (una zona) |
| Cache | ElastiCache Valkey en subred privada |
| Tutor de IA | API Gateway + Lambda (reutiliza `proyecto/api/chatbot.js`) |
| Secretos, alertas | Secrets Manager, CloudWatch + SNS, Budgets |

Sin NAT Gateway, para ahorrar: las tareas tienen IP publica, pero su grupo de
seguridad solo acepta trafico del balanceador.

## Uso

```powershell
aws login --region us-east-2
Copy-Item terraform.tfvars.example terraform.tfvars   # poner el correo de alertas
terraform init
terraform plan
terraform apply
```

1. En la primera vez, crear antes los certificados
   (`-target=aws_acm_certificate.api -target=aws_acm_certificate.web`) y agregar
   en Cloudflare los CNAME de `terraform output dns_validacion` (DNS only).
2. Tras el `apply` completo, agregar los CNAME de `terraform output dns_publico`.
3. Cargar los secretos `apugo/firebase-service-account-base64` y
   `apugo/groq-api-key` con `aws secretsmanager put-secret-value`.
4. Publicar con el workflow [`deploy-aws.yml`](../../../.github/workflows/deploy-aws.yml).
   Entra con OIDC (sin claves guardadas) y usa las variables de
   `terraform output github_variables` en el entorno `aws` de GitHub.

El estado de Terraform es local y no se versiona: conservar `terraform.tfstate`.
La contrasena de PostgreSQL es efimera y no queda en el.

## Apagar

`terraform destroy` elimina todo y detiene el gasto (~2.50 USD/dia). RDS guarda
antes una instantanea final `apugo-final`.
