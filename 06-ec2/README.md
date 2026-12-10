# 🧱 06-ec2 — VPC, subnet y una instancia web

> Clase 06 del [Curso Terraform](../README.md). Continúa a [`05-data`](../05-data/README.md):
> ya sabes leer con `data`, etiquetar con `locals` y publicar con `outputs`.

Aquí llega la primera infraestructura "de verdad": una red completa (VPC, subnet, internet gateway,
rutas), un firewall y una máquina que sirve una página web. Son **siete recursos** que Terraform crea
en orden gracias a su grafo de dependencias, más un `data` source para elegir la imagen del sistema.

La idea de la clase: **una instancia no existe sola**. Sin VPC, subnet, ruta y security group no hay
forma de llegar a ella desde internet.

---

## 📖 Tabla de contenidos

- [🎯 Objetivos](#-objetivos)
- [🚩 Punto de partida](#-punto-de-partida)
- [🧭 Arquitectura](#-arquitectura)
- [🔬 Anatomía de la red](#-anatomía-de-la-red)
- [📁 Estructura de archivos](#-estructura-de-archivos)
- [🧩 La red, recurso por recurso](#-la-red-recurso-por-recurso)
- [💿 El `data` de la AMI](#-el-data-de-la-ami)
- [🔐 Security group](#-security-group)
- [💻 La instancia y `user_data`](#-la-instancia-y-user_data)
- [🧮 `count` y outputs](#-count-y-outputs)
- [🔬 Orden de creación](#-orden-de-creación)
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
| 1 | Entender qué hace "pública" a una subnet: ruta a internet + IP pública. |
| 2 | Crear la red completa y asociarla con `aws_route_table_association`. |
| 3 | Abrir solo el puerto necesario en un `aws_security_group`. |
| 4 | Elegir la AMI con un `data` source en vez de escribir un ID a mano. |
| 5 | Provisionar software al arrancar con `user_data`. |
| 6 | Leer los outputs (`web_url`) para acceder al servidor. |

---

## 🚩 Punto de partida

Se asume de las clases anteriores:

- Recursos, variables, `locals` y `merge()` ([01-intro](../01-intro/README.md), [03-almacenamiento](../03-almacenamiento/README.md)).
- `data` sources ([05-data](../05-data/README.md)): aquí se usa para buscar la AMI, sin volver a
  explicar el concepto.
- `outputs` y `terraform output` ([02-outputs](../02-outputs/README.md)).
- Estado local y por qué `plan.out` es un artefacto ([01-intro](../01-intro/README.md)).

Lo nuevo de esta clase: **red en AWS** (VPC, subnet, IGW, rutas), **security groups** y **EC2 con
`user_data`**.

> ⚠️ Esta clase **crea recursos que cuestan dinero** (una instancia `t3.micro` y su disco). Destrúyela
> al terminar.

---

## 🧭 Arquitectura

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../diagrams/06-ec2-arquitectura-dark.png">
  <img alt="Internet entra por el internet gateway a una VPC 10.0.0.0/16, a la subnet pública 10.0.1.0/24 donde corre una instancia EC2 con Apache" src="../diagrams/06-ec2-arquitectura.png" width="900">
</picture>

<sub>Iconos: Terraform (svgl), AWS Architecture Icons, Lucide. Fuente editable: [`diagrams/06-ec2-arquitectura.html`](../diagrams/06-ec2-arquitectura.html).</sub>

El camino es: **internet → internet gateway → subnet pública → instancia**. El security group decide
qué tráfico puede entrar (80) y qué puede salir (todo).

---

## 🔬 Anatomía de la red

El diagrama anterior muestra el recorrido; este muestra **qué contiene qué** y dónde actúa cada pieza.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../diagrams/06-ec2-relaciones-dark.png">
  <img alt="Internet fuera de la VPC 10.0.0.0/16; dentro están el internet gateway, la route table y la subnet pública 10.0.1.0/24; dentro de la subnet, el security group rodea la instancia EC2" src="../diagrams/06-ec2-relaciones.png" width="960">
</picture>

<sub>Diagrama de contención (skill `diagram-design`). Fuente editable: [`diagrams/06-ec2-relaciones.html`](../diagrams/06-ec2-relaciones.html).</sub>

Tres ideas para leerlo:

1. **Todo lo de red vive en la VPC.** La subnet es un recorte de la VPC en una zona (`us-east-2a`); no es una red aparte.
2. **El security group rodea la instancia, no la subnet.** Es un firewall que se aplica a la instancia (a su ENI); por eso está dibujado como un anillo punteado dentro de la subnet.
3. **La ruta es lo que hace pública la subnet.** El internet gateway conecta, la route table (`0.0.0.0/0 → igw`) decide la salida y la instancia necesita IP pública para que la respuesta llegue.

---

## 📁 Estructura de archivos

```
06-ec2/
├── main.tf                  # data AMI + la instancia EC2 (el workload)
├── network.tf               # VPC, subnet, internet gateway y rutas
├── security.tf              # security group
├── locals.tf                # common_tags compartidos por todos los recursos
├── provider.tf              # bloque terraform + provider
├── variable.tf              # 5 variables (key_name es obligatoria)
├── output.tf                # IP pública, URL, ids de VPC y subnet
├── terraform.tfvars.example # región us-east-2, nombres y key_name
├── terraform.tfvars         # valores reales (ignorado por git)
├── .terraform.lock.hcl
└── plan.out
```

> 📝 Los recursos están separados por **responsabilidad** (red, seguridad, cómputo), no por tipo.
> Terraform carga todos los `.tf` del directorio: el nombre y el orden de los archivos no cambian el
> resultado.

> 📝 `terraform.tfvars.example` trae `key_name = "XXXXX"`. **Debes reemplazarlo** por el nombre de un
> key pair real de tu cuenta en la misma región; si no, el `apply` falla.

---

## 🧩 La red, recurso por recurso

| # | Recurso | Archivo | Qué aporta |
|---|---------|---------|------------|
| 1 | `aws_vpc` | `network.tf` | Red aislada `10.0.0.0/16`, con DNS habilitado. |
| 2 | `aws_subnet` | `network.tf` | `10.0.1.0/24` en la zona `${var.region}a`. |
| 3 | `aws_internet_gateway` | `network.tf` | La puerta de la VPC hacia internet. |
| 4 | `aws_route_table` | `network.tf` | Regla `0.0.0.0/0` que apunta al internet gateway. |
| 5 | `aws_route_table_association` | `network.tf` | Une la subnet con esa tabla de rutas. |
| 6 | `aws_security_group` | `security.tf` | Firewall: entra 80/tcp, sale todo. |
| 7 | `aws_instance` | `main.tf` | La instancia `t3.micro` con Apache. |

```hcl
resource "aws_subnet" "main_subnet" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "${var.region}a"

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-${var.environment}-subnet"
  })
}
```

Dos detalles que se aprenden aquí:

- **"Pública" no es un atributo de la subnet.** Lo es porque su tabla de rutas manda `0.0.0.0/0` al
  internet gateway **y** la instancia recibe IP pública.
- `merge()` combina el mapa de etiquetas comunes con la etiqueta `Name` propia de cada recurso, sin
  repetir las cinco etiquetas de `locals`.

---

## 💿 El `data` de la AMI

```hcl
data "aws_ami" "amazon_linux_2023_ami" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["al2023-ami-2023*-x86_64"]
  }
}
```

En vez de escribir un `ami-0abc...` fijo (que caduca y cambia por región), la clase **busca** la AMI
más reciente de Amazon Linux 2023 y usa `data.aws_ami...id`.

El concepto de `data` ya se explicó en [`05-data`](../05-data/README.md); aquí solo se aplica. Ojo: si
el filtro no encuentra nada, el plan falla con `Your query returned no results`.

---

## 🔐 Security group

```hcl
resource "aws_security_group" "app_sg" {
  name        = "${var.project_name}-${var.environment}-web-sg"
  description = "Security group para acceso HTTP a la instancia EC2"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
```

| Regla | Permite |
|-------|---------|
| `ingress` 80/tcp desde `0.0.0.0/0` | Que cualquiera abra la web. |
| `egress` todo (`protocol = "-1"`) | Que la instancia salga (por ejemplo, para `dnf`). |

> ⚠️ **No hay regla para el puerto 22.** `key_name` está definido, pero el security group no abre SSH:
> con esta configuración no puedes conectarte por SSH, y es intencional. Para habilitarlo tendrías que
> añadir un `ingress` en 22 (idealmente restringido a tu IP, no a `0.0.0.0/0`).

---

## 💻 La instancia y `user_data`

```hcl
resource "aws_instance" "ec2_instance" {
  ami           = data.aws_ami.amazon_linux_2023_ami.id
  instance_type = "t3.micro"
  count         = 1

  subnet_id                   = aws_subnet.main_subnet.id
  vpc_security_group_ids      = [aws_security_group.app_sg.id]
  associate_public_ip_address = true
  key_name                    = var.key_name

  user_data = <<-EOF
              #!/bin/bash
              dnf update -y
              dnf install -y httpd
              systemctl start httpd
              systemctl enable httpd
              echo "<h1>Servidor Amazon Linux 2023 desplegado por Terraform</h1>" > /var/www/html/index.html
              EOF
}
```

| Pieza | Qué hace |
|-------|----------|
| `associate_public_ip_address = true` | Le da una IP pública **dinámica**: cambia si paras y arrancas la instancia. |
| `root_block_device` | Disco gp3 de 8 GB (el sistema). |
| `user_data` | Script que corre **una vez**, al primer arranque, como `root`. Aquí instala Apache y publica una página. |

`user_data` no es idempotente: corre **una sola vez**, en el primer arranque. Si cambias el script no se
vuelve a ejecutar solo: por defecto Terraform **reinicia** la instancia (stop/start) y el script no
corre de nuevo; con `user_data_replace_on_change = true` la destruye y recrea. Para cambiar la
configuración de una instancia en marcha se usa SSH o un gestor de configuración.

---

## 🧮 `count` y outputs

`count = 1` crea una instancia y `count.index` se usa en el nombre
(`...-web-1`). Los outputs viven en `output.tf`:

| Output | Valor |
|--------|-------|
| `instance_public_ip` | Lista con la IP pública (`aws_instance.ec2_instance.*.public_ip`). |
| `web_url` | `http://` + la primera IP. |
| `vpc_id`, `subnet_id` | IDs de la red, útiles para otros módulos. |

> 📝 La expresión `.*.public_ip` es la **splat clásica**. La forma moderna sería
> `[*].public_ip`; la verás en [`07-modulos`](../07-modulos/README.md). Con `count = 1` ambas dan una
> lista de un elemento, por eso `web_url` usa `[0]`.

---

## 🔬 Orden de creación

Terraform no sigue el orden del archivo: sigue el grafo de dependencias que salen de las referencias.

```mermaid
flowchart LR
    ami["data aws_ami"] --> ec2["aws_instance"]
    vpc["aws_vpc"] --> subnet["aws_subnet"]
    subnet --> ec2
    vpc --> igw["aws_internet_gateway"]
    igw --> rt["aws_route_table"]
    rt --> assoc["aws_route_table_association"]
    subnet --> assoc
    vpc --> sg["aws_security_group"]
    sg --> ec2
```

En la práctica: primero la VPC, después la subnet, el gateway, la tabla de rutas y su asociación; el
security group en paralelo; y al final la instancia, que depende de la subnet, del security group y de
la AMI.

---

## 🚀 Cómo ejecutar la clase

```sh
cd 06-ec2
cp terraform.tfvars.example terraform.tfvars
# edita key_name con un key pair real de us-east-2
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
Plan: 7 to add, 0 to change, 0 to destroy.
...
Apply complete! Resources: 7 added, 0 changed, 0 destroyed.

Outputs:

instance_public_ip = ["54.123.45.67"]
subnet_id          = "subnet-0abc..."
vpc_id             = "vpc-0def..."
web_url            = "http://54.123.45.67"
```

Prueba la web:

```sh
curl "$(terraform output -raw web_url)"
```

> ⏱️ Apache tarda unos segundos en arrancar tras el `apply`. Si el `curl` falla al principio, espera
> y reintenta.

---

## 📊 Variables de la clase

| Variable | Tipo | Default | Para qué |
|----------|------|---------|----------|
| `region` | `string` | `us-east-1` | El `.tfvars` usa `us-east-2`. También define la zona (`${var.region}a`). |
| `org_name` | `string` | `felipecorp` | Etiqueta `Organization`. |
| `project_name` | `string` | `tfcourse` | Prefijo de nombres. |
| `environment` | `string` | `dev` | Prefijo de nombres y etiqueta. |
| `key_name` | `string` | **—** | **Obligatoria**: nombre del key pair para la instancia. |

---

## 💡 Buenas prácticas

- No escribas IDs de AMI a mano: búscalos con un `data` source (como aquí).
- Abre solo los puertos necesarios y restringe el origen cuando puedas (tu IP, un rango, un ALB).
- Etiqueta todo con `merge(local.common_tags, { Name = ... })` para no repetir etiquetas.
- Mantén el `user_data` corto; para configuración compleja usa herramientas dedicadas.
- Con varias instancias, `count` o `for_each`; no dupliques bloques a mano.
- Usa un backend remoto (clase 04) antes de que alguien más toque esta infraestructura.
- `t3.micro` es barata, pero no gratis: destruye al terminar y revisa tu facturación.

---

## 🚨 Errores comunes

| Síntoma | Causa | Solución |
|---------|-------|----------|
| `No value for required variable "key_name"` | No hay `.tfvars` o no define `key_name`. | Crear el `.tfvars` desde el `.example` y completar el valor. |
| `InvalidKeyPair.NotFound: The key pair 'XXXXX' does not exist` | `key_name` es el placeholder o no existe en la región. | Usar el nombre real de un key pair en `us-east-2`. |
| `InvalidParameterValue: Value (us-east-1a) for parameter availabilityZone is invalid` | La zona se arma con `${var.region}a` y no coincide con la región. | Alinear `region` con la zona/credenciales. |
| `Your query returned no results` (data AMI) | El filtro no encuentra AMIs en esa región. | Revisar `region` o el filtro `values`. |
| El `curl` a la URL da timeout | Apache aún no arrancó, la ruta no está bien o falta el puerto 80. | Esperar, revisar la subnet/route table y el security group. |
| `ssh: connect to host ... port 22: Connection timed out` | El security group **no** abre el 22. | Agregar la regla 22 (idealmente solo tu IP). |
| `UnauthorizedOperation` al crear recursos | Faltan permisos IAM. | Revisar `ec2:*` y `iam:*` según la política del curso. |

---

## 🧹 Limpieza

```sh
terraform destroy
```

Terraform destruye en orden inverso a las dependencias (primero la instancia, luego la red):

```
aws_instance.ec2_instance: Destroying... [id=i-0abc...]
aws_route_table_association.a: Destroying...
aws_security_group.app_sg: Destroying...
...
Destroy complete! Resources: 7 destroyed.
```

Comprobación final: `terraform state list` queda vacío, `terraform output` avisa `No outputs found` y
en la consola ya no aparecen ni la instancia ni la VPC.

> ⚠️ El **key pair no lo crea Terraform**, así que no se borra: es tuyo y sigue en la cuenta. La IP
> pública dinámica se libera con la instancia.

---

## ✅ Checklist

- [ ] `terraform validate` responde `Success!`.
- [ ] Entiendo por qué la subnet es pública (ruta + IP pública).
- [ ] `terraform output -raw web_url` abre una página con Apache.
- [ ] Sé que el puerto 22 no está abierto y cómo abrirlo si lo necesito.
- [ ] El `plan` muestra `7 to add` la primera vez.
- [ ] Ejecuté `terraform destroy` y no quedan recursos (ni costos) en AWS.

---

## 🔜 Siguiente clase

En [`07-modulos`](../07-modulos/) esta misma infraestructura se refactoriza en módulos reutilizables
(`networking`, `security`, `compute`): los recursos no cambian, cambia cómo se organizan.
