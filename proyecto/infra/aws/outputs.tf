output "dns_validacion" {
  description = "CNAME de validacion para Cloudflare (DNS only)."
  value = {
    for o in concat(
      tolist(aws_acm_certificate.api.domain_validation_options),
      tolist(aws_acm_certificate.web.domain_validation_options),
    ) : o.domain_name => { nombre = o.resource_record_name, destino = o.resource_record_value }
  }
}

output "dns_publico" {
  description = "CNAME publicos para Cloudflare (DNS only)."
  value = {
    (var.web_domain) = aws_cloudfront_distribution.web.domain_name
    (var.api_domain) = aws_lb.api.dns_name
  }
}

output "github_variables" {
  description = "Variables del entorno aws en GitHub."
  value = {
    AWS_DEPLOY_ROLE   = aws_iam_role.deploy.arn
    AWS_ECR           = aws_ecr_repository.api.repository_url
    AWS_WEB_BUCKET    = aws_s3_bucket.web.bucket
    AWS_CLOUDFRONT_ID = aws_cloudfront_distribution.web.id
    AWS_SUBNETS       = join(",", aws_subnet.public[*].id)
    AWS_API_SG        = aws_security_group.api.id
  }
}
