# 🚀 09-ci-cd — Terraform en GitHub Actions

> Clase 09 del [Curso Terraform](../README.md). Continúa a [`08-import`](../08-import/README.md):
> se asume que ya sabes crear recursos, usar un backend remoto y leer un plan.

Hasta ahora Terraform corría en tu máquina. Esta clase lo lleva a un **runner de GitHub Actions**:
cada pull request genera un `plan`, cada push a `main` lo aplica, y también puedes lanzarlo a mano
cuando quieras. El estado vive en S3 (clase 04) y
las credenciales de AWS en **secrets**, nunca en el repositorio.

La idea de la clase: automatizar el ciclo `init → fmt → validate → plan → apply` para que la
infraestructura se revise y despliegue como cualquier otro cambio de código.

---

## 📖 Tabla de contenidos

- [🎯 Objetivos](#-objetivos)
- [🚩 Punto de partida](#-punto-de-partida)
- [🧭 Arquitectura](#-arquitectura)
- [📁 Estructura de archivos](#-estructura-de-archivos)
- [🔧 El workflow](#-el-workflow)
- [🔀 Pull request vs. push vs. manual](#-pull-request-vs-push-vs-manual)
- [🔐 Secrets](#-secrets)
- [🚀 Cómo configurarlo](#-cómo-configurarlo)
- [💻 Ejecutarlo en local](#-ejecutarlo-en-local)
- [📊 Variables de la clase](#-variables-de-la-clase)
- [💡 Buenas prácticas](#-buenas-prácticas)
- [🚨 Errores comunes](#-errores-comunes)
- [🧹 Limpieza](#-limpieza)
- [✅ Checklist](#-checklist)
- [🔜 Siguiente](#-siguiente)

---

## 🎯 Objetivos

| # | Objetivo |
|---|----------|
| 1 | Entender qué hace cada paso del workflow. |
| 2 | Distinguir `pull_request` (plan) de `push` (apply). |
| 3 | Configurar las credenciales como secrets del repositorio. |
| 4 | Inicializar el backend remoto desde CI con `-backend-config`. |
| 5 | Reproducir el mismo flujo en local. |

---

## 🚩 Punto de partida

Se asume de las clases anteriores:

- El ciclo `init → validate → plan → apply` ([01-intro](../01-intro/README.md)).
- Backend remoto en S3 y `-backend-config` ([04-estado-remoto](../04-estado-remoto/README.md)).
- Módulos y buenas prácticas ([07-modulos](../07-modulos/README.md)).

Lo nuevo de esta clase: **ejecutar Terraform desde un pipeline** y manejar credenciales con secrets.

> ⚠️ Un push a `main` con cambios en `09-ci-cd/**` **despliega de verdad** en AWS. Revísalo como un
> deploy, no como una validación.

---

## 🧭 Arquitectura

El runner de GitHub ejecuta Terraform; Terraform habla con AWS y guarda el estado en S3.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../diagrams/09-ci-cd-arquitectura-dark.png">
  <img alt="GitHub Actions ejecuta Terraform, que crea el bucket y publica el index.html en AWS y guarda el estado en S3" src="../diagrams/09-ci-cd-arquitectura.png" width="800">
</picture>

<sub>Iconos: GitHub (svgl), GitHub Actions (devicon), Terraform (svgl), AWS Architecture Icons, Lucide. Fuente editable: [`diagrams/09-ci-cd-arquitectura.html`](../diagrams/09-ci-cd-arquitectura.html).</sub>

La infraestructura de la clase es mínima (un bucket S3 y el objeto que publica); lo importante es **el
camino**: evento de GitHub → runner → Terraform → AWS, con el estado fuera del runner.

---

## 📁 Estructura de archivos

```
09-ci-cd/
├── main.tf          # provider + bucket S3 + objeto index.html
├── variables.tf     # 4 variables, todas con default
├── terraform.tfvars.example # valores de ejemplo (se versiona)
├── terraform.tfvars # valores reales (ignorado por git)
├── backend.tf       # backend s3 (bucket vacío; región us-east-2)
└── .github/
    └── workflows/
        └── terraform-ci-cd.yml
```

El workflow **no** está dentro de la carpeta de la clase: GitHub solo lee `.github/workflows/` en la
raíz del repositorio. Por eso define `working-directory: 09-ci-cd`.

---

## 🔧 El workflow

Se dispara cuando cambia algo en `09-ci-cd/` o a mano desde **Actions → Run workflow**:

```yaml
on:
  push:
    branches: [ main ]
    paths: [ "09-ci-cd/**" ]
  pull_request:
    branches: [ main ]
    paths: [ "09-ci-cd/**" ]
  workflow_dispatch:   # botón "Run workflow"
```

Pasos del job:

| # | Paso | Qué hace |
|---|------|----------|
| 1 | `actions/checkout` | Descarga el repositorio en el runner. |
| 2 | `hashicorp/setup-terraform` | Instala Terraform. |
| 3 | `aws-actions/configure-aws-credentials` | Carga las credenciales desde los secrets. |
| 4 | `terraform init -backend-config=...` | Conecta el backend S3 con el bucket del secret. |
| 5 | `terraform fmt --check` | Avisa si hay archivos sin formato (`continue-on-error`). |
| 6 | `terraform validate` | Valida la configuración. |
| 7 | `terraform plan -out plan.out` | Genera el plan y lo guarda. |
| 8 | `terraform apply plan.out` | En `push` a `main` o en un run manual. |

> 💡 El `apply` crea **dos** recursos: el bucket `${org}new-${project}-${env}-ci-cd` y el objeto
> `index.html` dentro de él. El sufijo `new` está porque los nombres de S3 son globales.

---

## 🔀 Pull request vs. push vs. manual

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../diagrams/09-ci-cd-flujo-dark.png">
  <img alt="Flujo: el evento dispara init y plan; un push a main o un run manual además aplica y crea el bucket y publica el índice" src="../diagrams/09-ci-cd-flujo.png" width="1000">
</picture>

<sub>Flowchart (skill `diagram-design`). Fuente editable: [`diagrams/09-ci-cd-flujo.html`](../diagrams/09-ci-cd-flujo.html).</sub>

| Evento | Qué corre | Toca AWS |
|--------|-----------|----------|
| **Pull request** | init → fmt → validate → **plan** | No (solo lee el estado y la nube) |
| **Push a `main`** | Todo lo anterior + **apply** | **Sí**: crea/actualiza recursos |
| **Manual** (`Run workflow`) | Todo lo anterior + **apply** | **Sí**: deploy a demanda |

Este es el patrón "plan en el PR, apply al mergear". Si quieres más control, añade un environment con
aprobación manual o restringe quién puede hacer push a `main`.

---

## 🔐 Secrets

En **Settings → Secrets and variables → Actions** del repositorio:

| Secret | Uso |
|--------|-----|
| `AWS_ACCESS_KEY_ID` | Credencial del usuario IAM de CI. |
| `AWS_SECRET_ACCESS_KEY` | Secreto del mismo usuario. |
| `S3_BUCKET_NAME` | Bucket donde vive el `terraform.tfstate`. |

El workflow los inyecta como variables; **nunca** se escriben en el repo. Si faltan, el `init` o la
configuración de credenciales fallan.

---

## 🚀 Cómo configurarlo

1. **Crea el usuario IAM de CI** (sin acceso a consola) con permisos sobre el bucket de estado y el de
   la clase. El provider lee y escribe varios atributos (tags, versioning, policy…), así que para el
   laboratorio usa `AmazonS3FullAccess`; en producción, limita a los ARNs y acciones necesarias.
2. **Genera una Access Key** en *Security credentials* y guárdala solo en los secrets.
3. **Crea el bucket de estado** (o reutiliza uno) y pon su nombre en `S3_BUCKET_NAME`. El backend de
   `backend.tf` tiene el `bucket` vacío a propósito: se completa con `-backend-config` (la región ya
   está puesta).
4. **Haz push a `main`** cambiando algo en `09-ci-cd/` o lanza el workflow a mano
   (**Actions → Terraform Deploy - 09-ci-cd → Run workflow**, rama `main`).

> 💡 En un proyecto real, evita Access Keys de larga duración: usa **OIDC** entre GitHub y AWS
> (`configure-aws-credentials` con `role-to-assume`). Las claves fijas son lo más simple para el
> laboratorio.

---

## 💻 Ejecutarlo en local

El workflow no es magia: son los mismos comandos.

```sh
cd 09-ci-cd
# opcional: fijar los valores en un tfvars (si no existe el tuyo)
[ -f terraform.tfvars ] || cp terraform.tfvars.example terraform.tfvars
terraform init \
  -backend-config="bucket=mi-bucket-de-estado" \
  -backend-config="region=us-east-2"
terraform fmt
terraform validate
terraform plan -out plan.out
terraform apply plan.out
```

El plan muestra `2 to add`: el bucket y el objeto. Al terminar puedes verlos con
`terraform output bucket_name` y `terraform output object_url`.

Sin `-backend-config` del bucket, el `init` falla (`Invalid Value: the value cannot be empty`):
igual que en la clase 04.

> 🔎 La clase usa `us-east-2` (la región del proyecto). Si tu cuenta vive en otra, cambia el provider,
> el backend y el `aws-region` del workflow.

---

## 📊 Variables de la clase

| Variable | Tipo | Default | Para qué |
|----------|------|---------|----------|
| `region` | `string` | `us-east-2` | Región del provider. |
| `org_name` | `string` | `felipecorp` | Primera parte del nombre del bucket. |
| `project_name` | `string` | `tfcourse` | Segunda parte. |
| `environment` | `string` | `dev` | Tercera parte. |

Todas tienen default, así que la clase funciona sin `terraform.tfvars`. El `.example` documenta los
valores y el `.tfvars` real (ignorado por git) los fija si quieres cambiarlos.

---

## 💡 Buenas prácticas

- **Plan en PR, apply al mergear**: el revisor ve el diff antes de tocar AWS.
- Permisos mínimos para el usuario de CI; nada de `AdministratorAccess` por comodidad.
- Prefiere **OIDC** a Access Keys de larga duración.
- Protege `main`: required checks, revisión obligatoria y, si puedes, environments con aprobación.
- Añade `concurrency` al workflow para que dos `apply` no se pisen (además del lock del estado).
- Fija versiones de las actions (`@v5`, `@v4`) y de Terraform.
- No pongas `terraform.tfvars` ni secretos en el repo: usa `TF_VAR_*` o inputs del workflow.
- El `fmt --check` con `continue-on-error` solo avisa; si quieres bloquear el merge, quita esa opción.

---

## 🚨 Errores comunes

| Síntoma | Causa | Solución |
|---------|-------|----------|
| `Missing region value` / `Invalid Value` en `init` | Faltan los `-backend-config` del bucket y la región. | Pasarlos (o configurarlos como secrets en CI). |
| `No valid credential sources found` | Los secrets no están o el workflow no los inyecta. | Revisar `AWS_ACCESS_KEY_ID` y `AWS_SECRET_ACCESS_KEY`. |
| `AccessDenied` en `plan`/`apply` | El usuario de CI no tiene permisos (incluye `s3:GetBucketTagging` y otras lecturas). | Para el lab, `AmazonS3FullAccess`; en producción, ajustar la política. |
| `BucketAlreadyExists` al aplicar | El nombre del bucket es global y está tomado (por eso el código agrega `new`). | Cambiar `org_name`/`project_name`/`environment`, o agregar un sufijo único como el account ID. |
| El workflow no se ejecuta | Cambiaste fuera de `09-ci-cd/` (filtro `paths`). | Tocar un archivo dentro de la carpeta o ajustar el filtro. |
| `fmt --check` falla pero el job sigue verde | `continue-on-error: true`. | Formatear con `terraform fmt` o quitar esa opción. |
| Dos ejecuciones se pisan | `apply` concurrente. | Añadir `concurrency` y confiar en el lock del backend. |

---

## 🧹 Limpieza

La clase crea un bucket y un objeto; destrúyelos para no dejarlos:

```sh
cd 09-ci-cd
terraform init \
  -backend-config="bucket=mi-bucket-de-estado" \
  -backend-config="region=us-east-2"
terraform destroy
```

`force_destroy = true` permite borrar el bucket aunque tenga objetos. El **estado** queda en el bucket
del backend: no se borra con `destroy`; si quieres limpiarlo, elimina el objeto
`terraform/ci-cd/terraform.tfstate` del bucket de estado.

> ⚠️ No borres el bucket de estado sin revisar qué otros proyectos lo usan.

---

## ✅ Checklist

- [ ] Entiendo qué hace cada paso del workflow.
- [ ] Sé qué corre en un PR y qué corre en un push a `main`.
- [ ] Los tres secrets están configurados.
- [ ] Un push a `09-ci-cd/` dispara el workflow y se ve en Actions.
- [ ] El plan del PR coincide con lo que se aplica al mergear.
- [ ] Reproduje el flujo en local con `-backend-config`.
- [ ] El objeto `index.html` existe dentro del bucket.
- [ ] Destruí el bucket y el objeto de la clase.

---

## 🔜 Siguiente

Fin del recorrido: ya pasaste por recursos, variables, outputs, estado remoto, `data`, redes, módulos,
`import` y CI/CD. Ideas para seguir:

- [Terraform Registry](https://registry.terraform.io/): usa módulos publicados en vez de copiar carpetas.
- `terraform test` y `terratest` para probar la configuración.
- Políticas como código (`tflint`, `checkov`, `trivy`) en el mismo pipeline.
- Remotos alternativos: Terraform Cloud, Azure Storage, GCS.

Vuelve al [README del curso](../README.md) para repasar el mapa completo.
