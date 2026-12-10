# 🧩 07-modulos — La misma infraestructura, en módulos

> Clase 07 del [Curso Terraform](../README.md). Continúa a [`06-ec2`](../06-ec2/README.md): la
> infraestructura es **la misma**; lo que cambia es cómo está organizada.

En la clase 06 separamos el código por archivos (`main.tf`, `network.tf`, `security.tf`) dentro de un
mismo módulo. Aquí damos el paso siguiente: **módulos independientes** que se invocan desde un módulo
raíz y que solo se comunican por **inputs y outputs**.

La idea de la clase: un módulo es una caja con un **contrato**. Lo de dentro puede cambiar; lo de
fuera solo ve variables de entrada y valores de salida.

---

## 📖 Tabla de contenidos

- [🎯 Objetivos](#-objetivos)
- [🔁 Qué cambia respecto a 06](#-qué-cambia-respecto-a-06)
- [🧭 Arquitectura](#-arquitectura)
- [📁 Estructura de archivos](#-estructura-de-archivos)
- [🧱 Los tres módulos](#-los-tres-módulos)
- [🔧 El root module](#-el-root-module)
- [🔬 Cómo se conectan](#-cómo-se-conectan)
- [🚀 Cómo ejecutar la clase](#-cómo-ejecutar-la-clase)
- [📊 Variables del root](#-variables-del-root)
- [💡 Buenas prácticas](#-buenas-prácticas)
- [🚨 Errores comunes](#-errores-comunes)
- [🧹 Limpieza](#-limpieza)
- [✅ Checklist](#-checklist)
- [🔜 Siguiente clase](#-siguiente-clase)

---

## 🎯 Objetivos

| # | Objetivo |
|---|----------|
| 1 | Explicar qué es un módulo y cuál es su contrato (variables y outputs). |
| 2 | Refactorizar la infraestructura de 06 en `networking`, `security` y `compute`. |
| 3 | Orquestar los módulos desde el root y pasar outputs como inputs. |
| 4 | Entender `terraform init` cuando hay módulos locales. |
| 5 | Reutilizar el módulo cambiando solo variables (por ejemplo, `instance_count`). |

---

## 🔁 Qué cambia respecto a 06

| Aspecto | `06-ec2` | `07-modulos` |
|---------|----------|--------------|
| Organización | Archivos por responsabilidad en un solo módulo | Root + tres **módulos** con su propio contrato |
| Reutilización | Copiar/pegar archivos | Invocar la carpeta desde otro proyecto |
| Variables | Globales a la clase | Cada módulo declara solo las suyas |
| Outputs | Directo desde los recursos | El módulo los expone y el root los re-exporta |
| `required_version` | No definido | Sí (`>= 1.8.0`) |
| Versión del provider | Fijada exacta (`6.41.0`) | Rango flexible (`~> 6.41`) |
| Nombres | `${project}-${environment}` repetido | `local.name_prefix` |
| URLs | `[0]` sobre el primer IP | `for` sobre todos los IPs |
| Escalado | `count = 1` fijo | Variable `instance_count` |
| Reglas del SG | Sin `description` | Con `description` en ingress y egress |

> ⚠️ El refactor **no cambia la infraestructura**: siguen siendo VPC, subnet, IGW, ruta, security
> group y EC2. Si algo cambia en el plan más allá del estado local, es un error del refactor.

---

## 🧭 Arquitectura

Cada caja es un módulo y los recursos que gestiona. Las flechas son los **outputs que se pasan como
inputs**: `vpc_id` va de networking a security, `subnet_id` y `security_group_id` llegan a compute.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../diagrams/07-modulos-arquitectura-dark.png">
  <img alt="Tres módulos: networking con internet gateway, VPC, subnet y route table; security con el security group; compute con la instancia EC2, conectados por vpc_id, subnet_id y sg_id" src="../diagrams/07-modulos-arquitectura.png" width="900">
</picture>

<sub>Iconos: Terraform (svgl), AWS Architecture Icons, Lucide. Fuente editable: [`diagrams/07-modulos-arquitectura.html`](../diagrams/07-modulos-arquitectura.html).</sub>

La topología de red es idéntica a la de 06; si quieres repasarla, mira el
[diagrama de arquitectura de 06](../diagrams/06-ec2-arquitectura.png) o su
[anatomía de contención](../diagrams/06-ec2-relaciones.png).

---

## 📁 Estructura de archivos

```
07-modulos/
├── provider.tf             # terraform + provider (required_version, ~> 6.41)
├── variables.tf            # variables del root
├── locals.tf               # name_prefix y common_tags
├── main.tf                 # orquestación: los tres bloques module
├── outputs.tf              # re-exporta los outputs de los módulos
├── terraform.tfvars.example
├── terraform.tfvars        # valores reales (ignorado por git)
└── modules/
    ├── networking/         # VPC, subnet, IGW, ruta
    │   ├── main.tf
    │   ├── variables.tf
    │   └── outputs.tf
    ├── security/           # security group
    │   ├── main.tf
    │   ├── variables.tf
    │   └── outputs.tf
    └── compute/            # AMI + instancias EC2
        ├── main.tf
        ├── variables.tf
        └── outputs.tf
```

> 📝 El root **no define recursos**: solo variables, locals y llamadas a módulos. Toda la
> infraestructura vive en `modules/`.

---

## 🧱 Los tres módulos

### 🌐 `modules/networking`

| Recurso | Qué aporta |
|---------|------------|
| `aws_vpc` | Red con DNS habilitado (`10.0.0.0/16` por defecto). |
| `aws_subnet` | Subnet pública en la zona indicada. |
| `aws_internet_gateway` | Salida a internet de la VPC. |
| `aws_route_table` | Ruta `0.0.0.0/0` hacia el IGW. |
| `aws_route_table_association` | Asocia la subnet a la tabla. |

**Inputs:** `name_prefix`, `availability_zone` (obligatorios), `vpc_cidr`, `subnet_cidr`, `common_tags`.
**Outputs:** `vpc_id`, `subnet_id`.

### 🔒 `modules/security`

| Recurso | Qué aporta |
|---------|------------|
| `aws_security_group` | Firewall con `ingress` 80/tcp y `egress` total, con `description`. |

**Inputs:** `name_prefix`, `vpc_id`, `common_tags`.
**Output:** `security_group_id`.

### 💻 `modules/compute`

| Recurso | Qué aporta |
|---------|------------|
| `data.aws_ami` | Busca la AMI más reciente de Amazon Linux 2023. |
| `aws_instance` | Instancias con Apache en `user_data`, `count = instance_count`. |

**Inputs:** `name_prefix`, `subnet_id`, `security_group_ids`, `key_name` (obligatorios), `instance_type`, `instance_count`, `root_volume_size`, `common_tags`.
**Outputs:** `instance_ids`, `public_ips`, `web_urls`.

---

## 🔧 El root module

`main.tf` solo conecta los módulos:

```hcl
module "networking" {
  source            = "./modules/networking"
  name_prefix       = local.name_prefix
  availability_zone = "${var.region}a"
  common_tags       = local.common_tags
}

module "security" {
  source      = "./modules/security"
  name_prefix = local.name_prefix
  vpc_id      = module.networking.vpc_id
  common_tags = local.common_tags
}

module "compute" {
  source             = "./modules/compute"
  name_prefix        = local.name_prefix
  subnet_id          = module.networking.subnet_id
  security_group_ids = [module.security.security_group_id]
  key_name           = var.key_name
  instance_type      = var.instance_type
  instance_count     = var.instance_count
  common_tags        = local.common_tags
}
```

`locals.tf` centraliza lo que comparten todos:

- `name_prefix` → `"${var.project_name}-${var.environment}"` (ej. `tfcourse-dev`).
- `common_tags` → las cinco etiquetas que ya viste en 06.

---

## 🔬 Cómo se conectan

```mermaid
flowchart LR
    root["root module<br/>main.tf"] --> net["modules/networking"]
    root --> sec["modules/security"]
    root --> comp["modules/compute"]
    net -- "vpc_id" --> sec
    net -- "subnet_id" --> comp
    sec -- "security_group_id" --> comp
```

Puntos clave:

1. El root **no lee recursos**: solo outputs de módulos (`module.<nombre>.<output>`).
2. Cada módulo declara en `variables.tf` lo que necesita; nada de variables globales ocultas.
3. Los módulos locales se enlazan en `terraform init` (no hace falta subirlos a ningún registry).

---

## 🚀 Cómo ejecutar la clase

```sh
cd 07-modulos
# si aún no existe tu terraform.tfvars, créalo desde el ejemplo y completa key_name
[ -f terraform.tfvars ] || cp terraform.tfvars.example terraform.tfvars
terraform init
terraform fmt
terraform validate
terraform plan -out plan.out
terraform apply plan.out

# al terminar la práctica
terraform destroy
```

Salida esperada:

```
Plan: 7 to add, 0 to change, 0 to destroy.
...
Apply complete! Resources: 7 added, 0 changed, 0 destroyed.

Outputs:

instance_public_ips = ["54.123.45.67"]
web_urls            = ["http://54.123.45.67"]
```

Prueba la web:

```sh
curl "$(terraform output -json web_urls | jq -r '.[0]')"
```

> ⏱️ Apache tarda unos segundos en arrancar. Si el `curl` falla al principio, espera y reintenta.

---

## 📊 Variables del root

| Variable | Tipo | Default | Para qué |
|----------|------|---------|----------|
| `region` | `string` | `us-east-1` | Región del provider. El `.tfvars` usa `us-east-2`. |
| `org_name` | `string` | `felipecorp` | Etiqueta `Organization`. |
| `project_name` | `string` | `tfcourse` | Prefijo de nombres y etiqueta. |
| `environment` | `string` | `dev` | Prefijo de nombres y etiqueta. |
| `key_name` | `string` | — | **Obligatoria**: key pair para las instancias. |
| `instance_type` | `string` | `t3.micro` | Tipo de instancia. |
| `instance_count` | `number` | `1` | Número de instancias. |

> 💡 Prueba `instance_count = 2`: el módulo `compute` crea dos instancias y `web_urls` devuelve las
> dos URLs. Es la ventaja del módulo: el consumidor solo cambia un número.

---

## 💡 Buenas prácticas

- **Un módulo, una responsabilidad**: red, seguridad y cómputo por separado.
- El módulo **no configura el provider**: recibe lo que necesita por variables.
- Documenta el contrato: cada `variable` y cada `output` con `description`.
- Usa `locals` para lo que se repite (nombres, etiquetas) en el root, no dentro de los módulos.
- No metas `terraform.tfvars` dentro de los módulos: los valores llegan por variables.
- Si publicas el módulo (registry/Git), fija una **versión** en `source`.
- Mantén los módulos pequeños: si crece, divídelo antes de que tenga diez variables.

---

## 🚨 Errores comunes

| Síntoma | Causa | Solución |
|---------|-------|----------|
| `Module not installed` | Se añadió o cambió un `module` y no se ejecutó `init`. | `terraform init` (o `terraform get`). |
| `Unsupported argument` en un `module` | Se pasa una variable que el módulo no declara. | Revisar `variables.tf` del módulo. |
| `Reference to undeclared module` | `source` mal escrito o ruta inexistente. | Corregir la ruta relativa (`./modules/...`). |
| `No value for required variable "key_name"` | Falta el `.tfvars` o `key_name`. | Copiar el `.example` y completarlo. |
| `Invalid count argument` | `instance_count` negativo. | Usar `0` o más. |
| `Error: Output refers to ...` | El output del root apunta a un output que el módulo no exporta. | Revisar `modules/*/outputs.tf`. |
| El plan quiere **reemplazar** algo tras el refactor | Cambió un nombre (`name_prefix`) o una etiqueta `Name`. | Comparar con 06; el refactor no debe cambiar recursos. |

---

## 🧹 Limpieza

```sh
terraform destroy
```

Terraform destruye primero lo que depende de otros (instancia → security group → red):

```
aws_instance.ec2_instance[0]: Destroying...
aws_security_group.app_sg: Destroying...
...
Destroy complete! Resources: 7 destroyed.
```

Comprobación final: `terraform state list` queda vacío y en AWS no quedan la instancia, el security
group ni la VPC. El **key pair no lo crea Terraform**, así que sigue en tu cuenta.

---

## ✅ Checklist

- [ ] `terraform init` instala/enlaza los tres módulos locales.
- [ ] `terraform validate` responde `Success!`.
- [ ] Entiendo el contrato de cada módulo (inputs/outputs).
- [ ] El plan muestra `7 to add` la primera vez.
- [ ] `terraform output -json web_urls` devuelve las URLs.
- [ ] Con `instance_count = 2` se crean dos instancias.
- [ ] `terraform destroy` deja todo limpio.

---

## 🔜 Siguiente clase

En [`08-import`](../08-import/) Terraform deja de crear desde cero: adopta un bucket S3 que ya existe
en la cuenta, con un bloque `import` y `lifecycle.prevent_destroy`.
