# 📤 02-outputs — Exponer valores con outputs

> Clase 02 del [Curso Terraform](../README.md). Continúa a [`01-intro`](../01-intro/README.md):
> se asume que ya sabes `init`, `plan`, `apply` y cómo funcionan las variables.

En la clase anterior el usuario IAM existía en AWS, pero su nombre y su ARN solo se veían en la
consola o con `terraform state show`. Un **output** convierte un atributo del recurso en un valor
con nombre que puedes leer desde la terminal, un script o **otra** configuración de Terraform.

Dicho corto: las **variables** son la entrada de un módulo; los **outputs** son su salida.

---

## 📖 Tabla de contenidos

- [🎯 Objetivos](#-objetivos)
- [🔁 Qué cambia respecto a 01](#-qué-cambia-respecto-a-01)
- [🧭 Arquitectura](#-arquitectura)
- [📁 Estructura de archivos](#-estructura-de-archivos)
- [🧩 `outputs.tf` explicado](#-outputstf-explicado)
- [🔬 El viaje de un output](#-el-viaje-de-un-output)
- [🚀 Cómo ejecutar la clase](#-cómo-ejecutar-la-clase)
- [📤 Leer los outputs](#-leer-los-outputs)
- [🔗 Consumir outputs desde otra configuración](#-consumir-outputs-desde-otra-configuración)
- [📊 Variables de la clase](#-variables-de-la-clase)
- [🧮 output vs. variable](#-output-vs-variable)
- [💡 Buenas prácticas](#-buenas-prácticas)
- [🚨 Errores comunes](#-errores-comunes)
- [🧹 Limpieza](#-limpieza)
- [✅ Checklist](#-checklist)
- [🔜 Siguiente clase](#-siguiente-clase)

---

## 🎯 Objetivos

| # | Objetivo |
|---|----------|
| 1 | Entender qué es un output y para qué sirve. |
| 2 | Declarar outputs con `value` y `description`. |
| 3 | Consultarlos con `terraform output`, `-raw` y `-json`. |
| 4 | Saber que los outputs viven en el **estado**, no en la configuración. |
| 5 | Consumir outputs desde otra configuración (vista previa de `terraform_remote_state`). |

---

## 🔁 Qué cambia respecto a 01

| Aspecto | `01-intro` | `02-outputs` |
|---------|------------|--------------|
| Recurso | `aws_iam_user.app_server` | el mismo tipo y nombre lógico |
| Entradas | `region` y `app_name` obligatorias | todas con `default`: corre sin `.tfvars` |
| Archivo nuevo | — | **`outputs.tf`** |
| Usuario en AWS | `clase_01_intro-test-user` | `clase_02_outputs-test-user` |
| Cómo ves el resultado | consola de AWS o `terraform state show` | **`terraform output`** |

> ⚠️ Cada clase es un **root module independiente**, con su propio estado. `02-outputs` **no adopta**
> el usuario de `01`: crea el suyo (`clase_02_outputs-test-user`). Lo que se reutiliza es el patrón de
> configuración, no el recurso.

---

## 🧭 Arquitectura

Misma arquitectura que la clase 01 (Terraform + estado local → usuario IAM en AWS). Lo nuevo es la
tercera pieza: los outputs leen del estado y los publican para quien los consuma.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../diagrams/02-outputs-arquitectura-dark.png">
  <img alt="Terraform CLI y terraform.tfstate en tu máquina, terraform output leyendo los valores user_name y user_arn, y el usuario AWS IAM app_server creado en AWS Cloud" src="../diagrams/02-outputs-arquitectura.png" width="890">
</picture>

<sub>Iconos: Terraform (svgl), AWS Architecture Icons, Lucide. Fuente editable: [`diagrams/02-outputs-arquitectura.html`](../diagrams/02-outputs-arquitectura.html).</sub>

Detalle importante: el output **no** crea nada ni consulta a AWS. Es una lectura del estado, por eso
existe recién después de un `apply` exitoso.

---

## 📁 Estructura de archivos

```
02-outputs/
├── main.tf                  # Bloque terraform + provider + aws_iam_user (igual que en 01)
├── variables.tf             # 4 variables, todas con default
├── outputs.tf               # ⬅ archivo nuevo: user_name y user_arn
├── .terraform.lock.hcl      # Versión y hashes exactos del provider (se versiona)
├── .terraform/              # Binarios del provider descargados por init (ignorado)
└── plan.out                 # Plan guardado en binario (artefacto local)
```

Esta clase **no necesita** `terraform.tfvars` para funcionar: `region` y `app_name` tienen valor por
defecto en `variables.tf` (si existe un `.tfvars`, Terraform lo toma igual y pisa esos valores). El
nombre del usuario sale de `"${var.app_name}-test-user"`, es decir,
**`clase_02_outputs-test-user`**.

---

## 🧩 `outputs.tf` explicado

```hcl
output "user_name" {
  value       = aws_iam_user.app_server.name
  description = "Nombre del usuario IAM creado para la aplicación"
}

output "user_arn" {
  value       = aws_iam_user.app_server.arn
  description = "ARN del usuario IAM creado para la aplicación"
}
```

| Argumento | Qué hace |
|-----------|----------|
| `output "user_name"` | El **nombre** del output. Es el identificador que usas al consultarlo y el nombre con el que otra configuración lo lee: es un contrato público, cámbialo con cuidado. |
| `value` | La expresión que se evalúa contra el estado. Aquí son atributos del recurso: `.name` y `.arn`. |
| `description` | Documentación del output. Se guarda en el estado y sirve como referencia para quien lo consume. |
| `sensitive` | Opcional. Oculta el valor en el listado y lo marca como secreto en el plan. |

> Los outputs no solo pueden ser strings: también listas, mapas u objetos completos, por ejemplo
> `value = aws_instance.ec2_instance[*].public_ip`. En [`06-ec2`](../06-ec2/output.tf) verás la forma
> clásica (`.*.public_ip`) y en [`07-modulos`](../07-modulos/outputs.tf) la moderna (`[*]`).

---

## 🔬 El viaje de un output

```mermaid
sequenceDiagram
    autonumber
    participant Dev as 👩‍💻 Dev
    participant TF as ⚙️ Terraform
    participant State as 📄 terraform.tfstate

    Dev->>TF: terraform apply plan.out
    TF->>State: guarda el usuario y sus atributos (name, arn)
    Dev->>TF: terraform output
    TF->>State: lee los valores declarados en outputs.tf
    TF-->>Dev: user_name = "clase_02_outputs-test-user"
```

Puntos clave:

1. Los outputs se calculan al **aplicar** y quedan guardados en el estado.
2. Si no hay estado (o nunca aplicaste), `terraform output` no tiene nada que mostrar.
3. Si borras el recurso con `destroy`, el estado queda sin valores y los outputs desaparecen.
4. Cambiar un `value` no toca AWS: solo cambia lo que se publica. Cambiar el **nombre** del output
   sí puede romper a quien lo consume.

---

## 🚀 Cómo ejecutar la clase

Como todas las variables tienen `default`, no hace falta crear `terraform.tfvars`:

```sh
cd 02-outputs
terraform init
terraform fmt
terraform validate
terraform plan -out plan.out
terraform apply plan.out

# al terminar la práctica
terraform destroy
```

Salida esperada del apply:

```
aws_iam_user.app_server: Creating...
aws_iam_user.app_server: Creation complete after 1s [id=clase_02_outputs-test-user]

Apply complete! Resources: 1 added, 0 changed, 0 destroyed.

Outputs:

user_arn  = "arn:aws:iam::123456789012:user/clase_02_outputs-test-user"
user_name = "clase_02_outputs-test-user"
```

> Terraform imprime los outputs **también** al final del `apply`: es la primera vez que los ves.

---

## 📤 Leer los outputs

```sh
terraform output                  # todos, en formato nombre = valor
terraform output user_arn         # solo uno
terraform output -raw user_name   # sin comillas: ideal para scripts
terraform output -json            # objeto JSON: ideal para jq / CI
```

Ejemplo de uso en un script:

```sh
ARN=$(terraform output -raw user_arn)
echo "El usuario quedó en $ARN"
```

| Forma | Cuándo usarla |
|-------|---------------|
| `terraform output` | Revisión manual, al terminar el apply. |
| `terraform output -raw <nombre>` | Sustituir el valor en un comando de shell. |
| `terraform output -json` | Consumirlo desde `jq`, un pipeline o otro programa. |

`terraform output` **no** modifica nada: es una lectura del estado.

Ojo con la forma del JSON: cada output viene envuelto, así que el valor está en `.value`.

```sh
terraform output -json | jq -r '.user_arn.value'
```

```json
{
  "user_arn": {
    "sensitive": false,
    "type": "string",
    "value": "arn:aws:iam::123456789012:user/clase_02_outputs-test-user"
  }
}
```

> ⚠️ `-json` incluye también el valor real de los outputs marcados como `sensitive`. No pegues esa
> salida en logs, tickets ni en la consola de CI.

---

## 🔗 Consumir outputs desde otra configuración

Un output sirve para que **otro** root module lea valores sin duplicarlos. El puente es el estado
compartido:

```hcl
data "terraform_remote_state" "iam" {
  backend = "s3"
  config = {
    bucket = "mi-bucket-terraform"
    key    = "02-outputs/terraform.tfstate"
    region = "us-east-1"
  }
}

output "arn_del_usuario" {
  value = data.terraform_remote_state.iam.outputs.user_arn
}
```

Esto requiere un **backend remoto**, que es el tema de [`04-estado-remoto`](../04-estado-remoto/).
Con estado local (como en esta clase) los outputs solo se leen desde el mismo directorio.

---

## 📊 Variables de la clase

Todas tienen `default`, por eso la clase funciona sin archivo de valores:

| Variable | Tipo | Default |
|----------|------|---------|
| `region` | `string` | `us-east-1` |
| `app_name` | `string` | `clase_02_outputs` |
| `project_name` | `string` | `curso_terraform` |
| `created_by` | `string` | `terraform` |

Si quieres cambiarlas sin editar el .tf:

```sh
terraform plan -out plan.out -var="app_name=mi_app" -var="region=us-east-2"
```

---

## 🧮 output vs. variable

| | Variable (`variable`) | Output (`output`) |
|---|---|---|
| Dirección | Entra al módulo | Sale del módulo |
| Se define en | `variables.tf` | `outputs.tf` |
| Se consume con | `var.<nombre>` | `terraform output` o `<modulo>.<output>` |
| Vive en el estado | Sí, como valor de entrada | Sí, como valor de salida |
| Sirve para | Parametrizar la configuración | Publicar resultados y conectar módulos |

---

## 💡 Buenas prácticas

- **Siempre** escribe `description`: el output es documentación para quien lo consume.
- Trata el nombre del output como un **contrato**: renombrarlo rompe a los consumidores.
- No publiques secretos como outputs. Si no hay alternativa, marca `sensitive = true` y recuerda que
  **el valor igual queda en el estado en claro**: protege el backend (por eso existe la clase 04).
- Publica lo mínimo necesario: un output por cada dato que realmente se consume.
- Usa `-raw` solo para strings; para estructuras usa `-json`.

---

## 🚨 Errores comunes

| Síntoma | Causa | Solución |
|---------|-------|----------|
| `Warning: No outputs found` | No hay estado o nunca se aplicó la configuración. | Ejecutar `terraform apply` primero. |
| `Error: Output refers to a resource that does not exist` | `value` apunta a un recurso/atributo inválido. | Revisar el nombre del recurso y correr `terraform validate`. |
| `Error: Unsupported value for raw output` | El output es lista/mapa/objeto. | Usar `terraform output -json` y filtrar. |
| El output se ve como `<sensitive>` | Está marcado con `sensitive = true`. | Pedirlo por nombre (`terraform output <nombre>`) solo si es seguro mostrarlo. |
| Cambié el `value` y AWS no cambió | Los outputs no son infraestructura. | Es lo esperado: solo cambia lo publicado. |

---

## 🧹 Limpieza

Al terminar, destruye el usuario para no dejar recursos huérfanos:

```sh
terraform destroy
```

```
aws_iam_user.app_server: Destroying... [id=clase_02_outputs-test-user]
aws_iam_user.app_server: Destruction complete after 1s

Destroy complete! Resources: 1 destroyed.
```

Comprobación final: `terraform state list` no devuelve nada y `terraform output` avisa
`Warning: No outputs found` (sin estado, no hay valores que publicar).

---

## ✅ Checklist

- [ ] `terraform validate` responde `Success!`.
- [ ] El `apply` imprime al final `user_name` y `user_arn`.
- [ ] `terraform output -raw user_arn` devuelve solo el ARN, sin comillas.
- [ ] `terraform output -json | jq -r .user_name.value` devuelve el nombre del usuario.
- [ ] Entiendo que el output se lee del estado y no de AWS.
- [ ] Ejecuté `terraform destroy` y `terraform output` quedó vacío.

---

## 🔜 Siguiente clase

En [`03-almacenamiento`](../03-almacenamiento/) el recurso deja de ser un usuario IAM y pasa a ser un
bucket S3, con `locals` centralizando las etiquetas y outputs para el nombre y el ARN del bucket.
