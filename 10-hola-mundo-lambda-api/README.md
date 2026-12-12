# ⚡ 10-hola-mundo-lambda-api — Dos Lambdas y una API HTTP

> Clase 10 del [Curso Terraform](../README.md). Sigue a [`09-ci-cd`](../09-ci-cd/README.md) en el
> recorrido, pero abre un tema propio: se asume el ciclo `init → plan → apply` y las variables de
> [`01-intro`](../01-intro/README.md), los `outputs` de [`02-outputs`](../02-outputs/README.md), los
> `locals` de [`03-almacenamiento`](../03-almacenamiento/README.md) y los `data` sources de
> [`05-data`](../05-data/README.md).

Hasta ahora Terraform creaba recursos que ya existían como servicio: usuarios, buckets, instancias.
Esta clase da el salto a **cómputo serverless**: el código de una función se empaqueta en un ZIP, se
sube a AWS Lambda y se ejecuta solo cuando alguien llama a una URL.

Para que el contraste se vea, la clase crea **dos funciones** sobre **una sola API Gateway**: `hello`
responde a `GET /hello` con un saludo y `echo` responde a `POST /echo` con el JSON que recibe. La
idea que deberías recordar: **una Lambda es código + rol + paquete; API Gateway le pone la URL y la
ruta**.

---

## 📖 Tabla de contenidos

