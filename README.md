# 🌱 Curso Terraform

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

Curso práctico de **Terraform sobre AWS**. Se empieza creando un primer recurso y se avanza hasta
módulos reutilizables y CI/CD. Cada clase es un proyecto independiente que se puede ejecutar solo,
con su propio estado, así que puedes entrar por cualquier punto.

> **¿Primera vez con Terraform?** Empieza por [01-intro](./01-intro/README.md).
> **¿Ya lo conoces?** Ve directo a la [tabla de clases](#-3-clases-del-curso).

## 📖 Tabla de contenidos

- [1. Requisitos](#-1-requisitos)
- [2. Cómo usar el repositorio](#-2-cómo-usar-el-repositorio)
- [3. Clases del curso](#-3-clases-del-curso)
- [4. Comandos esenciales](#-4-comandos-esenciales)
- [5. Variables](#-5-variables)
- [6. Estado y backend remoto](#-6-estado-y-backend-remoto)
- [7. CI/CD con GitHub Actions](#-7-cicd-con-github-actions)
- [8. Terraform Registry](#-8-terraform-registry)
- [9. `data` vs `import`](#-9-data-vs-import)
- [10. Makefile](#-10-makefile)
- [11. Utilidades](#-11-utilidades)
- [12. Diagramas](#-12-diagramas)
- [Licencia](#-licencia)

---

## 🎓 1. Requisitos

| Herramienta | Para qué |
|-------------|----------|
| **Terraform ≥ 1.10** | Todo el curso (`use_lockfile` del backend S3 requiere 1.10+). Probado con `1.17.3` y el provider AWS `6.41.0`. |
| **Cuenta de AWS** | Las clases crean recursos reales (IAM, S3, EC2, Lambda y API Gateway). |
| **Credenciales en el entorno** | `aws configure`, `AWS_PROFILE` o variables `AWS_*`. |
| *Opcional:* `make` | Atajos de los comandos de Terraform (ver [§10](#-10-makefile)). |
| *Opcional:* `graphviz` | Para `terraform graph`. |

Comprueba que todo responde antes de empezar:

```sh
terraform version
aws sts get-caller-identity   # debe devolver tu cuenta y usuario/rol
```

> 🔒 No hay credenciales en el repositorio. Los `.tfvars` locales están en `.gitignore` porque pueden
> contener valores sensibles.

---

## 🚀 2. Cómo usar el repositorio

Cada directorio numerado es un **root module independiente**: tiene sus propios archivos, su propio
estado y no depende de las demás clases.

```
curso_terraform/
├── 01-intro … 10-hola-mundo-lambda-api/   # una carpeta por clase = un root module de Terraform
├── diagrams/              # diagramas de arquitectura (fuente HTML + PNG)
├── .github/workflows/     # CI/CD de la clase 09
├── Makefile               # atajos a nivel de repositorio
└── README.md
```

El flujo es siempre el mismo, **dentro** del directorio de la clase:

```sh
cd 01-intro
cp terraform.tfvars.example terraform.tfvars   # solo 01, 06 y 07 lo necesitan
terraform init
terraform fmt
terraform validate
terraform plan -out plan.out
terraform apply plan.out

# al terminar la práctica
terraform destroy
```

Tres detalles que ahorran dolores de cabeza:

- **`terraform.tfvars`**: cópialo desde `terraform.tfvars.example` en `01-intro`, `03-almacenamiento`,
  `04-estado-remoto`, `05-data`, `06-ec2` y `07-modulos` (en 06 y 07 debes completar `key_name` con un
  key pair tuyo). En `04` el `.tfvars` solo define la región del **provider**; la región y el bucket del
  **estado** van en `backend.config` (también ignorado).
- **Backend remoto**: `04-estado-remoto` y `09-ci-cd` usan un backend S3 con `bucket` vacío, así que
  un `init` normal falla a propósito. Inicialízalos con
  `terraform init -backend-config="bucket=mi-bucket" -backend-config="region=us-east-1"`.
- **Siempre limpia**: `terraform destroy` al terminar la práctica, para no dejar recursos ni costos.

---

## 📌 3. Clases del curso

| Clase | Qué aprendes |
|-------|--------------|
| [**01-intro** 📄](./01-intro/README.md) | Tu primer recurso en AWS (usuario IAM), variables, `.tfvars` y el ciclo `init → plan → apply → destroy`. |
| [**02-outputs** 📄](./02-outputs/README.md) | Declarar `outputs`, leerlos con `terraform output` (`-raw`, `-json`) y usarlos como interfaz entre configuraciones. |
| [**03-almacenamiento** 📄](./03-almacenamiento/README.md) | Bucket S3, etiquetas centralizadas en `locals` y outputs para nombre y ARN. |
| [**04-estado-remoto** 📄](./04-estado-remoto/README.md) | Mover el estado a un backend `s3`, `-backend-config` y bloqueo con `use_lockfile`. |
| [**05-data** 📄](./05-data/README.md) | Leer una policy administrada por AWS con un `data` source y adjuntarla a un usuario nuevo. |
| [**06-ec2** 📄](./06-ec2/README.md) | VPC pública completa (subnet, IGW, ruta, security group) y una instancia con Apache vía `user_data`. |
| [**07-modulos** 📄](./07-modulos/README.md) | Refactoriza la infraestructura de 06 en tres módulos reutilizables: `networking`, `security` y `compute`. |
| [**08-import** 📄](./08-import/README.md) | Adopta un bucket S3 que ya existía con un bloque `import`, le habilita el versionado y lo protege con `prevent_destroy`. |
| [**09-ci-cd** 📄](./09-ci-cd/README.md) | Pipeline con GitHub Actions: valida, planifica y aplica al hacer push a `main`. |
| [**10-hola-mundo-lambda-api** 📄](./10-hola-mundo-lambda-api/README.md) | Dos funciones Lambda en Python, empaquetadas con `archive_file` y expuestas con una API Gateway HTTP API: `GET /hello` y `POST /echo`. |

<sub>📄 = clase con guía completa · 📁 = código de la clase (sin README todavía)</sub>

**Ruta sugerida:** `01 → 02 → 03 → 04 → 05 → 06 → 07 → 08 → 09 → 10`. Las clases 04, 05 y 08 usan
recursos que debes tener creados antes:

| Clase | Necesita |
|-------|----------|
| `04-estado-remoto` | Un bucket S3 existente para el estado |
| `06-ec2` | Un key pair EC2 en la región elegida (`key_name`) |
| `08-import` | El bucket S3 `afperdomocorp-curso-terraform-import` (o uno tuyo) |
| `09-ci-cd` | Un bucket de estado y los secrets de GitHub (§7) |

---

## 🧰 4. Comandos esenciales

| Comando | Qué hace |
|---------|----------|
| `terraform init` | Prepara el directorio: descarga providers/módulos y crea `.terraform/`. |
| `terraform fmt -recursive` | Aplica el estilo oficial de HashiCorp. |
| `terraform validate` | Verifica sintaxis y referencias internas (requiere `init`). |
| `terraform plan -out plan.out` | Compara tu código contra la nube real y guarda el plan. |
| `terraform show plan.out` | Lee un plan guardado sin volver a calcularlo. |
| `terraform apply plan.out` | Ejecuta el plan revisado (sin pedir confirmación). |
| `terraform output` | Muestra los valores de salida del módulo raíz. |
| `terraform state list` | Lista los recursos que Terraform está gestionando. |
| `terraform destroy` | Elimina lo declarado en la configuración. |
| `terraform graph` | Genera el grafo de dependencias en formato DOT. |

> Un `plan` **no** crea nada y un `apply` sin `plan.out` pide confirmación escribiendo `yes`.
> El error de una región de AWS inexistente aparece en el `plan`, no en el `init`.

### Otros comandos útiles

| Comando | Para qué |
|---------|----------|
| `console` | Probar expresiones de Terraform en una consola interactiva. |
| `force-unlock` | Liberar un bloqueo de estado atascado. |
| `get` | Instalar o actualizar módulos remotos. |
| `import` | Asociar un recurso existente con un recurso declarado. |
| `login` / `logout` | Guardar o borrar credenciales de un host remoto (Terraform Cloud). |
| `modules` | Listar los módulos declarados. |
| `providers` | Ver providers y versiones en uso. |
| `refresh` | Sincronizar el estado con la infraestructura real. |
| `state` | Administración avanzada del estado (`mv`, `rm`, `show`…). |
| `taint` / `untaint` | Marcar un recurso para recrearlo, o quitar la marca. |
| `workspace` | Gestionar workspaces (`list`, `new`, `select`). |
| `version` | Ver la versión instalada de Terraform. |

---

## 📦 5. Variables

Hay dos archivos, y la diferencia importa:

| Archivo | Qué contiene | ¿Se versiona? |
|---------|--------------|---------------|
| `variables.tf` | **Declaración**: nombre, `type`, `description`, `default`. | Sí |
| `terraform.tfvars` | **Valores** concretos del entorno. | No (`.gitignore`) |

```hcl
variable "project_name" {
  type        = string
  default     = "curso_terraform"
  description = "Nombre del proyecto usado en recursos y etiquetas"
}
```

Se pueden pasar de varias formas; de menor a mayor precedencia:

1. `default` de la variable
2. Variables de entorno `TF_VAR_project_name=...`
3. `terraform.tfvars` y `*.auto.tfvars`
4. `-var-file` / `-var` (si se repiten, gana el último)

```sh
terraform plan -var="project_name=demo"
terraform plan -var-file="prod.tfvars"
export TF_VAR_project_name=demo
```

> Se explican a fondo en [01-intro](./01-intro/README.md) (§ Variables) y los `locals` en
> [07-modulos](./07-modulos/README.md).

---

## 💾 6. Estado y backend remoto

Terraform guarda en `terraform.tfstate` el mapa entre tu código y los recursos reales. Sin ese
archivo no sabe qué existe: **es la pieza más importante del proyecto**.

- **Local** (la mayoría de las clases: 01–03 y 05–08): un `terraform.tfstate` en la carpeta. Sirve
  para aprender, no para trabajar en equipo.
- **Remoto** ([04-estado-remoto](./04-estado-remoto/) y [09-ci-cd](./09-ci-cd/)): el estado vive en
  S3, cifrado, con bloqueo para evitar dos `apply` a la vez.

```hcl
terraform {
  backend "s3" {
    bucket       = "mi-bucket-terraform"
    key          = "terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true   # bloqueo nativo de S3 (sin DynamoDB)
  }
}
```

Buenas prácticas: no versionar el `.tfstate`, proteger el bucket (cifrado + acceso mínimo) y usar
backend remoto en cuanto haya más de una persona. Terraform Cloud, Azure Storage y GCS son
alternativas válidas al backend S3.

---

## 🔁 7. CI/CD con GitHub Actions

El workflow [`terraform-ci-cd.yml`](./.github/workflows/terraform-ci-cd.yml) trabaja sobre
`09-ci-cd/` y se dispara solo cuando cambia algo en esa carpeta:

| Evento | Qué ejecuta |
|--------|-------------|
| **Pull request** | `init` → `fmt --check` → `validate` → `plan` (no modifica AWS) |
| **Push a `main`** | Lo anterior + `apply plan.out` → **crea infraestructura real en AWS** |

> ⚠️ Un push a `main` con cambios en `09-ci-cd/` **despliega**. Revísalo como un deploy, no como una
> validación.

Secrets necesarios en **Settings → Secrets and variables → Actions**:

| Secret | Uso |
|--------|-----|
| `AWS_ACCESS_KEY_ID` | Credencial del usuario IAM de CI |
| `AWS_SECRET_ACCESS_KEY` | Secreto del mismo usuario |
| `S3_BUCKET_NAME` | Bucket donde vive el estado |

Para crear esas credenciales: **IAM → Users → Create user**, sin acceso a consola, con permisos
sobre el bucket de estado y los recursos que gestiona `09-ci-cd`. Genera la *Access Key* en
*Security credentials* y guárdala solo en los secrets de GitHub.

---

## 🌐 8. Terraform Registry

El [Registry](https://registry.terraform.io/) es el catálogo oficial de providers y módulos:

- Los providers se declaran en `required_providers` y `terraform init` los descarga.
- Un módulo se referencia con `source = "registry.terraform.io/<NAMESPACE>/<NAME>/<PROVIDER>"`.
- Reutilizar módulos del Registry acelera el trabajo y estandariza patrones.

---

## 🔎 9. `data` vs `import`

Dos formas de trabajar con recursos que ya existen, con propósitos distintos:

| | `data` source | `terraform import` |
|---|---|---|
| Propósito | **Leer** información de un recurso existente. | **Adoptar** el recurso en el estado. |
| Crea recurso | No. Solo consulta. | No crea, pero lo vincula al recurso declarado. |
| Lo gestiona Terraform | No. | Sí, a partir de la importación. |
| Uso típico | Consultar IDs, ARNs o configuración. | Administrar algo que ya existe sin recrearlo. |
| En el curso | [05-data](./05-data/) lee una policy administrada por AWS. | [08-import](./08-import/) importa un bucket S3. |

---

## 🧰 10. Makefile

El [Makefile](./Makefile) solo contiene comandos que operan sobre todo el repositorio. Cada clase
es un root module independiente, así que `init`, `plan`, `apply` y `destroy` se ejecutan dentro de
su directorio:

```sh
cd 06-ec2
terraform init
terraform plan -out=plan.out
terraform apply plan.out
```

Desde la raíz:

```sh
make help          # lista los comandos disponibles
make fmt           # formatea todo el repositorio
make all-init      # inicializa todas las clases detectadas
make all-validate  # valida todas las clases detectadas
make all-check     # init + formato + validación de todas las clases
make clean         # elimina .terraform (libera espacio; conserva el estado)
make clean-all     # limpieza total: .terraform + plan.out
```

| Grupo | Comandos |
|-------|----------|
| **Repositorio** | `help`, `version`, `fmt`, `fmt-check` |
| **Clases** | `all-init`, `all-validate`, `all-check` |
| **Limpieza** | `clean`, `clean-plan`, `clean-all` |

Variables: `TF` (binario), `PLAN` (nombre del plan) y `SKIP` (clases excluidas de `all-*`).
Por defecto se excluyen `04-estado-remoto` y `09-ci-cd`, porque usan backend remoto y necesitan
`-backend-config`; inicialízalas desde su directorio. Si ya están configuradas, inclúyelas con
`SKIP=`, por ejemplo `make all-validate SKIP=09-ci-cd`.

`make clean` borra los directorios `.terraform` de todas las clases, que es donde viven los
providers descargados (el provider AWS ocupa ~830 MB por clase). No toca `terraform.tfstate` ni
los `plan.out`: al volver a usar una clase hay que ejecutar `terraform init`. Para borrar también
los `plan.out` locales usa `make clean-all` o `make clean-plan`; se regeneran con
`terraform plan -out=plan.out`.

> `clean` no destruye recursos de AWS. Para eliminarlos, entra en la clase y ejecuta
> `terraform destroy`.

---

## 📤 11. Utilidades

Sufijo aleatorio para nombres de recursos que deben ser únicos (requiere el provider `random`):

```hcl
resource "random_string" "suffix" {
  length  = 4
  special = false
  upper   = false
}
```

---

## 📐 12. Diagramas

Los diagramas de arquitectura de las clases viven en [`diagrams/`](./diagrams/) como fuente HTML
(autocontenida) más PNG en tema claro y oscuro. Se referencian desde el README de cada clase y no se
regeneran en CI. Los flujos y secuencias, en cambio, son **Mermaid** dentro de cada README.

---

## 📜 Licencia

Este proyecto está bajo la licencia MIT. Consulta el archivo [`LICENSE`](./LICENSE) para más detalles.
