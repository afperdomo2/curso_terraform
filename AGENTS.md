# AGENTS.md

Repositorio del curso de Terraform (la documentación y los commits están en español; mantén en
español la documentación y los comentarios nuevos).

## Estructura del repositorio

- No es un único proyecto de Terraform. Cada directorio numerado (`01-intro` … `10-hola-mundo-lambda-api`) es un
  root module independiente con su propio estado/backend. No existe un módulo raíz: entra siempre
  con `cd` al directorio de la clase antes de ejecutar `terraform`.
- `07-modulos` es la única clase con módulos hijos: `07-modulos/modules/{networking,security,compute}`.
  Su `main.tf` raíz solo conecta los módulos; `locals.tf` define `name_prefix` y `common_tags`.
- `opencode.json` arranca el servidor MCP de Terraform vía Docker con `TFE_ADDRESS`/`TFE_TOKEN`;
  es para HCP Terraform. El trabajo local con AWS usa el CLI `terraform` normal (v1.17 instalado).

## Comandos

Ejecutar dentro del directorio de cada clase:

```sh
terraform init
terraform fmt -recursive      # En CI se usa: terraform fmt --check
terraform validate
terraform plan -out=plan.out
terraform apply plan.out
```

- Las credenciales de AWS vienen del entorno; ninguna está configurada en el repositorio.
- El `terraform.tfvars` local está en `.gitignore`. Copia `terraform.tfvars.example` → `terraform.tfvars`
  en `01-intro`, `03-almacenamiento`, `04-estado-remoto`, `05-data`, `06-ec2` y `07-modulos`.
  `09-ci-cd` incluye un `.example` opcional: sus variables tienen default.
  `06-ec2`/`07-modulos` requieren el nombre de un key pair EC2 existente (`key_name`). En
  `04-estado-remoto`, el `.tfvars` solo define la región del provider; la región y el bucket del estado
  van en `backend.config` (también ignorado) para `-backend-config`.
- No hay suite de tests ni otros linters: la verificación es `terraform fmt --check` +
  `terraform validate`.

## Trampas y detalles

- Los archivos `plan.out` son artefactos generados e **ignorados por git** (`plan.out` está en
  `.gitignore`). No los versiones: son binarios, no portables entre versiones de Terraform y
  contienen un snapshot del estado (incluido el account ID). El CI genera el suyo en cada run.
- Los archivos `.terraform.lock.hcl` están versionados. El provider está fijado exactamente en
  `6.41.0` en todas partes excepto `07-modulos` (`~> 6.41`, `required_version >= 1.8.0`). No subas
  versiones a la ligera.
- `04-estado-remoto` y `09-ci-cd` declaran un backend S3 con `bucket`/`region` vacíos, así que un
  `terraform init` sin más falla. Pasa `-backend-config="bucket=..." -backend-config="region=..."`;
  el CI rellena el bucket desde el secret `S3_BUCKET_NAME`. Los backends usan `use_lockfile = true`,
  no DynamoDB.
- El CI (`.github/workflows/terraform-ci-cd.yml`) solo se dispara con cambios en `09-ci-cd/**`: los
  PR ejecutan plan, pero los push a `main` ejecutan `terraform apply plan.out` contra AWS real. El
  README describe solo plan; el workflow aplica. Trata los cambios en `09-ci-cd` sobre `main` como
  despliegues.
- Algunas clases dependen de recursos AWS preexistentes con nombres hardcodeados: `08-import` importa
  el bucket `afperdomocorp-curso-terraform-import` y le habilita el versionado; `04-estado-remoto` y
  `09-ci-cd` necesitan un bucket de estado existente.
- `05-data` lee la policy administrada `IAMReadOnlyAccess` (existe en toda cuenta), así que no requiere
  recursos previos. El plan Free de AWS no permite crear grupos IAM (`iam:CreateGroup` está denegado
  por la SCP del plan); por eso la clase usa una policy y no un grupo.

## Diagramas

Los diagramas de arquitectura se guardan en `diagrams/` **en la raíz**, no dentro de las clases: una
clase es un root module de Terraform y un PNG no es infraestructura. Así el mismo archivo se reutiliza
en el README, una presentación o material de apoyo sin duplicarlo. Detalle y convenciones completas en
[`diagrams/README.md`](diagrams/README.md).

