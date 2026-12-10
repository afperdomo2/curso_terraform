# 💾 04-estado-remoto — El estado sale de tu máquina

> Clase 04 del [Curso Terraform](../README.md). Continúa a [`03-almacenamiento`](../03-almacenamiento/README.md):
> se asume que ya sabes crear recursos con variables, `locals` y `outputs`.

Hasta ahora `terraform.tfstate` vivía en tu carpeta, al lado del código. Eso funciona mientras seas
una persona con un portátil, pero no cuando hay un equipo, un CI o dos entornos: cada copia del
archivo es una versión distinta de la verdad.

Esta clase mueve el estado a **S3**: `terraform init` deja de guardarlo en `./terraform.tfstate` y lo
lee y escribe en un bucket. Terraform sigue igual; lo que cambia es **dónde vive su memoria**.

---

## 📖 Tabla de contenidos

- [🎯 Objetivos](#-objetivos)
- [🚩 Punto de partida](#-punto-de-partida)
- [🧭 Arquitectura](#-arquitectura)
- [📁 Estructura de archivos](#-estructura-de-archivos)
- [🧩 `backend "s3"` explicado](#-backend-s3-explicado)
- [🚀 Cómo ejecutar la clase](#-cómo-ejecutar-la-clase)
- [🚚 Migrar un estado local existente](#-migrar-un-estado-local-existente)
- [🔍 Verificar dónde quedó el estado](#-verificar-dónde-quedó-el-estado)
- [📊 Variables de la clase](#-variables-de-la-clase)
- [🧾 Argumentos del backend](#-argumentos-del-backend)
- [💡 Buenas prácticas](#-buenas-prácticas)
- [🚨 Errores comunes](#-errores-comunes)
- [🧹 Limpieza](#-limpieza)
- [✅ Checklist](#-checklist)
- [🔜 Siguiente clase](#-siguiente-clase)

---

## 🎯 Objetivos

| # | Objetivo |
|---|----------|
| 1 | Entender qué es un **backend** y qué cambia al usar uno remoto. |
| 2 | Configurar el backend `s3` con `bucket`, `key`, `region`, `encrypt` y `use_lockfile`. |
| 3 | Inicializar sin dejar valores fijos en el código: `-backend-config` y `backend.config`. |
| 4 | Migrar un estado local existente sin perder recursos. |
| 5 | Saber qué pasa con el bloqueo (lock) y con el estado cuando falla un `apply`. |

---

## 🚩 Punto de partida

Se asume de las clases anteriores:

- Qué es el `terraform.tfstate` y por qué es la pieza clave ([01-intro](../01-intro/README.md)).
- Un bucket S3: nombres globales, cifrado y etiquetas ([03-almacenamiento](../03-almacenamiento/README.md)).
- Variables, `locals`, `outputs` y el ciclo `init → plan → apply → destroy`.

Lo nuevo de esta clase: **backend remoto**, `-backend-config` y bloqueo del estado.

> ⚠️ Esta clase **no crea ningún recurso de AWS**: solo configura dónde vive el estado. El bucket del
> backend lo creas tú (o con otra configuración) antes de ejecutar `init`.

---

## 🧭 Arquitectura

La arquitectura no cambia: Terraform sigue siendo el que habla con AWS. Lo que cambia es la ubicación
del estado, y eso es exactamente lo que muestra el diagrama.

```mermaid
flowchart LR
    subgraph antes["Antes · clases 01 a 03"]
        tf1["Terraform"] --> local["terraform.tfstate<br/>en tu carpeta"]
    end
    subgraph ahora["Ahora · clase 04"]
        tf2["Terraform"] --> s3["bucket S3<br/>terraform.tfstate"]
    end
```

Consecuencias directas:

1. El estado deja de viajar en el repositorio o por chat: vive en un servicio con permisos.
2. Varias personas (y el CI) leen y escriben el **mismo** estado.
3. `use_lockfile = true` evita que dos `apply` se pisen.

---

## 📁 Estructura de archivos

```
04-estado-remoto/
├── main.tf                # required_providers + provider
├── variables.tf           # variable region (la del provider)
├── backend.tf             # ⬅ el bloque backend "s3" (bucket y region vacíos)
├── terraform.tfvars.example # región del provider (se versiona)
├── terraform.tfvars       # valores reales (ignorado por git)
├── backend.config.example # valores del backend: bucket, key y región (se versiona)
├── backend.config         # valores reales de tu entorno (ignorado por git)
├── .terraform.lock.hcl    # versión y hashes del provider (se versiona)
└── plan.out               # plan guardado en binario (artefacto local)
```

> 📝 Ojo con dos archivos que suenan parecido: **`backend.tf`** es el bloque de configuración (se
> versiona) y **`backend.config`** son los valores que se pasan con `-backend-config` (no se versiona;
> su plantilla es `backend.config.example`). Ejemplo y archivo real tienen el mismo contenido, así que
> copiar el `.example` no rompe nada: solo cambia el bucket si no es tuyo. Además, `bucket` y `region` del backend están **vacíos a propósito**: son datos del
> entorno, no del código.
>
> ⚠️ Hay **dos regiones distintas** en esta clase: la de la variable `region` es la del **provider**
> (donde irían los recursos) y la de `backend.config` es la **del bucket** del estado. Pueden no
> coincidir.

---

## 🧩 `backend "s3"` explicado

```hcl
# backend.tf
terraform {
  backend "s3" {
    key          = "terraform.tfstate" # Ruta y nombre del archivo de estado
    region       = ""                  # Región del bucket
    bucket       = ""                  # Bucket de S3 donde se almacena el estado
    use_lockfile = true                # Esto reemplaza a dynamodb_table
    encrypt      = true                # Cifrado del estado en S3
  }
}
```

El `required_providers` se queda en `main.tf`, en su propio bloque `terraform`: Terraform combina los
bloques `terraform` de todos los archivos del directorio.

| Argumento | Qué hace |
|-----------|----------|
| `bucket` | Bucket S3 donde se guarda el estado. **Lo eliges tú** y lo pasas al `init`. |
| `key` | Ruta del objeto dentro del bucket. Un estado por entorno: `dev/terraform.tfstate`, `prod/...`. |
| `region` | Región del bucket (no tiene que ver con el provider de los recursos, aunque suela coincidir). |
| `encrypt` | Cifra el objeto en reposo (SSE). |
| `use_lockfile` | Bloqueo nativo de S3: crea un `.tflock` junto al estado. Reemplaza a la tabla DynamoDB. |

> 🔒 `use_lockfile` requiere Terraform **1.10 o superior**. Antes se usaba `dynamodb_table`; hoy ya no
> hace falta DynamoDB para bloquear.

El bloque puede vivir en un archivo propio (`backend.tf`) o dentro de `main.tf`: Terraform carga todos
los `.tf` del directorio. La regla es **un solo bloque `backend` por módulo**; si lo duplicas, el `init`
falla con `Duplicate 'backend' configuration block`. En el curso, `04` y `09-ci-cd` lo tienen en
`backend.tf`.

> ⛔ **El backend no admite variables, `locals` ni funciones.** Si escribes `region = var.region`, el
> `init` falla con `Error: Variables not allowed — Variables may not be used here.` Por eso `bucket` y
> `region` van vacíos y se pasan con `-backend-config` (o con `AWS_REGION`/`AWS_DEFAULT_REGION` en el
> entorno). La variable `region` de esta clase es para el **provider**, no para el backend.

El `provider "aws"` de esta clase tiene la región fija (`us-east-1`); el backend, en cambio, se
configura aparte. Son dos cosas distintas y es normal que difieran.

---

## 🚀 Cómo ejecutar la clase

El ciclo es el de siempre (`init → fmt → validate → plan → apply → destroy`). La única diferencia es
que `init` necesita los datos del backend.

### 1. Inicializar con el backend

Tienes dos formas equivalentes. La del archivo es la recomendada para no repetir flags:

```sh
cd 04-estado-remoto
cp terraform.tfvars.example terraform.tfvars   # región del provider (us-east-2)
cp backend.config.example backend.config       # mismo contenido; cambia el bucket si no es tuyo
terraform init -backend-config=backend.config
```

O con flags:

```sh
terraform init \
  -backend-config="bucket=mi-bucket-de-estado" \
  -backend-config="region=us-east-2" \
  -backend-config="key=04-estado-remoto/terraform.tfstate"
```

Salida esperada:

```
Initializing the backend...

Successfully configured the backend "s3"! Terraform will automatically
use this backend unless the backend configuration changes.

Initializing provider plugins...
...
Terraform has been successfully initialized!
```

### 2. El ciclo normal

```sh
terraform fmt
terraform validate
terraform plan
terraform apply
```

`plan` no encuentra recursos que cambiar, porque la clase no define ninguno:

```
No changes. Your infrastructure matches the configuration.
```

`apply` tampoco crea infraestructura, pero **sí guarda el estado (vacío) en el bucket**: es justo lo que
querías comprobar.

```
Apply complete! Resources: 0 added, 0 changed, 0 destroyed.
```

### 3. Destruir al terminar

```sh
terraform destroy
```

```
No changes. No objects need to be destroyed.
Destroy complete! Resources: 0 destroyed.
```

> ⚠️ `destroy` no borra el objeto del estado en S3: no hay recursos que destruir. Si quieres limpiarlo,
> ver [🧹 Limpieza](#-limpieza).

A partir de aquí, `terraform plan`, `apply` y `state` trabajan contra S3. El comando `init` es el
único que necesita los datos del backend para conectarse.

---

## 🚚 Migrar un estado local existente

Si ya habías aplicado esta clase con estado local, al cambiar de backend Terraform no lo sabe. Se lo
dices con `-migrate-state`:

```sh
terraform init -backend-config=backend.config -migrate-state
```

Terraform pregunta si quieres copiar el estado existente y, si aceptas, lo sube al bucket:

```
Do you want to copy existing state to the new backend?
  Pre-existing state was found in the local backend...
  Enter a value: yes

Successfully migrated the existing state from "local"!
```

Después de migrar, el `terraform.tfstate` local queda obsoleto: Terraform ya no lo usa. Guárdalo como
respaldo un tiempo y luego bórralo.

> 💡 Si cambiaste solo la configuración del backend (por ejemplo, la `key`), `-reconfigure` es
> suficiente; `-migrate-state` es para **mover** el estado de un backend a otro.

---

## 🔍 Verificar dónde quedó el estado

```sh
terraform plan                       # No changes: esta clase no define recursos
aws s3 ls s3://mi-bucket-de-estado/curso-terraform/04-estado-remoto/   # el objeto del estado
```

> 💡 Con el backend ya configurado, `terraform plan` responde `No changes. Your infrastructure matches
> the configuration.` No hay recursos, pero el backend quedó conectado. El objeto del estado aparece en
> S3 recién cuando algo lo escribe (un `apply` con recursos); si no existe, `aws s3 ls` no lista nada.

También puedes mirar el archivo que guarda la configuración del backend en local:

```sh
cat .terraform/terraform.tfstate
```

Ese archivo **no** es el estado de tus recursos: es la metadata del backend (bucket, key, región).

---

## 📊 Variables de la clase

| Variable | Tipo | Default | Para qué |
|----------|------|---------|----------|
| `region` | `string` | `us-east-2` | Región del **provider**. No afecta al backend: la del bucket va en `backend.config`. |

Esta clase **no crea recursos**, así que la región del provider casi no se usa; está para que el patrón
de variables sea el mismo del resto del curso. La región que de verdad importa aquí es la del bucket.

## 🧾 Argumentos del backend

| Argumento | ¿Obligatorio? | Dónde ponerlo |
|-----------|---------------|---------------|
| `bucket` | Sí | `backend.config` o `-backend-config` |
| `key` | Sí (tiene valor) | En el bloque, o config por entorno |
| `region` | Sí | `backend.config` o `-backend-config` |
| `encrypt` | Recomendado | En el bloque |
| `use_lockfile` | Recomendado | En el bloque |
| `profile` | No | Si usas un perfil distinto de AWS para el estado |

No hay variables en esta clase: cambiar de entorno es cambiar de `backend.config`, no de `.tfvars`.

---

## 💡 Buenas prácticas

- **Bucket dedicado al estado**, separado de los buckets de la aplicación: versionado, cifrado y
  acceso mínimo.
- Activa **versioning** y, si puedes, retención: un estado corrupto se recupera con versiones.
- Un `key` por entorno (`dev/`, `staging/`, `prod/`). Nunca compartas el mismo estado entre entornos.
- Bloquea el bucket para que no sea público y restringe quién puede escribir: el estado contiene
  valores sensibles en claro.
- No edites el `.tfstate` a mano. Si algo quedó mal, usa `terraform state mv/rm` con cuidado.
- Recuerda: `plan` y `apply` necesitan credenciales de AWS **y** permisos sobre el bucket del estado.

---

## 🚨 Errores comunes

| Síntoma | Causa | Solución |
|---------|-------|----------|
| `Error: Missing region value` | `region` del backend vacía y sin `AWS_REGION`. | Pasar `-backend-config="region=..."` o definir `AWS_REGION`. |
| `Error: Invalid Value — The value cannot be empty or all whitespace` | `bucket` vacío. | Configurarlo en `backend.config` o con `-backend-config`. |
| `NoSuchBucket` / `S3 bucket does not exist` | El bucket no existe o está en otra región. | Crearlo o corregir `bucket`/`region`. |
| `AccessDenied` al inicializar | Faltan permisos sobre el bucket. | Revisar `s3:GetObject`, `PutObject`, `ListBucket` y el lock. |
| `Backend initialization required, please run "terraform init"` | Cambió la config del backend. | `terraform init -reconfigure` (o `-migrate-state` si moviste el estado). |
| `Error acquiring the state lock` | Otro `apply` en curso o un lock huérfano. | Esperar; si es huérfano, `terraform force-unlock <LOCK_ID>`. |
| `Successfully migrated...` pero el plan quiere recrear todo | Se migró a un estado vacío o con otra `key`. | Revisar la `key` usada en el `init`. |
| `301 ... actual location "us-east-1"` | El `region` del backend no es la región real del bucket. | Poner la del bucket en `backend.config` (y `init -reconfigure`). |
| `403 Forbidden` al leer el estado | El bucket no es tuyo o no tienes permisos. | Usar un bucket propio: los nombres de S3 son globales. |
| `Error: Variables not allowed` | Usaste `var.region` dentro de `backend`. | Pasarlo con `-backend-config` o `AWS_REGION`. |

---

## 🧹 Limpieza

Esta clase **no crea recursos**, así que `terraform destroy` no borra infraestructura:

```sh
terraform destroy
```

```
No changes. No objects need to be destroyed.
Destroy complete! Resources: 0 destroyed.
```

Lo que sí existe es el **objeto del estado** en tu bucket. No lo borres sin pensar: es la memoria de
lo que Terraform gestiona. Si de verdad quieres limpiar todo:

```sh
aws s3 rm s3://mi-bucket-de-estado/curso-terraform/04-estado-remoto/terraform.tfstate
```

> ⚠️ Borrar el estado no borra los recursos de AWS: solo hace que Terraform los "olvide" y los trate
> como si no existieran. Si hay recursos gestionados, quedan huérfanos.

---

## ✅ Checklist

- [ ] `terraform init -backend-config=backend.config` termina con "Successfully configured the backend".
- [ ] Entiendo que este `init` guarda el estado en S3 y no en `./terraform.tfstate`.
- [ ] `terraform plan` responde `No changes` y el backend quedó conectado.
- [ ] Sé distinguir entre `-reconfigure` y `-migrate-state`.
- [ ] El `.tfstate` local no se sube al repositorio.
- [ ] Puedo explicar qué evita `use_lockfile`.
- [ ] Sé por qué `var.region` no se puede usar en `backend.tf`.

---

## 🔜 Siguiente clase

En [`05-data`](../05-data/) Terraform deja de ser solo "crear": por primera vez va a **leer**
infraestructura que ya existe (un grupo IAM) con un `data` source, sin adoptarla.
