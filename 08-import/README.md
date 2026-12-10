# 📥 08-import — Adoptar un bucket y empezar a gestionarlo

> Clase 08 del [Curso Terraform](../README.md). Continúa a [`07-modulos`](../07-modulos/README.md):
> se asume que ya sabes crear recursos, organizarlos en módulos y leer el estado.

Hasta ahora Terraform **creaba** todo desde cero. Esta clase enseña lo contrario: un recurso que ya
existe en AWS (creado por la consola, otro equipo o a mano) entra al estado con un **bloque `import`**,
sin recrearlo.

Y como a partir de ahí pasa a estar gestionado, la clase da el paso siguiente: **habilitarle el
versionado**. Importar es adoptar; el versionado es la primera decisión que tomas sobre lo adoptado.

---

## 📖 Tabla de contenidos

- [🎯 Objetivos](#-objetivos)
- [🚩 Punto de partida](#-punto-de-partida)
- [🧭 Arquitectura](#-arquitectura)
- [📁 Estructura de archivos](#-estructura-de-archivos)
- [🧩 El bloque `import`](#-el-bloque-import)
- [📚 El versionado de S3](#-el-versionado-de-s3)
- [🔒 `prevent_destroy`](#-prevent_destroy)
- [🔀 Bloque `import` vs. comando `terraform import`](#-bloque-import-vs-comando-terraform-import)
- [🔬 Qué hace Terraform](#-qué-hace-terraform)
- [🚀 Cómo ejecutar la clase](#-cómo-ejecutar-la-clase)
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
| 1 | Entender qué hace `import` y qué **no** hace. |
| 2 | Escribir un bloque `import` con `to` e `id`. |
| 3 | Saber que el `id` de un bucket es su **nombre**, no su ARN. |
| 4 | Habilitar el versionado de un bucket ya existente con un recurso aparte. |
| 5 | Proteger el recurso importado con `lifecycle.prevent_destroy`. |

---

## 🚩 Punto de partida

Se asume de las clases anteriores:

- Recursos, variables y `outputs` ([01-intro](../01-intro/README.md), [02-outputs](../02-outputs/README.md)).
- El estado y por qué es la memoria de Terraform ([04-estado-remoto](../04-estado-remoto/README.md)).
- Módulos y orquestación ([07-modulos](../07-modulos/README.md)); aquí no se usan módulos.

Lo nuevo de esta clase: **adoptar infraestructura existente** (`import`) y **gestionarla** con
`lifecycle` y un recurso complementario (versionado).

> ⚠️ El bucket `afperdomocorp-curso-terraform-import` debe existir **antes** del `plan`. Si no existe,
> el `plan` falla (no puede importar algo que no está). El nombre es global en S3: usa uno tuyo y
> cámbialo en `main.tf`.

---

## 🧭 Arquitectura

El bucket se importa (no se crea) y, ya gestionado, se le habilita el versionado:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../diagrams/08-import-arquitectura-dark.png">
  <img alt="Terraform importa el bucket Amazon S3 que ya existía y le habilita el versionado" src="../diagrams/08-import-arquitectura.png" width="800">
</picture>

<sub>Iconos: Terraform (svgl), AWS Architecture Icons, Lucide. Fuente editable: [`diagrams/08-import-arquitectura.html`](../diagrams/08-import-arquitectura.html).</sub>

- **Línea punteada (`importa`)**: el bucket ya existía; Terraform solo lo adopta.
- **Flecha sólida (`activa`)**: Terraform habilita el versionado (un recurso nuevo).
- **Línea interna (`aplica`)**: el versionado es una configuración **del bucket**.

---

## 📁 Estructura de archivos

```
08-import/
├── main.tf                  # import + bucket + versionado + outputs
├── provider.tf              # terraform + provider
├── variable.tf              # region
├── terraform.tfvars.example # región us-east-2
├── terraform.tfvars         # valores reales (ignorado por git)
├── .terraform.lock.hcl
└── plan.out
```

---

## 🧩 El bloque `import`

```hcl
import {
  to = aws_s3_bucket.my_remote_bucket
  id = "afperdomocorp-curso-terraform-import" # Nombre del bucket, no el ARN
}

resource "aws_s3_bucket" "my_remote_bucket" {
  # Sin argumentos: Terraform completa el estado con lo que lee del bucket.

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_versioning" "versioning" {
  bucket = aws_s3_bucket.my_remote_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}
```

| Argumento / recurso | Qué hace |
|---------------------|----------|
| `import.to` | Dirección del recurso en tu configuración. |
| `import.id` | Identificador **en AWS**. Bucket S3 = nombre; EC2 = `i-...`; IAM user = nombre. |
| `aws_s3_bucket` | Representa el bucket existente; puede empezar vacío y completarse después. |
| `aws_s3_bucket_versioning` | Recurso aparte que **configura el bucket**. En el provider 4+ ya no es un argumento del bucket. |

> 💡 La configuración del recurso puede empezar **vacía**. Terraform lee el bucket y guarda sus
> atributos; puedes completar el bloque (tags, versioning…) hasta que el `plan` diga `No changes`.
> `terraform plan -generate-config-out=generated.tf` escribe la configuración inicial por ti.

---

## 📚 El versionado de S3

Sin versionado, un objeto es "el último que subiste": sobrescribir o borrar es definitivo.

```
SIN versionado                    CON versionado
─────────────────────             ─────────────────────
informe.pdf  (enero)              informe.pdf
   ↓ sobrescribes                   ├─ v1  enero
informe.pdf  (febrero)              ├─ v2  febrero
   ✗ enero se perdió                └─ v3  marzo   ← actual

   borras                           borras
informe.pdf  ✗ no existe           └─ delete marker
                                      (las versiones siguen ahí)
```

Para qué sirve:

- **Recuperar** archivos sobrescritos o borrados por error.
- **Historial y auditoría**: qué había en cada momento.
- **Ransomware o borrados masivos**: las versiones anteriores sobreviven.
- Es requisito de replicación, Object Lock y MFA delete.

Qué implica:

| Aspecto | Detalle |
|---------|---------|
| Activar | `status = "Enabled"` (o `"Suspended"`). |
| Desactivar | **No se puede** volver a "sin versionado": solo **suspender**. |
| Costo | Pagas por **todas** las versiones; se controla con reglas de ciclo de vida. |
| Borrar el recurso | `terraform destroy` del versionado lo **suspende**; no borra versiones. |
| Estado del bucket | El bucket sigue existiendo; las versiones también. |

> 🔗 En el curso, el bucket del **estado** (clases 04 y 09) también debería tener versionado: es la
> misma razón (recuperar un `tfstate` roto).

---

## 🔒 `prevent_destroy`

```hcl
lifecycle {
  prevent_destroy = true
}
```

Es un seguro: si un `plan` (o un `destroy`) intenta borrar el bucket, Terraform se detiene con:

```
Error: Instance cannot be destroyed

Resource aws_s3_bucket.my_remote_bucket has lifecycle.prevent_destroy set, but
the plan calls for this resource to be destroyed.
```

Tiene sentido aquí: el bucket es preexistente y puede tener datos. No protege de cambios, solo del
borrado. Para limpiar el resto de la clase hay que quitarlo o sacar el bucket del estado (ver
[🧹 Limpieza](#-limpieza)).

---

## 🔀 Bloque `import` vs. comando `terraform import`

| | Bloque `import` (esta clase) | Comando `terraform import` |
|---|---|---|
| Dónde vive | En el código, versionado | En tu terminal, no queda registro |
| Cuándo se ejecuta | En el `apply` | Al ejecutar el comando |
| Revisable | Sí: el plan muestra `1 to import` | No: importa directamente |
| Configuración | Puede ser vacía y completarse después | La escribes tú antes o después |
| Recomendado | **Sí** (Terraform ≥ 1.5) | Útil para scripts puntuales |

El comando equivalente:

```sh
terraform import aws_s3_bucket.my_remote_bucket afperdomocorp-curso-terraform-import
```

---

## 🔬 Qué hace Terraform

```mermaid
sequenceDiagram
    autonumber
    participant Dev as 👩‍💻 Dev
    participant TF as ⚙️ Terraform
    participant S3 as 🪣 S3

    Dev->>TF: terraform plan -out plan.out
    TF->>S3: lee el bucket del id indicado
    S3-->>TF: atributos reales
    TF-->>Dev: Plan: 1 to import, 1 to add

    Dev->>TF: terraform apply plan.out
    TF->>S3: importa el bucket (lo registra en el estado)
    TF->>S3: PutBucketVersioning(Enabled)
    TF-->>Dev: Apply complete! 1 imported, 1 added
```

Puntos clave:

1. El `plan` **lee** el bucket: si el `id` no existe, el plan falla.
2. El `apply` importa el bucket y **habilita** el versionado.
3. Después, `terraform state list` muestra el bucket y el versionado.
4. Si alguien cambia el versionado en la consola, el próximo plan lo revierte (*drift*).

---

## 🚀 Cómo ejecutar la clase

Prerrequisito: el bucket debe existir. Si no lo tienes, créalo una vez:

```sh
aws s3api create-bucket \
  --bucket afperdomocorp-curso-terraform-import \
  --region us-east-2 \
  --create-bucket-configuration LocationConstraint=us-east-2
```

Después:

```sh
cd 08-import
cp terraform.tfvars.example terraform.tfvars   # ya trae region = "us-east-2"
terraform init
terraform fmt
terraform validate
terraform plan -out plan.out
terraform apply plan.out
```

> 🧹 Aquí `terraform destroy` **no** sirve para limpiar: el bucket está protegido con
> `prevent_destroy`. La limpieza tiene su propio procedimiento en [🧹 Limpieza](#-limpieza).

Salida esperada del plan:

```
Plan: 1 to import, 1 to add, 0 to change, 0 to destroy.
```

Y del apply:

```
aws_s3_bucket.my_remote_bucket: Importing... [id=afperdomocorp-curso-terraform-import]
aws_s3_bucket.my_remote_bucket: Import complete [id=afperdomocorp-curso-terraform-import]
aws_s3_bucket_versioning.versioning: Creating...
Apply complete! Resources: 1 imported, 1 added, 0 changed, 0 destroyed.

Outputs:

bucket_arn        = "arn:aws:s3:::afperdomocorp-curso-terraform-import"
bucket_name       = "afperdomocorp-curso-terraform-import"
versioning_status = "Enabled"
```

Comprueba el versionado:

```sh
aws s3api get-bucket-versioning --bucket afperdomocorp-curso-terraform-import
```

```json
{ "Status": "Enabled" }
```

---

## 📊 Variables de la clase

| Variable | Tipo | Default | Para qué |
|----------|------|---------|----------|
| `region` | `string` | `us-east-1` | Región del provider. El `.tfvars` usa `us-east-2`, la del bucket. |

> 🔎 La región debe ser **la del bucket**: importar un bucket de otra región falla.

---

## 💡 Buenas prácticas

- Usa el **bloque `import`** y revisa el plan antes de aplicar: deja rastro en el código.
- Importa un recurso a la vez y confirma que el `plan` queda limpio antes del siguiente.
- **Un recurso, un dueño**: tras importar, este estado es el que manda en la configuración del bucket.
  Si otro equipo lo administra, no lo importes: léelo con `data`.
- Activa **versionado** y añade reglas de ciclo de vida para no pagar versiones eternas.
- Protege lo que ya existía con `prevent_destroy` si no debe borrarse nunca.
- El `id` correcto depende del recurso: bucket = nombre; EC2 = `i-...`; IAM user = nombre.
- Si el recurso ya está en el estado, no lo importes otra vez (`Resource already managed by Terraform`).

---

## 🚨 Errores comunes

| Síntoma | Causa | Solución |
|---------|-------|----------|
| `the provider detected that no object exists with the given id` | El bucket del `id` no existe (o está en otra región/cuenta). | Crearlo o corregir el `id`/`region`. |
| `Resource already managed by Terraform` | El recurso ya está en el estado. | No importarlo de nuevo; revisa `terraform state list`. |
| `Cannot import non-existent remote object` | El `id` está vacío o mal escrito. | Usar el nombre exacto del bucket. |
| `Error: Instance cannot be destroyed` | `prevent_destroy` activo y el plan intenta borrar el bucket. | Quitar el `lifecycle` o sacar el bucket del estado (ver Limpieza). |
| `AccessDenied` al crear el versionado | Faltan permisos (`s3:PutBucketVersioning`). | Ajustar la política del usuario/rol. |
| El plan muestra cambios después del import | La configuración no coincide con los atributos reales. | Completar el bloque (`-generate-config-out` ayuda). |
| `NoSuchBucket` / nombre tomado | El nombre pertenece a otra cuenta (S3 es global). | Usar un nombre único y propio. |

---

## 🧹 Limpieza

`terraform destroy` **falla** a propósito: el bucket tiene `prevent_destroy`.

```
Error: Instance cannot be destroyed
Resource aws_s3_bucket.my_remote_bucket has lifecycle.prevent_destroy set...
```

Tienes dos caminos para limpiar el ejercicio **sin borrar el bucket**:

### Opción A — destruir solo el versionado

```sh
terraform destroy -target=aws_s3_bucket_versioning.versioning
```

```
aws_s3_bucket_versioning.versioning: Destroying...
Destroy complete! Resources: 1 destroyed.
```

El versionado queda **suspendido**; el bucket y sus versiones siguen existiendo.

### Opción B — dejar de gestionar el bucket y destruir el resto

```sh
terraform state rm aws_s3_bucket.my_remote_bucket
terraform destroy
```

```
Removed aws_s3_bucket.my_remote_bucket
Destroy complete! Resources: 1 destroyed.
```

En ambos casos, comprueba:

```sh
terraform state list   # vacío
aws s3api get-bucket-versioning --bucket afperdomocorp-curso-terraform-import
# {"Status": "Suspended"}
```

### Si quieres borrar el bucket de verdad

1. Quita el bloque `lifecycle { prevent_destroy = true }`.
2. Vacía el bucket **incluidas las versiones** (con versionado, `aws s3 rm --recursive` no basta).
3. `terraform destroy` (el bucket importado no tiene `force_destroy`, así que debe estar vacío).

> ⚠️ Suspender el versionado **no** borra las versiones anteriores: siguen ocupando espacio y costo.

---

## ✅ Checklist

- [ ] Entiendo que `import` adopta, no crea.
- [ ] El plan muestra `1 to import, 1 to add`.
- [ ] `terraform state list` muestra el bucket y el versionado.
- [ ] `get-bucket-versioning` devuelve `Enabled`.
- [ ] Sé qué diferencia hay entre el bloque y `terraform import`.
- [ ] `terraform destroy` falla por `prevent_destroy` (y sé cómo limpiarlo).
- [ ] Entiendo que suspender el versionado no borra las versiones.

---

## 🔜 Siguiente clase

En [`09-ci-cd`](../09-ci-cd/) Terraform deja de correr en tu máquina: un workflow de GitHub Actions
hace `init`, `plan` y `apply` contra AWS, con el estado en S3 y las credenciales en secrets.
