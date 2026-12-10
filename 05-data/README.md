# 🔎 05-data — Leer infraestructura existente con `data`

> Clase 05 del [Curso Terraform](../README.md). Continúa a [`04-estado-remoto`](../04-estado-remoto/README.md):
> se asume que ya sabes crear recursos, etiquetarlos y trabajar con el estado.

Hasta aquí Terraform solo **creaba** cosas. Esta clase presenta la otra mitad: leer infraestructura
que ya existe y que Terraform **no** gestiona. Una policy administrada por AWS, una AMI de Amazon,
una VPC de la empresa… todo eso se consulta con un **`data` source**.

La idea de la clase: un `data` source **lee** (no crea ni adopta), y con lo leído se puede tomar una
decisión, como adjuntar una policy existente a un usuario nuevo.

---

## 📖 Tabla de contenidos

- [🎯 Objetivos](#-objetivos)
- [🚩 Punto de partida](#-punto-de-partida)
- [🧭 Arquitectura](#-arquitectura)
- [📁 Estructura de archivos](#-estructura-de-archivos)
- [🧩 `data` vs. `resource`](#-data-vs-resource)
- [👤 El usuario y la policy adjunta](#-el-usuario-y-la-policy-adjunta)
- [🔬 Qué hace Terraform en el plan](#-qué-hace-terraform-en-el-plan)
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
| 1 | Distinguir un `data` source de un `resource`. |
| 2 | Leer una policy administrada por AWS con `data "aws_iam_policy"`. |
| 3 | Crear un usuario y adjuntarle la policy con `aws_iam_user_policy_attachment`. |
| 4 | Entender que un `data` source se evalúa en el `plan` y **falla** si el recurso no existe. |
| 5 | Saber que `destroy` borra lo que gestionas, no lo que solo lees. |

---

## 🚩 Punto de partida

Se asume de las clases anteriores:

- Recursos, variables y etiquetas ([01-intro](../01-intro/README.md), [03-almacenamiento](../03-almacenamiento/README.md)).
- `outputs` y `terraform output` ([02-outputs](../02-outputs/README.md)); aquí se publican
  `new_user_name` y `new_user_arn`, sin explicación extra.
- El estado y por qué importa ([04-estado-remoto](../04-estado-remoto/README.md)).

Lo nuevo de esta clase: **`data` sources** y recursos de asociación (attachment).

> ℹ️ La clase lee una **policy administrada por AWS** (`IAMReadOnlyAccess`) que ya existe en toda
> cuenta: no hay que crear nada antes de empezar.

> ⚠️ **¿Por qué no un grupo IAM?** En el plan Free de la experiencia nueva de AWS, la SCP del plan
> bloquea `iam:CreateGroup`, `iam:AddUserToGroup` y `iam:AttachGroupPolicy`, así que no se pueden crear
> grupos. El patrón es idéntico: en un plan pago (o una cuenta clásica) se usaría
> `data "aws_iam_group"` + `aws_iam_user_group_membership`; aquí se usa una policy para poder completar
> el ejercicio.

---

## 🧭 Arquitectura

Tres piezas: la policy existente (se lee), el usuario nuevo (se crea) y el attachment que los une.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../diagrams/05-data-arquitectura-dark.png">
  <img alt="Terraform leyendo la policy IAMReadOnlyAccess con un data source, creando el usuario tfcourse-staging-user y adjuntándole la policy" src="../diagrams/05-data-arquitectura.png" width="800">
</picture>

<sub>Iconos: Terraform (svgl), AWS Architecture Icons, Lucide. Fuente editable: [`diagrams/05-data-arquitectura.html`](../diagrams/05-data-arquitectura.html).</sub>

La policy aparece con una flecha **punteada** porque no se crea: solo se consulta. Si la policy no
existe o no es adjuntable, el plan se detiene.

---

## 📁 Estructura de archivos

```
05-data/
├── main.tf                # data source + usuario + attachment + outputs (todo junto)
├── provider.tf            # bloque terraform + provider
├── variable.tf            # 4 variables, todas con default
├── terraform.tfvars.example # región us-east-2 y valores del entorno
├── terraform.tfvars       # valores reales (ignorado por git)
├── .terraform.lock.hcl
└── plan.out
```

> 📝 En esta clase todo está en `main.tf`, incluidos los `output`. En las clases 02 y 03 había un
> archivo aparte (`outputs.tf` / `output.tf`); el nombre y la cantidad de archivos es una decisión de
> estilo, Terraform carga todos los `.tf` del directorio.

---

## 🧩 `data` vs. `resource`

```hcl
data "aws_iam_policy" "read_only" {
  name = "IAMReadOnlyAccess"
}
```

| | `resource` | `data` source |
|---|---|---|
| ¿Quién lo crea? | Terraform | Ya existe (lo creó otro equipo, la consola o otra config) |
| ¿Terraform lo gestiona? | Sí: puede modificarlo y borrarlo | No: solo lo lee |
| ¿Qué guarda en el estado? | El recurso completo | Una foto de sus atributos |
| `terraform destroy` | Lo elimina | **No lo toca** |
| Si no existe | Lo crea | **Error** |

Se usa `data.` para referenciarlo:

```hcl
policy_arn = data.aws_iam_policy.read_only.arn
```

> 💡 Leer no es adoptar. Para que Terraform **gestione** algo que ya existe se usa `terraform import`
> (o un bloque `import`), que es el tema de [`08-import`](../08-import/).

---

## 👤 El usuario y la policy adjunta

```hcl
resource "aws_iam_user" "new_user" {
  name = "${var.project_name}-${var.enviroment}-user"

  tags = {
    "project"    = var.project_name
    "class"      = "05-data"
    "created_by" = var.created_by
  }
}

resource "aws_iam_user_policy_attachment" "attach_read_only" {
  user       = aws_iam_user.new_user.name
  policy_arn = data.aws_iam_policy.read_only.arn
}
```

| Pieza | Qué hace |
|-------|----------|
| `aws_iam_user.new_user` | Crea el usuario `tfcourse-staging-user` (con los defaults). |
| `aws_iam_user_policy_attachment` | Recurso de **asociación**: la policy no se "pega" al usuario con un argumento, el attachment es un recurso aparte. |

Ese patrón (`recurso` + `recurso de asociación`) se repite en Terraform: `aws_route_table_association`,
`aws_security_group_rule`, etc. Se hace así para que la relación tenga su propio ciclo de vida: el
usuario y "el usuario tiene esta policy" son dos cosas distintas.

> 🔎 El nombre del usuario se arma con `var.enviroment` (sic). La variable está mal escrita en el
> código de la clase; en el `.tfvars` debes usar exactamente `enviroment`. Lo correcto en un proyecto
> real sería renombrarla a `environment`.

---

## 🔬 Qué hace Terraform en el plan

```mermaid
sequenceDiagram
    autonumber
    participant Dev as 👩‍💻 Dev
    participant TF as ⚙️ Terraform
    participant IAM as ☁️ AWS IAM

    Dev->>TF: terraform plan
    TF->>IAM: GetPolicy(IAMReadOnlyAccess)   [data]
    IAM-->>TF: ARN y nombre de la policy
    TF-->>Dev: Plan: 2 to add (usuario + attachment)

    Dev->>TF: terraform apply
    TF->>IAM: CreateUser(tfcourse-staging-user)
    TF->>IAM: AttachUserPolicy(tfcourse-staging-user, IAMReadOnlyAccess)
    TF-->>Dev: Apply complete! Resources: 2 added
```

Puntos clave:

1. El `data` source se consulta durante el `plan`: si la policy no existe, el plan falla antes de
   crear nada.
2. El usuario y el attachment son **dos** recursos: el plan dice `2 to add`.
3. La policy nunca aparece como recurso de Terraform, así que no se puede destruir desde aquí.

---

## 🚀 Cómo ejecutar la clase

No hay prerrequisito que crear: la policy ya existe.

```sh
cd 05-data
cp terraform.tfvars.example terraform.tfvars   # ya trae region = "us-east-2"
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
aws_iam_user.new_user: Creating...
aws_iam_user_policy_attachment.attach_read_only: Creating...
Apply complete! Resources: 2 added, 0 changed, 0 destroyed.

Outputs:

new_user_arn  = "arn:aws:iam::123456789012:user/tfcourse-staging-user"
new_user_name = "tfcourse-staging-user"
policy_name   = "IAMReadOnlyAccess"
```

---

## 📊 Variables de la clase

| Variable | Tipo | Default | Para qué |
|----------|------|---------|----------|
| `region` | `string` | `us-east-1` | El `.tfvars` de la clase usa `us-east-2`. |
| `project_name` | `string` | `tfcourse` | Prefijo del nombre del usuario. |
| `enviroment` | `string` | `staging` | Parte del nombre. **Mal escrita a propósito**: en el `.tfvars` va igual. |
| `created_by` | `string` | `felipe` | Etiqueta del usuario. |

---

## 💡 Buenas prácticas

- Usa `data` solo para **leer**; si necesitas gestionar, importa (clase 08).
- Un `data` source que no encuentra su recurso rompe el plan de todo el módulo: elige policies
  estables (las administradas por AWS existen en cualquier cuenta).
- Prefiere policies/roles existentes a duplicar permisos: es el patrón real en empresas.
- Escribe `description` en los outputs (aquí los tres la tienen): documentan el contrato del módulo.
- Etiqueta lo que creas: el usuario lleva `project`, `class` y `created_by`.

---

## 🚨 Errores comunes

| Síntoma | Causa | Solución |
|---------|-------|----------|
| Error al leer la policy durante el `plan` | El `name` no existe o no es una policy adjuntable. | Usar una policy administrada, p. ej. `IAMReadOnlyAccess` o `ReadOnlyAccess`. |
| `EntityAlreadyExists: User with name tfcourse-staging-user already exists` | El usuario existe pero no está en el estado. | Importarlo (clase 08) o borrarlo. |
| `Value for undeclared variable` al usar `-var="environment=prod"` | La variable se llama `enviroment`. | Usar `-var="enviroment=prod"`. |
| `destroy` deja la policy intacta | La policy es un `data` administrado por AWS. | Es lo esperado: no se gestiona ni se borra. |
| `AccessDenied` al adjuntar la policy | Faltan permisos (`iam:AttachUserPolicy`). | Revisar los permisos del rol/usuario que ejecuta Terraform. |

---

## 🧹 Limpieza

```sh
terraform destroy
```

```
aws_iam_user_policy_attachment.attach_read_only: Destroying...
aws_iam_user.new_user: Destroying... [id=tfcourse-staging-user]
Destroy complete! Resources: 2 destroyed.
```

Comprobación final: `terraform state list` queda vacío y el usuario desaparece de IAM, pero
**`IAMReadOnlyAccess` sigue existiendo**: es una policy administrada por AWS, no la creó esta
configuración.

> ⚠️ No intentes borrar la policy: AWS no lo permite y otras cuentas/proyectos pueden depender de ella.

---

## ✅ Checklist

- [ ] Entiendo la diferencia entre leer (`data`) y gestionar (`resource`).
- [ ] El plan muestra `2 to add` y no intenta tocar la policy.
- [ ] `terraform output -raw new_user_name` devuelve el usuario.
- [ ] `terraform output -raw policy_name` devuelve `IAMReadOnlyAccess`.
- [ ] `terraform destroy` borra el usuario y el attachment, pero no la policy.
- [ ] Sé por qué esta clase usa una policy y no un grupo IAM.

---

## 🔜 Siguiente clase

En [`06-ec2`](../06-ec2/) llega la primera infraestructura "de verdad": VPC, subnet pública, internet
gateway, rutas, security group y una instancia EC2 que sirve una página con Apache.
