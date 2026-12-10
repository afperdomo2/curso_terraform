# 🧪 01-intro — Introducción a Terraform: tu primer recurso en AWS

> Clase 01 del [Curso Terraform](../README.md). Aquí pasamos de "instalar Terraform" a
> **crear infraestructura real en AWS con código**: un usuario IAM con nombre y etiquetas
> definidos por variables.

Esta clase responde tres preguntas:

1. **¿Qué es Terraform?** Una herramienta que crea y administra infraestructura a partir de archivos de texto.
2. **¿Cómo se organiza una configuración?** `main.tf` (recursos), `variables.tf` (entradas) y `terraform.tfvars` (valores).
3. **¿Cuál es el ciclo de trabajo?** `init → validate → plan → apply → destroy`.

---

## 📖 Tabla de contenidos

- [🎯 Objetivos de aprendizaje](#-objetivos-de-aprendizaje)
- [🧠 Idea central: declarativo, no imperativo](#-idea-central-declarativo-no-imperativo)
- [🧭 Arquitectura de la clase](#-arquitectura-de-la-clase)
- [📁 Estructura de archivos](#-estructura-de-archivos)
- [🧩 Qué hace cada archivo](#-qué-hace-cada-archivo)
- [🔄 El ciclo de trabajo de Terraform](#-el-ciclo-de-trabajo-de-terraform)
- [🔬 ¿Qué pasa por dentro?](#-qué-pasa-por-dentro)
- [🧬 Grafo de dependencias](#-grafo-de-dependencias)
- [🚀 Paso a paso para reproducir la clase](#-paso-a-paso-para-reproducir-la-clase)
- [📊 Variables de la clase](#-variables-de-la-clase)
- [🔖 Etiquetas del recurso](#-etiquetas-del-recurso)
- [🔍 Inspeccionar lo que Terraform creó](#-inspeccionar-lo-que-terraform-creó)
- [🚨 Errores comunes](#-errores-comunes)
- [🧹 Limpieza](#-limpieza)
- [✅ Checklist de la clase](#-checklist-de-la-clase)
- [🔜 Siguiente clase](#-siguiente-clase)

---

## 🎯 Objetivos de aprendizaje

Al terminar esta clase deberías poder:

| # | Objetivo |
|---|----------|
| 1 | Explicar la diferencia entre infraestructura **declarativa** e **imperativa**. |
| 2 | Entender para qué sirven los bloques `terraform`, `provider` y `resource`. |
| 3 | Separar **definición** de variables (`variables.tf`) de **valores** (`terraform.tfvars`). |
| 4 | Ejecutar el ciclo completo `init → validate → plan → apply`. |
| 5 | Leer un plan y saber qué se va a crear **antes** de tocar AWS. |
| 6 | Destruir la infraestructura para no generar costos ni dejar basura. |

---

## 🧠 Idea central: declarativo, no imperativo

Terraform no ejecuta pasos ("crea el usuario, luego ponle tags"). Tú declaras el **estado final
deseado** y Terraform calcula cómo llegar ahí.

| Enfoque | Cómo se trabaja | Ejemplo |
|---------|-----------------|---------|
| **Imperativo** (CLI, scripts) | Ordenas cada paso y controlas el "cómo". | `aws iam create-user --user-name clase_01_intro-test-user` |
| **Declarativo** (Terraform) | Describes el resultado; Terraform decide el "cómo". | `resource "aws_iam_user" "app_server" { name = "..." }` |

La consecuencia más importante: Terraform **compara** lo que declaras con lo que ya existe
(su *estado*) y solo aplica la diferencia. Por eso puede crear, actualizar o no hacer nada
según corresponda, y por eso el archivo `terraform.tfstate` es tan crítico.

---

## 🧭 Arquitectura de la clase

Solo hay tres piezas en juego: tus archivos, el binario de Terraform (con el provider de AWS)
y la API de AWS.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../diagrams/01-intro-arquitectura-dark.png">
  <img alt="Terraform CLI y terraform.tfstate en tu máquina; el provider de AWS crea el usuario AWS IAM app_server en AWS Cloud" src="../diagrams/01-intro-arquitectura.png" width="890">
</picture>

<sub>Iconos: Terraform (svgl), AWS Architecture Icons, Lucide. Fuente editable: [`diagrams/01-intro-arquitectura.html`](../diagrams/01-intro-arquitectura.html).</sub>

- **Terraform CLI** no habla con AWS directamente: usa el **provider** `hashicorp/aws` (versión `6.41.0`), que se descarga en `.terraform/` durante `init`.
- El **estado** (`terraform.tfstate`) es el mapa entre tu código y los IDs reales en AWS. En esta clase es local; en [`04-estado-remoto`](../04-estado-remoto/) se mueve a S3.
- El único recurso creado es un **usuario IAM**, sin claves de acceso: es un ejemplo seguro y barato para la primera práctica.
- El nombre real del recurso es `aws_iam_user.app_server` y en AWS queda como `clase_01_intro-test-user`, dentro de la región `us-east-2`.

> El resto de diagramas de esta clase (ciclo de trabajo, secuencia y grafo de dependencias) son
> **Mermaid en línea**: se pueden revisar en el diff y GitHub los renderiza sin archivos extra.
> El diagrama de arquitectura sí es una imagen porque necesita los logos oficiales.

---

## 📁 Estructura de archivos

```
01-intro/
├── main.tf                   # Bloque terraform + provider + el recurso aws_iam_user
├── variables.tf              # Definición de las variables de entrada
├── terraform.tfvars.example  # Plantilla versionada con valores de ejemplo
├── terraform.tfvars          # Valores reales del entorno (ignorado por git)
├── .terraform.lock.hcl       # Versión y hashes exactos del provider (se versiona)
├── .terraform/               # Binarios del provider descargados por init (ignorado)
└── plan.out                  # Plan guardado en formato binario (artefacto local)
```

| Archivo | ¿Se versiona? | Por qué |
|---------|---------------|---------|
| `*.tf` | ✅ Sí | Es el código: debe estar en el repositorio. |
| `.terraform.lock.hcl` | ✅ Sí | Garantiza que todo el equipo use el **mismo** provider y hashes. |
| `terraform.tfvars` | ❌ No | Puede contener datos sensibles; `.gitignore` ya excluye `*.tfvars`. |
| `terraform.tfvars.example` | ✅ Sí | Documenta qué valores se necesitan, sin exponer los reales. |
| `.terraform/` | ❌ No | Son binarios que se regeneran con `terraform init`. |
| `plan.out` | ❌ No | Es binario, pesado y **no portable entre versiones de Terraform**. |

---

## 🧩 Qué hace cada archivo

### `main.tf` — el corazón de la configuración

```hcl
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.41.0"
    }
  }
}

provider "aws" {
  region = var.region
}

resource "aws_iam_user" "app_server" {
  name = "${var.app_name}-test-user"
  tags = {
    "proyecto"   = var.project_name
    "creado_por" = var.created_by
  }
}
```

| Bloque | Rol |
|--------|-----|
| `terraform { required_providers }` | Declara **qué provider** necesitamos y con qué versión exacta (`6.41.0`). |
| `provider "aws"` | Configura el provider: región, credenciales (tomadas del entorno/AWS CLI) y otras opciones. |
| `resource "aws_iam_user" "app_server"` | El recurso real. `aws_iam_user` es el tipo, `app_server` es el **nombre lógico** interno, `name` es el nombre en AWS. |

> 💡 El nombre lógico (`app_server`) y el nombre en AWS (`${var.app_name}-test-user`) son cosas
> distintas. El primero sirve para referenciar el recurso dentro del código; el segundo existe en AWS.

### `variables.tf` — las entradas de la configuración

```hcl
variable "region" {
  type        = string
  description = "Región de AWS donde se crearán los recursos"
}

variable "app_name" {
  type        = string
  description = "Nombre de la aplicación Terraform"
}
```

`region` y `app_name` **no tienen** `default`: son obligatorias. `project_name` y `created_by`
tienen valores por defecto y por eso pueden omitirse.

### `terraform.tfvars` — los valores

```hcl
app_name = "clase_01_intro"
region   = "us-east-2"
```

Terraform carga este archivo automáticamente si está en el directorio de trabajo, así que
`terraform plan` funciona sin pasar `-var`. El nombre final del usuario será
**`clase_01_intro-test-user`**.

> El `.example` ya trae `app_name` y `region`. Como `region` no tiene `default` en
> `variables.tf`, si olvidas copiar el archivo Terraform te pedirá el valor de forma interactiva.

### `.terraform.lock.hcl` — reproducibilidad

Lo genera `terraform init` y fija la versión del provider más sus hashes. **Sí se versiona**:
así otra persona (o un runner de CI) instala exactamente el mismo provider y no aparece un
cambio inesperado en el plan.

---

## 🔄 El ciclo de trabajo de Terraform

```mermaid
flowchart TD
    A["✍️ Escribir configuración"] --> B["init<br/>descarga provider"]
    B --> C["fmt + validate"]
    C --> D["plan -out plan.out"]
    D --> E{"¿Plan esperado?"}
    E -- "No" --> A
    E -- "Sí" --> F["apply plan.out"]
    F --> G["Recurso en AWS<br/>+ state actualizado"]
    G --> H["destroy<br/>limpieza"]
```

Detalle de cada etapa:

| Comando | Qué hace | ¿Llama a AWS? |
|---------|----------|---------------|
| `terraform init` | Descarga el provider y crea `.terraform/` + el lock file. | Solo para el backend, no para tus recursos. |
| `terraform validate` | Valida sintaxis y coherencia interna de la configuración. | No (offline). |
| `terraform plan` | Compara lo declarado con el estado real y muestra el diff. | Sí: necesita credenciales válidas. |
| `terraform apply` | Ejecuta el plan y actualiza el estado. | Sí. |
| `terraform destroy` | Elimina los recursos declarados. | Sí. |

---

## 🔬 ¿Qué pasa por dentro?

Secuencia real de la clase, de la terminal a la API de AWS:

```mermaid
sequenceDiagram
    autonumber
    participant Dev as 👩‍💻 Dev
    participant TF as ⚙️ Terraform
    participant AWS as ☁️ AWS IAM

    Dev->>TF: terraform init
    TF->>TF: descarga provider aws 6.41.0 en .terraform/
    TF-->>Dev: Terraform has been successfully initialized!

    Dev->>TF: terraform plan -out plan.out
    TF->>AWS: valida credenciales y región
    TF-->>Dev: Plan: 1 to add, 0 to change, 0 to destroy

    Dev->>TF: terraform apply plan.out
    TF->>AWS: CreateUser(clase_01_intro-test-user)
    AWS-->>TF: usuario creado + ARN
    TF->>TF: guarda el ID del usuario en terraform.tfstate
    TF-->>Dev: Apply complete! Resources: 1 added
```

Puntos clave:

1. `plan` **no crea nada**: es una simulación que además queda guardada en `plan.out`.
2. `apply plan.out` ejecuta **exactamente** lo revisado; no vuelve a calcular el diff.
3. El ARN y el ID del usuario quedan en `terraform.tfstate`. Si borras ese archivo, Terraform
   "olvida" el usuario y en el próximo plan intentará crearlo otra vez (y fallará con
   `EntityAlreadyExists`).

---

## 🧬 Grafo de dependencias

Terraform construye un grafo interno: las variables alimentan al provider y al recurso, y el
provider es requisito para cualquier operación sobre AWS. Puedes verlo con `terraform graph`.

```mermaid
flowchart LR
    subgraph vars["variables.tf"]
        v_region["var.region"]
        v_app["var.app_name"]
        v_project["var.project_name"]
        v_created["var.created_by"]
    end

    subgraph cfg["main.tf"]
        provider["provider aws"]
        user["aws_iam_user.app_server"]
    end

    v_region --> provider --> user
    v_app --> user
    v_project --> user
    v_created --> user
```

Esta es la razón por la que cambiar `app_name` **reemplaza** el usuario (el nombre es
`ForceNew` en IAM), mientras que cambiar solo los `tags` es una actualización *in-place*.

---

## 🚀 Paso a paso para reproducir la clase

### 0. Prerrequisitos

```sh
terraform version   # en la clase se usó v1.17.3
aws sts get-caller-identity   # confirma que tus credenciales de AWS funcionan
```

Necesitas credenciales con permiso para crear usuarios IAM (`iam:CreateUser`, `iam:TagUser`,
`iam:DeleteUser`, `iam:GetUser`).

### 1. Configurar los valores

```sh
cp terraform.tfvars.example terraform.tfvars
# ajústalo a tu cuenta/región si hace falta
```

Contenido esperado de `terraform.tfvars`:

```hcl
app_name = "clase_01_intro"
region   = "us-east-2"
```

### 2. Inicializar el directorio

```sh
terraform init
```

Salida relevante:

```
Initializing provider plugins...
- Installing hashicorp/aws v6.41.0...
- Installed hashicorp/aws v6.41.0 (signed by HashiCorp)

Terraform has been successfully initialized!
```

### 3. Formatear y validar

```sh
terraform fmt            # aplica el estilo oficial de HashiCorp
terraform validate       # debe responder: Success! The configuration is valid.
```

### 4. Generar y revisar el plan

```sh
terraform plan -out plan.out
terraform show plan.out  # lee el plan guardado sin volver a calcularlo
```

Debe mostrar un solo recurso:

```
Plan: 1 to add, 0 to change, 0 to destroy.
```

### 5. Aplicar

```sh
terraform apply plan.out
```

```
aws_iam_user.app_server: Creating...
aws_iam_user.app_server: Creation complete after 1s [id=clase_01_intro-test-user]

Apply complete! Resources: 1 added, 0 changed, 0 destroyed.
```

> Con `apply plan.out` no hay confirmación interactiva: ya la diste al revisar el plan.
> Si ejecutas `terraform apply` a secas, Terraform te pedirá escribir `yes`.

### 6. Alternativas para pasar variables

```sh
terraform plan -var="app_name=clase_01_intro" -var="region=us-east-2"
terraform plan -var-file="otro-entorno.tfvars"
export TF_VAR_region=us-east-2
```

Orden de precedencia (de menor a mayor): `default` → variables de entorno `TF_VAR_*` →
`terraform.tfvars` → `*.auto.tfvars` → `-var-file` / `-var` (si se repiten, gana el último).

### 7. Destruir al terminar

```sh
terraform destroy
```

> ⚠️ Borra el usuario de verdad. Salida esperada y comprobación final: [🧹 Limpieza](#-limpieza).

---

## 📊 Variables de la clase

| Variable | Tipo | Default | ¿Obligatoria? | Uso |
|----------|------|---------|---------------|-----|
| `region` | `string` | — | **Sí** | Región del provider de AWS. |
| `app_name` | `string` | — | **Sí** | Prefijo del nombre del usuario IAM. |
| `project_name` | `string` | `curso_terraform` | No | Etiqueta `proyecto`. |
| `created_by` | `string` | `terraform` | No | Etiqueta `creado_por`. |

---

## 🔖 Etiquetas del recurso

El usuario IAM se crea con dos tags, útiles para saber después quién creó qué y a qué proyecto
pertenece:

| Tag | Valor en esta clase | Origen |
|-----|---------------------|--------|
| `proyecto` | `curso_terraform` | `var.project_name` |
| `creado_por` | `terraform` | `var.created_by` |

A partir de la clase [`03-almacenamiento`](../03-almacenamiento/) este patrón se mejora
centralizando las etiquetas en `locals.common_tags` para no repetirlas en cada recurso.

---

## 🔍 Inspeccionar lo que Terraform creó

```sh
terraform state list                 # aws_iam_user.app_server
terraform state show aws_iam_user.app_server   # atributos: id, arn, tags, path...
terraform show                       # estado completo en formato legible
terraform graph                      # grafo en formato DOT (pipe a Graphviz)
terraform providers                  # providers en uso y sus versiones
```

Desde la consola de AWS: **IAM → Users → `clase_01_intro-test-user` → Tags**, donde deberían
aparecer `proyecto` y `creado_por`.

También puedes comprobar que Terraform es idempotente: ejecutar `terraform plan` dos veces
seguidas debe terminar en **`No changes. Your infrastructure matches the configuration.`**

---

## 🚨 Errores comunes

| Síntoma | Causa | Solución |
|---------|-------|----------|
| `No value for required variable "region"` | Se eliminó el `default` y el `.tfvars` no la define. | Agregar `region = "us-east-2"` en `terraform.tfvars`. |
| `No valid credential sources found` | Sin credenciales de AWS en el entorno. | Configurar `aws configure` o variables de entorno. |
| `EntityAlreadyExists: User ... already exists` | El usuario existe en AWS pero no en el estado. | `terraform import aws_iam_user.app_server clase_01_intro-test-user` o borrar el usuario. |
| `Error: Invalid region` | Región inexistente o mal escrita. | Revisar el valor de `region`. El error aparece en `plan`, no en `init`. |
| `plan file was created by Terraform 1.14.8, but this is 1.17.3` | El `plan.out` versionado se generó con otra versión de Terraform; los planes **no son portables**. | Regenerar el plan con tu versión: `terraform plan -out plan.out`. |
| `terraform fmt -check` marca `terraform.tfvars` | El archivo de valores no está formateado. | `terraform fmt terraform.tfvars`. |

> 💡 Nota de higiene del repositorio: `plan.out` está actualmente **versionado** en este
> proyecto. Se recomienda sacarlo del índice (`git rm --cached 01-intro/plan.out`) y agregar
> `*.out`/`plan.out` al `.gitignore`: es un artefacto binario que cambia en cada ejecución y
> provoca justamente el error de versión de arriba.

---

## 🧹 Limpieza

Al terminar la práctica, destruye el usuario para no dejar recursos huérfanos:

```sh
terraform destroy
```

```
aws_iam_user.app_server: Destroying... [id=clase_01_intro-test-user]
aws_iam_user.app_server: Destruction complete after 1s

Destroy complete! Resources: 1 destroyed.
```

Comprobación final: `terraform state list` no devuelve nada y el usuario desapareció de IAM.

---

## ✅ Checklist de la clase

- [ ] `terraform init` descargó el provider `aws` 6.41.0 y generó `.terraform.lock.hcl`.
- [ ] `terraform validate` responde `Success!`.
- [ ] Entiendo qué diferencia hay entre `main.tf`, `variables.tf` y `terraform.tfvars`.
- [ ] Sé leer el diff de `terraform plan` antes de aplicar.
- [ ] El usuario `clase_01_intro-test-user` existe en IAM con sus dos tags.
- [ ] Un segundo `terraform plan` dice `No changes`.
- [ ] Ejecuté `terraform destroy` y el estado quedó vacío.

---

## 🔜 Siguiente clase

En [`02-outputs`](../02-outputs/README.md) se repite la configuración del usuario IAM (en su propio
estado, así que el usuario es otro) y se agregan **outputs** para exponer `user_name` y `user_arn`
desde la terminal, de modo que otros módulos o scripts puedan consumir esos datos sin consultarlos a
mano en la consola de AWS.
