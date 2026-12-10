# 🪣 03-almacenamiento — Buckets S3 y etiquetas con `locals`

> Clase 03 del [Curso Terraform](../README.md). Continúa a [`02-outputs`](../02-outputs/README.md):
> se asume que ya sabes variables, `outputs` y el ciclo `init → plan → apply`.

Hasta ahora todo pasaba en IAM. Esta clase crea el primer recurso que **guarda datos** —un bucket
S3— y presenta la pieza que evita repetir configuración: **`locals`**.

La idea de la clase: el nombre del bucket se arma con tres variables y sus etiquetas salen de **un
solo** mapa (`local.common_tags`) que cualquier recurso futuro puede reutilizar.

---

## 📖 Tabla de contenidos

- [🎯 Objetivos](#-objetivos)
- [🚩 Punto de partida](#-punto-de-partida)
- [🧭 Arquitectura](#-arquitectura)
- [📁 Estructura de archivos](#-estructura-de-archivos)
- [🧩 `locals` explicado](#-locals-explicado)
- [🧱 El bucket S3](#-el-bucket-s3)
- [🔖 Las etiquetas](#-las-etiquetas)
- [🔬 De tres variables al nombre del bucket](#-de-tres-variables-al-nombre-del-bucket)
- [🚀 Cómo ejecutar la clase](#-cómo-ejecutar-la-clase)
- [📤 Ver el resultado](#-ver-el-resultado)
- [📊 Variables de la clase](#-variables-de-la-clase)
- [💡 Buenas prácticas](#-buenas-prácticas)
- [🚨 Errores comunes](#-errores-comunes)
- [🧹 Limpieza](#-limpieza)
- [✅ Checklist](#-checklist)
- [🔜 Siguiente clase](#-siguiente-clase)

---

## 🎯 Objetivos

| # | Objetivo |
|---|----------|
| 1 | Distinguir una **variable** (entrada) de un **local** (valor calculado). |
| 2 | Crear un bucket S3 con un nombre compuesto y predecible. |
| 3 | Aplicar un mapa de etiquetas compartido con `tags = local.common_tags`. |
| 4 | Entender por qué el nombre de un bucket es único a nivel global. |
| 5 | Usar `force_destroy` sabiendo qué destruye. |

---

## 🚩 Punto de partida

Se asume de las clases anteriores:

- Variables, `terraform.tfvars` y el ciclo `init → plan → apply → destroy` ([01-intro](../01-intro/README.md)).
- `outputs` y `terraform output` ([02-outputs](../02-outputs/README.md)): aquí no se repiten, solo
  cambian los valores que publican (`bucket_name` y `bucket_arn`).
- Las etiquetas escritas directamente en un recurso.

Lo nuevo de esta clase: **`locals`** (valores calculados que se reutilizan) y el primer recurso de
almacenamiento, un **bucket S3**.

> ⚠️ El bloque `terraform` y el `provider` son idénticos a los de 02, pero el estado es
> independiente: este bucket no tiene relación con los recursos de las clases anteriores.

---

## 🧭 Arquitectura

La forma es la misma de las clases anteriores (Terraform + estado local → un recurso en AWS); lo que
cambia es el destino: ahora un bucket S3 en lugar de un usuario IAM.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../diagrams/03-almacenamiento-arquitectura-dark.png">
  <img alt="Terraform CLI y terraform.tfstate en tu máquina, y un bucket Amazon S3 llamado bucket de assets en AWS Cloud" src="../diagrams/03-almacenamiento-arquitectura.png" width="890">
</picture>

<sub>Iconos: Terraform (svgl), AWS Architecture Icons, Lucide. Fuente editable: [`diagrams/03-almacenamiento-arquitectura.html`](../diagrams/03-almacenamiento-arquitectura.html).</sub>

---

## 📁 Estructura de archivos

```
03-almacenamiento/
├── main.tf                   # provider + el recurso aws_s3_bucket
├── local.tf                  # ⬅ nuevo: locals.common_tags
├── output.tf                 # bucket_name y bucket_arn (patrón de 02)
├── variables.tf              # 4 variables, todas con default
├── terraform.tfvars.example  # valores de ejemplo (región us-east-2 y nombres)
├── terraform.tfvars          # valores reales de tu entorno (ignorado por git)
├── .terraform.lock.hcl       # versión y hashes del provider (se versiona)
└── plan.out                  # plan guardado en binario (artefacto local)
```

> 📝 Los archivos se llaman `local.tf` y `output.tf` (en singular). A Terraform le da igual el nombre
> —carga todos los `.tf` del directorio—, pero la convención de HashiCorp es `locals.tf` y
> `outputs.tf`. Si renombras, hazlo en todo el repositorio.

La clase incluye `terraform.tfvars.example` con la región (`us-east-2`) y los nombres del entorno.
El `terraform.tfvars` real está en `.gitignore`, por eso lo que se versiona es el ejemplo.

---

## 🧩 `locals` explicado

```hcl
# Local values (locals) en Terraform
locals {
  common_tags = {
    organization = var.org_name
    project      = var.project_name
    environment  = var.environment
    owner        = "felipe"
    created_by   = "terraform"
  }
}
```

Un `local` es un **valor calculado dentro de la configuración**. No se pasa por `-var` ni por
`.tfvars`, no aparece en `terraform plan -help` y no lo puede cambiar quien ejecuta: es una decisión
de quien escribe el código.

| | Variable (`variable`) | Local (`locals`) |
|---|---|---|
| Origen | Quien ejecuta Terraform | Quien escribe la configuración |
| Se define en | `variables.tf` | `locals` (aquí `local.tf`) |
| Se usa con | `var.<nombre>` | `local.<nombre>` |
| Cambia entre entornos | Sí, es su propósito | Solo si cambia el código |
| Sirve para | Parametrizar | Calcular, componer, evitar repetición |

Detalles que suelen confundir:

- El bloque se llama `locals` (plural) pero se referencia como `local.common_tags` (singular).
- Puede contener cualquier expresión, no solo mapas: `locals { bucket = "${var.a}-${var.b}" }`.
- Si un valor depende de un recurso (por ejemplo su ARN), **no** puede ir en `locals` al nivel raíz:
  eso se resuelve con outputs (clase 02).

---

## 🧱 El bucket S3

```hcl
resource "aws_s3_bucket" "s3-assets" {
  bucket        = "${var.org_name}-${var.project_name}-${var.environment}-assets"
  force_destroy = true # Permite eliminar el bucket aunque tenga objetos dentro
  tags          = local.common_tags
}
```

| Argumento | Qué hace |
|-----------|----------|
| `bucket` | Nombre **global** del bucket. Con los defaults queda `felipecorp-tfcourse-dev-assets`. |
| `force_destroy` | Permite que `terraform destroy` borre el bucket **aunque tenga objetos dentro**. |
| `tags` | Un mapa completo: `local.common_tags` aplica las cinco etiquetas de una vez. |

Reglas del nombre (las impone AWS, no Terraform):

- 3 a 63 caracteres, solo minúsculas, números, guiones y puntos.
- Empieza y termina con letra o número; sin guiones bajos ni mayúsculas.
- **Único en todo el mundo**: dos cuentas no pueden tener el mismo nombre.
- No puede parecer una IP (`192.168.0.1`).

> ⚠️ `force_destroy = true` es cómodo en un laboratorio y peligroso en producción: un `destroy`
> borra el bucket **con todos sus objetos** y no hay confirmación extra por esos datos. En un bucket
> real se usa `false` (o se omite) y se protege con `lifecycle { prevent_destroy = true }`.

---

## 🔖 Las etiquetas

`local.common_tags` define una vez el mapa que todos los recursos comparten:

| Tag | Valor | Origen |
|-----|-------|--------|
| `organization` | `felipecorp` | `var.org_name` |
| `project` | `tfcourse` | `var.project_name` |
| `environment` | `dev` | `var.environment` |
| `owner` | `felipe` | valor fijo en `locals` |
| `created_by` | `terraform` | valor fijo en `locals` |

Sin `locals`, estas cinco etiquetas se repetirían en cada `resource`. Con un mapa se cambian en un
solo lugar y el siguiente recurso (VPC, EC2, S3…) solo necesita `tags = local.common_tags`.

> 💡 `owner` y `created_by` están fijos a propósito para la clase. En un equipo real conviene que
> salgan de una variable o de datos del repositorio, para no depender de editar el código.

Las etiquetas sirven para costos (quién gasta qué), inventario y filtros en la consola de AWS.

---

## 🔬 De tres variables al nombre del bucket

```mermaid
flowchart LR
    org["var.org_name<br/>felipecorp"] --> name["felipecorp-tfcourse-dev-assets"]
    proj["var.project_name<br/>tfcourse"] --> name
    env["var.environment<br/>dev"] --> name
    name --> bucket["aws_s3_bucket.s3-assets"]
```

Consecuencias de que el nombre venga de tres entradas:

1. **No es un dato fijo**: cambiar cualquiera de las tres variables cambia el nombre.
2. Cambiar el nombre de un bucket **no se puede hacer en sitio**: IAM y S3 identifican el recurso por
   su nombre, así que Terraform lo marca como `forces replacement` y crea uno nuevo.
3. Por eso `environment` está en el nombre: `dev`, `staging` y `prod` generan buckets distintos sin
   tocar el código, solo el `.tfvars`.

---

## 🚀 Cómo ejecutar la clase

```sh
cd 03-almacenamiento
cp terraform.tfvars.example terraform.tfvars   # ya trae region = "us-east-2"
terraform init
terraform fmt
terraform validate
terraform plan -out plan.out
terraform apply plan.out

# al terminar la práctica
terraform destroy
```

Salida esperada (resumida):

```
aws_s3_bucket.s3-assets: Creating...
aws_s3_bucket.s3-assets: Creation complete after 2s [id=felipecorp-tfcourse-dev-assets]

Apply complete! Resources: 1 added, 0 changed, 0 destroyed.

Outputs:

bucket_arn  = "arn:aws:s3:::felipecorp-tfcourse-dev-assets"
bucket_name = "felipecorp-tfcourse-dev-assets"
```

> ⚠️ Si el nombre ya existe (es global, y `felipecorp-tfcourse-dev-assets` puede estar tomado),
> cambia `org_name` en tu `terraform.tfvars` por algo tuyo, por ejemplo `org_name = "tu-nombre"`.

---

## 📤 Ver el resultado

El patrón de lectura es el de la clase 02; aquí solo cambian los nombres:

```sh
terraform output                  # bucket_name y bucket_arn
terraform output -raw bucket_name # solo el nombre
aws s3api head-bucket --bucket "$(terraform output -raw bucket_name)" && echo "existe"
aws s3 ls                         # lista tus buckets
```

En la consola: **S3 → Buckets → `felipecorp-tfcourse-dev-assets` → Properties / Tags**.

Para ver qué registró Terraform:

```sh
terraform state show aws_s3_bucket.s3-assets
```

---

## 📊 Variables de la clase

| Variable | Tipo | Default | Para qué |
|----------|------|---------|----------|
| `region` | `string` | `us-east-1` | Región donde se crea el bucket. El `.tfvars` de la clase usa `us-east-2`. |
| `org_name` | `string` | `felipecorp` | Primera parte del nombre y tag `organization`. |
| `project_name` | `string` | `tfcourse` | Segunda parte del nombre y tag `project`. |
| `environment` | `string` | `dev` | Tercera parte del nombre y tag `environment`. |

Todas tienen default, así que la clase funciona sin `.tfvars`; el archivo está para **fijar** la
región y los nombres del entorno sin editar el código.

---

## 💡 Buenas prácticas

- **Un solo mapa de etiquetas** (`local.common_tags`) para todos los recursos; nunca tags sueltos.
- Incluye `environment` en los nombres para que `dev` y `prod` no colisionen.
- Deja `force_destroy` fuera de producción y usa `lifecycle { prevent_destroy = true }` en lo crítico.
- Para un bucket real, agrega los recursos complementarios (desde el provider 4 son bloques aparte):
  `aws_s3_bucket_versioning`, `aws_s3_bucket_server_side_encryption_configuration` y
  `aws_s3_bucket_public_access_block`. AWS ya crea los buckets nuevos con cifrado y bloqueo público
  por defecto, pero declararlo en Terraform deja la garantía en el código.
- **No reutilices este bucket como backend del estado**: el bucket del estado necesita versionado,
  sin `force_destroy` y acceso restringido. Ese es el tema de la clase 04.
- Publica solo los outputs que necesitas (aquí nombre y ARN; el patrón está en la clase 02).

---

## 🚨 Errores comunes

| Síntoma | Causa | Solución |
|---------|-------|----------|
| `BucketAlreadyExists: The requested bucket name is not available` | Otra cuenta (o la tuya) ya tiene ese nombre; el espacio de nombres es global. | Cambiar `org_name` / `project_name` / `environment`. |
| `BucketAlreadyOwnedByYou` | El bucket ya existe **en tu cuenta** pero no está en el estado. | Importarlo (clase [`08-import`](../08-import/)) o borrarlo. |
| `InvalidBucketName: The specified bucket is not valid` | Mayúsculas, `_`, menos de 3 o más de 63 caracteres, guion al final. | Corregir el nombre; usa solo minúsculas y guiones. |
| El plan muestra `# forces replacement` al cambiar `org_name` | El nombre del bucket es la identidad del recurso. | Es esperado: Terraform crea uno nuevo y borra el viejo (con sus objetos, si `force_destroy`). |
| `BucketNotEmpty` al hacer `destroy` | `force_destroy = false` y el bucket tiene objetos o versiones. | Vaciar el bucket o poner `force_destroy = true` solo en el laboratorio. |
| `AccessDenied` | Las credenciales no tienen `s3:CreateBucket` / `s3:PutBucketTagging`. | Revisar permisos del usuario o rol. |

---

## 🧹 Limpieza

```sh
terraform destroy
```

Con `force_destroy = true`, el destroy borra el bucket **y todos los objetos** que tenga dentro:

```
aws_s3_bucket.s3-assets: Destroying... [id=felipecorp-tfcourse-dev-assets]
aws_s3_bucket.s3-assets: Destruction complete after 1s

Destroy complete! Resources: 1 destroyed.
```

Comprobación final: `terraform state list` queda vacío y `aws s3 ls` ya no lista el bucket.

> ⚠️ Sin `force_destroy`, el destroy falla con `BucketNotEmpty` si hay objetos: primero vacía el bucket
> (y sus versiones, si tuviera).

---

## ✅ Checklist

- [ ] `terraform validate` responde `Success!`.
- [ ] Entiendo la diferencia entre `var.` y `local.` y por qué `common_tags` es un `locals`.
- [ ] El bucket existe con el nombre `felipecorp-tfcourse-dev-assets` (o el tuyo).
- [ ] El bucket tiene las cinco etiquetas de `common_tags`.
- [ ] `terraform output -raw bucket_arn` devuelve el ARN.
- [ ] Ejecuté `terraform destroy` y el bucket desapareció.
- [ ] Sé qué habría pasado con los objetos si `force_destroy` fuera `false`.

---

## 🔜 Siguiente clase

En [`04-estado-remoto`](../04-estado-remoto/) el `terraform.tfstate` deja de vivir en tu carpeta y se
mueve a un bucket S3: `backend "s3"`, `-backend-config`, cifrado y bloqueo con `use_lockfile`. El
bucket del estado es **otro** distinto de este, y conviene crearlo a mano (o con una configuración
aparte) antes de migrar.