| Tipo de diagrama | Herramienta | Dónde vive |
| ------------------ | ------------- | ------------ |
| **Arquitectura / topología** (el diagrama principal de una clase) | skill `stack-diagram`: logos oficiales de Terraform, AWS, etc. sobre tiles, grupos estilo cloud-vendor | `diagrams/<clase>-<slug>.html` (fuente) + `.png` y `-dark.png` (render claro/oscuro) |
| Flujos, secuencias, decisiones, grafos de dependencias | **Mermaid** en línea | bloque ` ```mermaid ` dentro del README de la clase |
| Explicación de relaciones (contención, jerarquía, proceso) | skill `diagram-design` | `diagrams/<clase>-<slug>.html` + PNG claro/oscuro, embebido en el README |

- **Por qué esa división**: los logos reales solo los da `stack-diagram`; los flujos se benefician de
  ser texto (se revisan en el diff y GitHub los renderiza sin binarios); `diagram-design` aporta la
  lectura editorial cuando hay que explicar jerarquía o contención que una topología no muestra.
- **Nombres**: `<clase>-<slug>` en minúsculas (`01-intro-arquitectura.png`).
- **Idioma**: etiquetas en español; el HTML del diagrama usa `lang="es"`.
- **En el README**: la imagen se referencia como `../diagrams/<archivo>.png` con `<picture>` para el
  tema oscuro, y debajo va el crédito de iconos (Terraform/svgl, AWS Architecture Icons, Lucide) más
  el enlace a la fuente `.html`.
- **No versionar**: los SVG de iconos descargados. Solo se versiona el HTML compilado (iconos y
  fuentes embebidos como data URI) y sus PNG.
- Los diagramas no se regeneran en CI: son assets estáticos. Al cambiarlos, renderiza el `.canvas` a
  escala 2 y revisa que ninguna flecha cruce texto y que todos los iconos se vean en ambos temas.

## Documentación de clases

Cada clase documentada lleva un `README.md` en su directorio y se escribe con la skill del repositorio
[`curso-readme`](.opencode/skills/curso-readme/SKILL.md) (se descubre sola desde `.opencode/skills/`).
Reglas que resume esa skill:

- **Una clase = un concepto nuevo.** Lo ya explicado se enlaza, no se repite. Qué se asume se hace
  explícito con la tabla "Qué cambia respecto a la clase anterior" (si la clase es una variación de
  la anterior) o con un bloque "Punto de partida" (si abre un tema propio).
- La arquitectura se documenta con `stack-diagram` en `diagrams/` y los flujos con Mermaid en línea.
- Todo dato (defaults, nombres, salidas, errores) se verifica contra el código o ejecutando; no se
  inventan salidas de consola.
- Antes de terminar: `python3 .opencode/skills/curso-readme/scripts/check_readme.py <README.md>`,
  parseo de los bloques Mermaid y revisión visual del PNG claro/oscuro.
- Al añadir una clase documentada se actualizan la tabla del `README.md` raíz (icono 📄),
  [`diagrams/README.md`](diagrams/README.md) y
  [`references/class-map.md`](.opencode/skills/curso-readme/references/class-map.md).

## Planes y resúmenes de cambios

### Cuánto detalle

- **Cambio pequeño** (1-2 archivos, sin UI, datos ni flujo nuevo): resumen de 3 líneas, sin diagramas.
- **Cambio mediano o grande** (UI nueva, flujo nuevo, cambios en datos o API, 3+ archivos): presenta un plan antes de escribir código y espera mi aprobación.

### Formato del plan

Incluye solo las secciones que apliquen al cambio:

1. **Objetivo**: qué se logra, en 2 líneas.
2. **Interfaz** (si hay UI web, móvil o de escritorio): wireframe ASCII del antes y del después, y los estados relevantes (cargando, vacío, error).
3. **Flujo**: diagrama ASCII del recorrido de punta a punta, según la arquitectura del proyecto (por ejemplo: pantalla → estado → servicio → API → lógica → base de datos; o evento → proceso → resultado).
4. **Datos y contratos**: esquema de datos antes/después; endpoints o interfaces nuevas con entrada y salida.
5. **Archivos**: tabla `archivo | qué cambia | por qué`. Explica el efecto del cambio, no solo el nombre del archivo.
6. **Decisiones y riesgos**: si hay dos o más formas razonables, preséntalas con pros y contras y espera mi decisión. Señala qué podría romperse.
7. **Verificación**: cómo comprobar que funciona (pruebas, pasos manuales).

### Reglas para los diagramas

- Usa ASCII (máximo 80 columnas). No uses Mermaid en la terminal.
- Marca `[NUEVO]` lo que se agrega y `[CAMBIA]` lo que se modifica; lo demás es existente.
- Un diagrama por idea; no dibujes lo que no cambia ni lo que es obvio.
- Si el plan es grande, guárdalo también en `docs/plans/<nombre>.md` con diagramas Mermaid y dime la ruta.

### Al terminar

Resume lo hecho con un diagrama del flujo resultante, qué cambió en la UI o en los datos, las diferencias respecto al plan y lo que falta por verificar.
