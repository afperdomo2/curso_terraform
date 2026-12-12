# Mapa de conceptos por clase

Qué introduce cada clase y qué se asume. Úsalo para **no repetir** teoría: si un concepto ya está
en una clase anterior, se enlaza en vez de explicarse otra vez. Actualízalo al documentar una clase.

| Clase | Concepto nuevo | Asume | Recursos AWS | Doc |
|-------|----------------|-------|--------------|-----|
| `01-intro` | Primer recurso, variables, `.tfvars`, ciclo `init → plan → apply → destroy`, estado local | — | `aws_iam_user` | ✅ README |
| `02-outputs` | `outputs`, `terraform output` (`-raw`, `-json`), contrato entre configuraciones | `01` (recursos, variables, ciclo) | `aws_iam_user` | ✅ README |
| `03-almacenamiento` | `locals` / `common_tags`, bucket S3, `force_destroy`, nombres compuestos | `01` y `02` (los outputs **no** se repiten) | `aws_s3_bucket` | ✅ README |
| `04-estado-remoto` | Backend `s3`, `-backend-config`, `use_lockfile`, `init -migrate-state` | `01` (estado local) | backend S3 (bucket existente) | ✅ README |
| `05-data` | `data` sources, `aws_iam_policy` (administrada), `aws_iam_user_policy_attachment` | `01` (recursos y variables) | policy administrada (existe) + `aws_iam_user` | ✅ README |
| `06-ec2` | Red completa (VPC, subnet, IGW, ruta, SG), `data aws_ami`, EC2 + `user_data`, `key_name` | `01`, `03` (`locals`), `05` (`data`) | VPC, EC2, SG | ✅ README |
| `07-modulos` | Módulos reutilizables, inputs/outputs entre módulos, refactor | `03` (locals), `06` (infra) | igual que `06` | ✅ README |
| `08-import` | Bloque `import {}` declarativo, `aws_s3_bucket_versioning`, `lifecycle.prevent_destroy` | `01`, `03` | bucket S3 existente | ✅ README |
| `09-ci-cd` | CI/CD con GitHub Actions, backend remoto en CI, secrets, apply que crea bucket + objeto | `04` (backend), `07` (módulos) | S3 (`aws_s3_bucket`, `aws_s3_object`), GitHub Actions | ✅ README |
| `10-hola-mundo-lambda-api` | Lambda con ZIP (`archive_file`), rol de ejecución vs `lambda_permission`, API Gateway HTTP API con dos rutas (`GET /hello`, `POST /echo`), payload `2.0` | `01` (ciclo/variables), `02` (outputs), `03` (locals), `05` (data) | `aws_lambda_function`, `aws_apigatewayv2_*`, `aws_iam_role` | ✅ README |

## Notas que ahorran trabajo al documentar

- **`02-outputs`**: la clase *no* adopta el usuario de `01`; es otro root module con otro estado. No
  escribas "reutiliza el usuario".
- **`03-almacenamiento`**: los archivos se llaman `local.tf` y `output.tf` (singular); a Terraform le
  da igual el nombre, pero lo habitual es `locals.tf` / `outputs.tf`. Los outputs ya se explicaron en
  `02`: aquí solo se listan.
- **`05-data`**: usa una policy administrada en vez de un grupo porque el plan Free bloquea
  `iam:CreateGroup`/`AddUserToGroup` por SCP. El código usa `var.enviroment` (sic); documéntalo tal cual;
  no lo corrijas sin pedirlo.
- **`07-modulos`**: la infraestructura es **idéntica** a `06`; el diagrama y la documentación giran en
  torno a la composición en módulos, no a la topología. No dupliques el `stack-diagram` de 06 para la red.
- **`08-import`**: el código usa un **bloque `import {}`** (declarativo, Terraform ≥ 1.5), no el
  comando `terraform import`; el README de la clase explica ambos. El bucket que se importa es
  `afperdomocorp-curso-terraform-import` (creado fuera de Terraform) y `prevent_destroy` hace que
  `terraform destroy` falle a propósito.
- **`09-ci-cd`**: el workflow **aplica** en push a `main`, no solo planifica. Verificado en
  `.github/workflows/terraform-ci-cd.yml`.
- **`10-hola-mundo-lambda-api`**: dos funciones sobre **una sola** API Gateway HTTP API; el contraste
  `GET /hello` vs `POST /echo` es intencional. `archive_file` genera los ZIP en el plan (no en AWS) y
  `build/` está ignorado. No hay clase 11.
- **Plantillas de variables**: `06-ec2` y `07-modulos` requieren `key_name`; `01-intro` requiere
  `region` y `app_name` si no se copia el `.example`.
