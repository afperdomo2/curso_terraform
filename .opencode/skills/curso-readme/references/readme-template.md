# Plantilla del README de una clase

Copia este esqueleto y reemplaza `<...>`. Borra las secciones que no apliquen (por ejemplo, si la
arquitectura no cambió) y **no dejes notas de borrador** en el archivo final.

````markdown
# <emoji> <NN-clase> — <concepto que se aprende>

> Clase <NN> del [Curso Terraform](../README.md). Continúa a [`<clase anterior>`](../<clase-anterior>/README.md):
> se asume que ya sabes <lo que se da por sabido>.

<Problema que resuelve la clase, en 2–3 párrafos. Sin tutorial y sin repetir la clase anterior.>

Dicho corto: <la frase que el alumno debería recordar>.

---

## 📖 Tabla de contenidos

- [🎯 Objetivos](#-objetivos)
- [🚩 Punto de partida](#-punto-de-partida)
  <!-- Si la clase es una variación de la anterior, usa en su lugar:
       - [🔁 Qué cambia respecto a <anterior>](#-qué-cambia-respecto-a-<anterior>) -->
- [🧭 Arquitectura](#-arquitectura)
- [📁 Estructura de archivos](#-estructura-de-archivos)
- [🧩 <archivo o concepto> explicado](#-<ancla>)
- [🔬 <flujo>](#-<ancla>)
- [🚀 Cómo ejecutar la clase](#-cómo-ejecutar-la-clase)
- [📤 <uso de lo nuevo>](#-<ancla>)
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
| 1 | <medible> |
| 2 | <medible> |

---

<!--
SECCIÓN CONDICIONAL: elige UNA forma y borra la otra.

A) Tabla comparativa: la clase es una variación del mismo esqueleto (como 01 → 02).

## 🔁 Qué cambia respecto a <anterior>

| Aspecto | `<anterior>` | `<esta clase>` |
|---------|--------------|----------------|
| <recurso/archivo/comando> | <...> | <...> |

> ⚠️ <Lo que el alumno podría asumir mal: que el recurso se reutiliza, que el estado se comparte, etc.>

B) Bloque corto: la clase abre un tema propio (como 04, 05 o 06).
-->

## 🚩 Punto de partida

Se asume de las clases anteriores:

- <concepto> ([clase NN](../NN-<clase>/README.md)).
- <concepto> (<clase NN>); aquí no se repite, solo <qué cambia>.

Lo nuevo de esta clase: **<concepto>**.

> ⚠️ <Aclaración que evita una suposición falsa: el estado es independiente, el recurso no se reutiliza, etc.>

---

## 🧭 Arquitectura

<Si la arquitectura es la misma que la clase anterior, dilo y evita el diagrama duplicado.>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../diagrams/<clase>-<slug>-dark.png">
  <img alt="<descripción real de lo que se ve>" src="../diagrams/<clase>-<slug>.png" width="890">
</picture>

<sub>Iconos: Terraform (svgl), AWS Architecture Icons, Lucide. Fuente editable: [`diagrams/<clase>-<slug>.html`](../diagrams/<clase>-<slug>.html).</sub>

---

## 📁 Estructura de archivos

```
<NN-clase>/
├── main.tf              # <qué define>
├── variables.tf         # <...>
├── <archivo nuevo>.tf   # ⬅ archivo nuevo
└── ...
```

<Tabla de qué se versiona y qué no, si la clase lo amerita.>

---

## 🧩 <Concepto> explicado

```hcl
<el código real, sin inventar>
```

| Argumento / pieza | Qué hace |
|-------------------|----------|
| `<x>` | <...> |

> <Nota que aporte: alternativa, límite, convención.>

---

## 🔬 <El flujo / el viaje de ...>

```mermaid
sequenceDiagram
    autonumber
    participant Dev as 👩‍💻 Dev
    participant TF as ⚙️ Terraform
    participant AWS as ☁️ AWS

    Dev->>TF: <comando>
    TF->>AWS: <llamada>
    AWS-->>TF: <respuesta>
```

Puntos clave: <3–4 items numerados, no párrafos>.

---

## 🚀 Cómo ejecutar la clase

```sh
cd <NN-clase>
terraform init
terraform fmt
terraform validate
terraform plan -out plan.out
terraform apply plan.out

# al terminar la práctica
terraform destroy
```

<Salida esperada real y solo lo relevante. Si hay variables sin default, indica el tfvars.>

---

## 📤 <Uso de lo nuevo>

```sh
<comandos de la clase>
```

| Forma | Cuándo usarla |
|-------|---------------|
| `<x>` | <...> |

---

## 📊 Variables de la clase

| Variable | Tipo | Default | Para qué |
|----------|------|---------|----------|
| `<x>` | `string` | `<...>` | <...> |

---

## 💡 Buenas prácticas

- <práctica> — <porqué>.
- <práctica> — <porqué>.

---

## 🚨 Errores comunes

| Síntoma | Causa | Solución |
|---------|-------|----------|
| `<mensaje real>` | <...> | <...> |

---

## 🧹 Limpieza

```sh
terraform destroy
```

<Qué borra exactamente. Si el recurso puede tener datos (S3, RDS, volúmenes), dilo: objetos,
versiones, etc.>

```
<salida esperada del destroy>
```

Comprobación final: `terraform state list` queda vacío y <verificación externa: la consola, `aws s3 ls`,
`aws iam get-user`…>.

---

## ✅ Checklist

- [ ] <verificable>.
- [ ] `terraform destroy` ejecutado y estado limpio.

---

## 🔜 Siguiente clase

En [`<siguiente>`](../<siguiente>/) <qué se aprende y qué se reutiliza>.
````

## Recordatorios al usar la plantilla

- El ancla de un título se genera con el texto en minúsculas, sin emoji ni puntuación, con guiones
  por espacios (`## 🎯 Objetivos` → `#-objetivos`). Verifica con `scripts/check_readme.py`.
- `<ancla>` no se rellena a mano: escribe el título y copia el ancla que reporta el script.
- Los enlaces a clases que aún no tienen README apuntan al directorio (`../06-ec2/`).
- Las tablas con una columna vacía al inicio (comparativas `| | A | B |`) son válidas en GitHub.