- [🎯 Objetivos](#-objetivos)
- [🚩 Punto de partida](#-punto-de-partida)
- [🧭 Arquitectura](#-arquitectura)
- [📁 Estructura de archivos](#-estructura-de-archivos)
- [📦 El paquete: archive_file](#-el-paquete-archive_file)
- [🔐 Rol de ejecución vs. permiso de invocación](#-rol-de-ejecución-vs-permiso-de-invocación)
- [🌐 La API compartida y las rutas](#-la-api-compartida-y-las-rutas)
- [🔬 El viaje de una petición](#-el-viaje-de-una-petición)
- [🚀 Cómo ejecutar la clase](#-cómo-ejecutar-la-clase)
- [📤 Probar los endpoints](#-probar-los-endpoints)
- [🔄 Cambiar el código y volver a desplegar](#-cambiar-el-código-y-volver-a-desplegar)
- [📊 Variables de la clase](#-variables-de-la-clase)
- [💡 Buenas prácticas](#-buenas-prácticas)
- [🚨 Errores comunes](#-errores-comunes)
- [🧹 Limpieza](#-limpieza)
- [✅ Checklist](#-checklist)
- [🔜 Siguiente](#-siguiente)

---

## 🎯 Objetivos

| # | Objetivo |
|---|----------|
| 1 | Empaquetar código Python en un ZIP con `archive_file` y entender `source_code_hash`. |
| 2 | Crear una Lambda con su rol de ejecución y permisos de logs. |
| 3 | Exponer dos funciones con una sola API Gateway HTTP API y dos rutas. |
| 4 | Distinguir el **rol** de la Lambda (qué puede hacer) del **permiso** de invocación (quién la llama). |
| 5 | Probar `GET` y `POST`, leer el event payload `2.0` y devolver `200`, `400` o `404`. |

---

## 🚩 Punto de partida

Se asume de las clases anteriores:

- El ciclo `init → plan → apply → destroy` y las variables ([01-intro](../01-intro/README.md)).
- `outputs` y `terraform output` ([02-outputs](../02-outputs/README.md)).
- `locals`, `common_tags` y nombres compuestos ([03-almacenamiento](../03-almacenamiento/README.md)).
- `data` sources ([05-data](../05-data/README.md)).

Lo nuevo de esta clase: **Lambda como cómputo**, el provider `archive` para empaquetar el código y
**API Gateway HTTP API** como front door HTTP.

> ⚠️ Esta clase no reutiliza la infraestructura de `06` ni el CI de `09`. Es un root module
> independiente, con estado local y su propia región (`us-east-2`).

---

## 🧭 Arquitectura

Terraform corre en tu máquina y crea los recursos en AWS. La API Gateway es **una sola** y comparte
stage para las dos rutas; cada ruta invoca una Lambda distinta.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../diagrams/10-lambda-api-arquitectura-dark.png">
  <img alt="Terraform crea una API Gateway HTTP y dos funciones Lambda, hello y echo, en AWS; la API enruta GET /hello a hello y POST /echo a echo" src="../diagrams/10-lambda-api-arquitectura.png" width="890">
</picture>

<sub>Iconos: Terraform (svgl), AWS Architecture Icons, Lucide. Fuente editable: [`diagrams/10-lambda-api-arquitectura.html`](../diagrams/10-lambda-api-arquitectura.html).</sub>

---

## 📁 Estructura de archivos

```
10-hola-mundo-lambda-api/
├── provider.tf               # AWS 6.41.0 + archive ~> 2.8
├── variables.tf              # región, organización, proyecto y entorno
├── locals.tf                 # name_prefix y common_tags
├── main.tf                   # ZIP, roles y las dos funciones Lambda
├── api.tf                    # API compartida, permisos, integraciones, rutas y stage
├── outputs.tf                # lambda_name, invoke_url y echo_url
├── src/
│   ├── hello/
│   │   └── lambda_function.py # GET /hello
│   └── echo/
│       └── lambda_function.py # POST /echo
├── terraform.tfvars.example  # valores de ejemplo (todas las variables tienen default)
├── .terraform.lock.hcl       # versiones y hashes de los providers (se versiona)
├── build/                    # ZIP generados por archive_file (ignorado por git)
└── plan.out                  # plan local (artefacto, no se commitea)
```

| Archivo | ¿Se versiona? | Por qué |
|---------|---------------|---------|
| `*.tf`, `src/**`, `terraform.tfvars.example` | Sí | Es la configuración y el código de la clase |
| `.terraform.lock.hcl` | Sí | Fija las versiones y hashes de los providers |
| `terraform.tfvars` | No | Valores locales; está en `.gitignore` |
| `build/*.zip` | No | Lo genera `archive_file` en cada plan |
| `terraform.tfstate` | No | Estado local; puede contener datos sensibles |
| `plan.out` | No | Artefacto binario; se regenera con `terraform plan` |

---

## 📦 El paquete: archive_file

Lambda no recibe un archivo `.py` suelto: recibe un **ZIP** (paquete de despliegue). Terraform lo
genera con el data source `archive_file` del provider `hashicorp/archive`:

```hcl
data "archive_file" "hello" {
  type        = "zip"
  source_dir  = "${path.module}/src/hello"
  output_path = "${path.module}/build/hello.zip"
  excludes    = ["__pycache__/**", "*.pyc"]
}
```

| Argumento | Qué hace |
|-----------|----------|
| `type` | Formato del paquete; para Lambda con ZIP es `"zip"`. |
| `source_dir` | Carpeta que se comprime. Su contenido queda en la **raíz** del ZIP. |
| `output_path` | Dónde se escribe el ZIP en tu máquina (`build/hello.zip`). |
| `excludes` | Patrones que no entran al ZIP; aquí excluye la caché de Python (`__pycache__/`, `*.pyc`). |

El ZIP se genera **durante el plan**, no en AWS. Por eso `build/` está en `.gitignore`: es un
artefacto local que cambia con el código.

> 🔄 No hace falta crear el ZIP a mano. Cada `terraform plan` vuelve a leer `src/` y reescribe
> `build/hello.zip`. El flujo para cambiar código y redesplegar está en
> [Cambiar el código y volver a desplegar](#-cambiar-el-código-y-volver-a-desplegar).

La función referencia ese ZIP y declara el handler:

```hcl
resource "aws_lambda_function" "hello" {
  function_name    = "${local.name_prefix}-hello"
  role             = aws_iam_role.hello.arn
  runtime          = "python3.13"
  handler          = "lambda_function.lambda_handler"
  filename         = data.archive_file.hello.output_path
  source_code_hash = data.archive_file.hello.output_base64sha256

  memory_size = 128
  timeout     = 5

  depends_on = [aws_iam_role_policy_attachment.hello_logs]

  tags = local.common_tags
}
```

| Argumento | Qué hace |
|-----------|----------|
| `runtime` | Versión de Python que ejecuta AWS. Aquí `python3.13`. |
| `handler` | `archivo.función` dentro del ZIP; `lambda_function.lambda_handler`. |
| `filename` | El ZIP local que Terraform sube al crear la función. |
| `source_code_hash` | Hash del ZIP; si cambia, Terraform actualiza el código. |
| `role` | ARN del rol que le da identidad a la función. |
| `memory_size` / `timeout` | Recursos y límite de ejecución; 128 MB y 5 s bastan para la demo. |

`echo` repite el patrón con `src/echo/` y `build/echo.zip`. Cada función tiene su propio paquete: no
se comparte un ZIP entre funciones.

> 💡 Si cambias `lambda_function.py` y no ves cambios en el plan, revisa que `source_code_hash` siga
> apuntando al `archive_file`. Sin ese argumento, Terraform no detecta código nuevo.

---

## 🔐 Rol de ejecución vs. permiso de invocación

Son dos permisos distintos y confundirlos es el error más común:

| Pregunta | Rol de ejecución | Permiso de invocación |
|----------|------------------|-----------------------|
| ¿Quién es? | La identidad de la Lambda | El permiso sobre la Lambda |
| ¿Para qué? | Que la función pueda escribir logs u otros servicios | Que API Gateway pueda invocarla |
| Se declara con | `aws_iam_role` + `aws_iam_role_policy_attachment` | `aws_lambda_permission` |
| Si falta | La función no puede escribir logs o acceder a AWS | La ruta responde `500 Internal Server Error` |

El rol se crea con una **trust policy** que permite a `lambda.amazonaws.com` asumirlo:

```hcl
data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "hello" {
  name               = "${local.name_prefix}-hello-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
  tags               = local.common_tags
}

resource "aws_iam_role_policy_attachment" "hello_logs" {
  role       = aws_iam_role.hello.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}
```

`AWSLambdaBasicExecutionRole` solo permite escribir en CloudWatch Logs. Cada función tiene su propio
rol (`hello-role` y `echo-role`): si mañana `echo` necesita leer S3, ese permiso no se le da a `hello`
sin motivo.

El permiso de API Gateway es una **resource policy** sobre la función:

```hcl
resource "aws_lambda_permission" "hello_apigw" {
  statement_id  = "AllowInvokeFromHttpApi"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.hello.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.main.execution_arn}/*/*"
}
```

`source_arn` limita el permiso a **esta** API. Sin `aws_lambda_permission`, API Gateway no puede
invocar la función aunque el rol esté perfecto.

---

## 🌐 La API compartida y las rutas

La API es una sola para las dos funciones:

```hcl
resource "aws_apigatewayv2_api" "main" {
  name          = "${local.name_prefix}-api"
  protocol_type = "HTTP"

  cors_configuration {
    allow_origins = ["*"] # demo: en producción, restringir al dominio real
    allow_methods = ["GET", "POST"]
    allow_headers = ["content-type"]
  }

  tags = local.common_tags
}
```

Cada función necesita una **integración** (el puente a Lambda) y una **ruta** (método + path):

```hcl
resource "aws_apigatewayv2_integration" "hello" {
  api_id                 = aws_apigatewayv2_api.main.id
  integration_type       = "AWS_PROXY"
  integration_method     = "POST"
  integration_uri        = aws_lambda_function.hello.invoke_arn
  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_route" "hello" {
  api_id    = aws_apigatewayv2_api.main.id
  route_key = "GET /hello"
  target    = "integrations/${aws_apigatewayv2_integration.hello.id}"
}
```

| Recurso | Qué es | Lo importante |
|---------|--------|---------------|
| `aws_apigatewayv2_api` | La API HTTP | Se comparte entre funciones |
| `aws_apigatewayv2_integration` | Puente ruta → Lambda | `AWS_PROXY` y `invoke_arn`; API Gateway siempre invoca con `POST` |
| `aws_apigatewayv2_route` | Regla de enrutamiento | `GET /hello` y `POST /echo` |
| `aws_apigatewayv2_stage` | Publicación | `$default` + `auto_deploy = true` |

El stage publica la API y espera a que existan las dos rutas:

```hcl
resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.main.id
  name        = "$default"
  auto_deploy = true

  depends_on = [aws_apigatewayv2_route.hello, aws_apigatewayv2_route.echo]

  tags = local.common_tags
}
```

Con `$default`, la URL no lleva prefijo de stage:

```
https://<api-id>.execute-api.us-east-2.amazonaws.com/hello
```

Si el stage se llamara `dev`, la URL sería `.../dev/hello`. `auto_deploy = true` vuelve a publicar
cuando cambia la API; en producción se suele usar un stage nombrado y un despliegue controlado.

Con `payload_format_version = "2.0"`, API Gateway pasa a la Lambda un event con esta forma:

```json
{
  "version": "2.0",
  "routeKey": "GET /hello",
  "rawPath": "/hello",
  "queryStringParameters": { "name": "Felipe" }
}
```

Por eso `hello` lee `event["queryStringParameters"]` y `echo` lee `event["body"]`.

---

## 🔬 El viaje de una petición

```mermaid
sequenceDiagram
    autonumber
    participant Dev as 👩‍💻 Dev
    participant TF as ⚙️ Terraform
    participant API as 🌐 API Gateway
    participant L as λ hello / echo

    Dev->>TF: terraform apply
    TF->>API: crea API, rutas, permisos y stage
    TF->>L: crea las dos funciones
    Dev->>API: GET /hello?name=Felipe
    API->>L: invoca hello (payload 2.0)
    L-->>API: statusCode 200 + body
    API-->>Dev: {"message":"Hola, Felipe"}
    Dev->>API: POST /echo {"name":"Felipe"}
    API->>L: invoca echo (payload 2.0)
    L-->>API: statusCode 200 + body
    API-->>Dev: {"message":"Eco: Felipe"}
```

Puntos clave:

1. Terraform crea la API, las rutas y los permisos; no ejecuta el código de la Lambda.
2. API Gateway recibe la petición HTTP y la convierte en un event `2.0`.
3. La Lambda devuelve `{statusCode, headers, body}`; API Gateway responde al cliente.
4. Si la ruta no existe, responde `404` sin invocar ninguna función.

---

## 🚀 Cómo ejecutar la clase

```sh
cd 10-hola-mundo-lambda-api
terraform init
terraform fmt
terraform validate
terraform plan -out=plan.out
terraform apply plan.out
```

El plan debe crear **14 recursos gestionados** (los `data` sources no cuentan): dos roles, dos attachments, dos funciones, dos permisos, la API,
dos integraciones, dos rutas y el stage.

Al terminar:

```sh
terraform output
```

La salida tiene esta forma (la URL real cambia en cada cuenta):

```
echo_url    = "https://<api-id>.execute-api.us-east-2.amazonaws.com/echo"
invoke_url  = "https://<api-id>.execute-api.us-east-2.amazonaws.com/hello"
lambda_name = "tfcourse-dev-hello"
```

> ⚠️ No escribas la URL a mano: usa `terraform output -raw` para que apunte a tu API.

Al terminar la práctica:

```sh
terraform destroy
```

---

## 📤 Probar los endpoints

```sh
curl "$(terraform output -raw invoke_url)"
curl "$(terraform output -raw invoke_url)?name=Felipe"

curl -X POST "$(terraform output -raw echo_url)" \
  -H "Content-Type: application/json" \
  -d '{"name":"Felipe"}'

curl -i -X POST "$(terraform output -raw echo_url)" \
  -H "Content-Type: application/json" \
  -d 'no-es-json'
```

Resultados esperados:

| Petición | Respuesta |
|----------|-----------|
| `GET /hello` | `200` + `{"message": "Hola, mundo"}` |
| `GET /hello?name=Felipe` | `200` + `{"message": "Hola, Felipe"}` |
| `POST /echo` con `{"name":"Felipe"}` | `200` + `{"message": "Eco: Felipe"}` |
| `POST /echo` con `{}` | `200` + `{"message": "Eco: anónimo"}` |
| `POST /echo` con texto inválido | `400` + `{"error": "JSON inválido"}` |

> 💡 Los handlers usan `json.dumps(..., ensure_ascii=False)`; sin eso, los acentos saldrían
> escapados (`an\u00f3nimo`) en el body.

| Método | Body | Se lee con |
|--------|------|------------|
| `GET` | Sin body; datos en la URL | `event["queryStringParameters"]` |
| `POST` | JSON en el body | `event["body"]` (string que hay que parsear) |

---

## 🔄 Cambiar el código y volver a desplegar

`archive_file` es un data source: el ZIP se reconstruye en cada `terraform plan`, no con un `zip`
manual. El flujo para cambiar una función es:

```sh
# 1. edita src/hello/lambda_function.py (o src/echo/lambda_function.py)

# 2. regenera el ZIP y el plan
terraform plan -out=plan.out

# 3. confirma que el hash cambió
terraform show -no-color plan.out | grep source_code_hash

# 4. sube el código nuevo
terraform apply plan.out

# 5. prueba
curl "$(terraform output -raw invoke_url)"
```

Si editas el código **después** de generar `plan.out`, el plan guardado sigue apuntando al ZIP viejo:
vuelve a ejecutar `terraform plan -out=plan.out`.

Para inspeccionar el ZIP:

```sh
unzip -l build/hello.zip
```

Para probar el handler sin AWS:

```sh
cd src/hello
python3 - <<'PY'
from lambda_function import lambda_handler
print(lambda_handler({"queryStringParameters": {"name": "Felipe"}}, None))
PY
cd ../..
```

`echo` se prueba igual, desde `src/echo`, con `{"body": '{"name":"Felipe"}'}`.

> ⚠️ No borres `build/` entre el `plan` y el `apply`: `archive_file` construye el ZIP durante el
> plan y el apply necesita ese archivo. Si haces plan y apply en máquinas distintas (por ejemplo, un
> CI en varias fases), tendrías que persistir el ZIP o usar el recurso `archive_file` en vez del data
> source.

Un `zip -r` manual solo sirve para depurar: el siguiente `plan` lo sobrescribe porque `archive_file`
es la fuente de verdad. Las pruebas locales crean `__pycache__/`, pero `excludes` lo deja fuera del
ZIP y `.gitignore` lo ignora.

---

## 📊 Variables de la clase

| Variable | Tipo | Default | Para qué |
|----------|------|---------|----------|
| `region` | `string` | `us-east-2` | Región de AWS donde se crea todo |
| `org_name` | `string` | `felipecorp` | Etiqueta `Organization` |
| `project_name` | `string` | `tfcourse` | Prefijo de nombres y etiqueta `Project` |
| `environment` | `string` | `dev` | Prefijo de nombres y etiqueta `Environment` |

Todas tienen default: `terraform.tfvars` es opcional. `local.name_prefix` se calcula como
`"${var.project_name}-${var.environment}"`, así que los nombres quedan `tfcourse-dev-hello`,
`tfcourse-dev-echo`, `tfcourse-dev-api`, etc.

---

## 💡 Buenas prácticas

- **Un ZIP por función y un rol por función** — aísla el paquete y los permisos; el least privilege
  empieza por no compartir el rol entre funciones con responsabilidades distintas.
- **Siempre `source_code_hash`** — sin él, Terraform no sabe que el código cambió y AWS sigue
  ejecutando la versión anterior.
- **No versionar `build/`** — el ZIP se regenera; commitearlo solo añade binarios y conflictos.
- **`$default` + `auto_deploy` es para la demo** — en producción conviene un stage nombrado, un
  despliegue controlado y aliases para poder volver atrás.
- **Restringe CORS y añade autenticación antes de publicar** — el endpoint de la clase es público y
  sin auth; en producción se usa un authorizer, throttling y WAF.
- **No pongas secretos en el handler ni en variables de entorno** — usa Secrets Manager o SSM
  Parameter Store y permisos acotados en el rol.

---

## 🚨 Errores comunes

| Síntoma | Causa | Solución |
|---------|-------|----------|
| `500 Internal Server Error` al llamar la ruta | Falta `aws_lambda_permission` o el `source_arn` no cubre la API | Revisar el permiso con `principal = "apigateway.amazonaws.com"` |
| `502 Bad Gateway` | El handler no devuelve `statusCode` o `body` no es string | Devolver `{statusCode, headers, body}` con `body` serializado |
| `404 Not Found` | La ruta no coincide con el método o el path | Revisar `route_key` (`GET /hello` vs `POST /echo`) |
| `Unable to import module 'lambda_function': No module named 'lambda_function'` | El ZIP no contiene `lambda_function.py` en la raíz o el handler no coincide | `unzip -l build/hello.zip` y revisar `handler` |
| `The role defined for the function cannot be assumed by Lambda` | Falta la trust policy o el `principal` no es `lambda.amazonaws.com` | Revisar `aws_iam_policy_document.lambda_assume_role` |
| Error de CORS en el navegador | `allow_methods` o `allow_headers` no incluyen lo que usa el frontend | Ajustar `cors_configuration` en `aws_apigatewayv2_api.main` |
| Cambio el código y no se despliega | Falta `source_code_hash` o el plan es viejo | Regenerar el plan y revisar `source_code_hash` |
| La URL sale con `//hello` o `//echo` | `invoke_url` del stage termina en `/` y se concatena otro `/` | Usar `trimsuffix(aws_apigatewayv2_stage.default.invoke_url, "/")` |

---

## 🧹 Limpieza

```sh
terraform destroy
```

`destroy` elimina las dos funciones, sus roles y attachments, los permisos, la API, las integraciones,
las rutas y el stage. No elimina:

- Los **log groups** que Lambda creó en el primer invoke (`/aws/lambda/tfcourse-dev-hello` y
  `/aws/lambda/tfcourse-dev-echo`). Bórralos a mano si quieres dejar la cuenta limpia:

```sh
aws logs delete-log-group --log-group-name /aws/lambda/tfcourse-dev-hello
aws logs delete-log-group --log-group-name /aws/lambda/tfcourse-dev-echo
```

- Los ZIP de `build/` en tu máquina. Están ignorados por git; puedes borrarlos con `rm -rf build`.
- El `terraform.tfstate` vacío y `plan.out`, que son archivos locales.

Comprobación final:

```sh
terraform state list | grep '^aws_' || echo "sin recursos gestionados"
```

No deben quedar recursos gestionados (`aws_*`); los `data` sources pueden seguir en el state hasta
la siguiente lectura. También puedes verificar en AWS con `aws lambda list-functions` y
`aws apigatewayv2 get-apis`.

---

## ✅ Checklist

- [ ] `terraform validate` pasa dentro de la clase.
- [ ] `terraform plan` muestra 14 recursos gestionados por crear.
- [ ] `GET /hello` responde `200` con el saludo.
- [ ] `POST /echo` responde `200` con el eco y `400` con JSON inválido.
- [ ] Una ruta inexistente responde `404`.
- [ ] `build/` y `terraform.tfvars` no se versionan.
- [ ] `terraform destroy` ejecutado y sin recursos `aws_*` en el state.

---

## 🔜 Siguiente

No hay una clase 11 en el repositorio todavía. La evolución natural de esta clase es añadir
**autenticación** (JWT con Cognito o un authorizer Lambda), un **dominio propio** con ACM, o una
función que lea datos de S3 o DynamoDB para convertir el eco en una API real.

También puedes llevar esta carpeta al pipeline de [`09-ci-cd`](../09-ci-cd/README.md): el workflow
actual solo se dispara con cambios en `09-ci-cd/**`, así que habría que ampliar `paths` y añadir el
`working-directory` de esta clase.
