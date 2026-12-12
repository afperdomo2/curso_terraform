# 📐 Diagramas del curso

Diagramas de arquitectura de las clases. Viven en la raíz del repositorio y **no** dentro de los
directorios de clase: cada clase es un root module de Terraform y el diagrama no es infraestructura.
Así un mismo archivo sirve al README, a una presentación o a material de apoyo sin duplicarlo.

| Archivo | Clase | Qué muestra |
|---------|-------|-------------|
| `01-intro-arquitectura.*` | [`01-intro`](../01-intro/README.md) | Terraform CLI + `terraform.tfstate` local → usuario AWS IAM |
| `02-outputs-arquitectura.*` | [`02-outputs`](../02-outputs/README.md) | Lo anterior + `terraform output` leyendo `user_name` y `user_arn` del estado |
| `03-almacenamiento-arquitectura.*` | [`03-almacenamiento`](../03-almacenamiento/README.md) | Terraform CLI + estado local → bucket Amazon S3 (`local.common_tags`) |
| `05-data-arquitectura.*` | [`05-data`](../05-data/README.md) | `data` source leyendo la policy `IAMReadOnlyAccess` + usuario nuevo y su attachment |
| `06-ec2-arquitectura.*` | [`06-ec2`](../06-ec2/README.md) | Internet → internet gateway → subnet pública → instancia EC2 con Apache |
| `06-ec2-relaciones.*` | [`06-ec2`](../06-ec2/README.md) | Contención: VPC > subnet > security group > EC2, con el flujo HTTP (skill `diagram-design`) |
| `07-modulos-arquitectura.*` | [`07-modulos`](../07-modulos/README.md) | Tres módulos (`networking`, `security`, `compute`) y los outputs que se pasan como inputs |
| `08-import-arquitectura.*` | [`08-import`](../08-import/README.md) | Bucket S3 importado (punteado) + versionado habilitado |
| `09-ci-cd-arquitectura.*` | [`09-ci-cd`](../09-ci-cd/README.md) | GitHub Actions → Terraform → AWS (bucket + `index.html`), con el estado en S3 |
| `09-ci-cd-flujo.*` | [`09-ci-cd`](../09-ci-cd/README.md) | Flowchart: PR = solo plan; push a `main` = plan + apply (bucket + `index.html`) |
| `10-lambda-api-arquitectura.*` | [`10-hola-mundo-lambda-api`](../10-hola-mundo-lambda-api/README.md) | Terraform → API Gateway HTTP API → dos funciones Lambda (`hello` y `echo`) |

## Formato de cada diagrama

Cada diagrama se versiona en tres piezas:

| Archivo | Rol |
|---------|-----|
| `<clase>-<slug>.html` | **Fuente** autocontenida: SVG inline, fuentes e iconos embebidos como data URI. Se abre en cualquier navegador y funciona offline. |
| `<clase>-<slug>.png` | Render claro a escala 2, para el README. |
| `<clase>-<slug>-dark.png` | Render oscuro, usado con `prefers-color-scheme` en GitHub. |

Los iconos descargados **no** se versionan: solo quedan embebidos dentro del HTML.

## Cómo se generan

Se generan con la skill `stack-diagram` (logos oficiales, estilo de diagrama de arquitectura):

1. Descargar los iconos a un directorio temporal:
   `python3 scripts/fetch_icons.py /tmp/icons terraform "aws:aws/AWS-Cloud-logo" "iam:aws/iam"`
2. Armar el borrador desde `assets/template.html` y compilarlo con los iconos y fuentes del skill:
   `python3 scripts/build.py borrador.html /tmp/icons out.html --fonts assets/fonts`
3. Renderizar el nodo `.canvas` con un Chromium headless a escala 2, en tema claro y oscuro.
4. Copiar el HTML y los dos PNG aquí con el nombre `<clase>-<slug>`.

No se regeneran en CI: son assets estáticos y los cambios se revisan a ojo (que ninguna flecha
cruce texto y que todos los iconos se vean en ambos temas).

## Convenciones

- Nombre `<clase>-<slug>` (`01-intro-arquitectura`), en minúsculas y con guiones.
- Etiquetas en español (`lang="es"` en el HTML del diagrama).
- En el README de la clase, la imagen se referencia como `../diagrams/<archivo>.png` y debajo va
  una línea con el crédito de los iconos y el enlace a la fuente `.html`.
- **Flujos, secuencias, decisiones y grafos de dependencias** no van aquí: se escriben como
  Mermaid en línea en el README de la clase.
