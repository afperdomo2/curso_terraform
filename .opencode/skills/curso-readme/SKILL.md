---
name: Curso README
description: Documentar una clase del curso Terraform en su README.md siguiendo el patrón de 01-intro y 02-outputs (qué se enseña, qué se asume de clases anteriores, diagramas stack-diagram + Mermaid, tablas de variables/errores y actualización de la navegación). Úsala cuando pidan "documentar la clase N", "crear/mejorar el README de 0X-…" o continuar el curso.
---

# Curso README — documentar una clase

Esta skill produce el `README.md` de **una** clase de este repositorio y deja el resto de la
navegación coherente. Las clases de referencia (ya escritas con este patrón) son
[`01-intro/README.md`](../../../01-intro/README.md), [`02-outputs/README.md`](../../../02-outputs/README.md)
y [`03-almacenamiento/README.md`](../../../03-almacenamiento/README.md): lee al menos una antes de
escribir una clase nueva y cópiales el tono y la estructura.

## Principio rector

**Una clase = un concepto nuevo.**

El alumno ya sabe lo de las clases anteriores. Repetirlo gasta su atención y hace que el curso
parezca eterno. Por cada sección pregúntate: *¿esto se explicó antes?* Si sí:

- se resume en una línea y se **enlaza** a la clase donde se explicó, o
- se omite y se da por sabido.

Según el caso, hazlo explícito con una tabla comparativa (si la clase es una variación de la
anterior) o con un bloque corto de **"Punto de partida: se asume / es nuevo"** (si abre un tema
propio). El criterio está en [§ Cuándo usar tabla y cuándo un bloque](#cuándo-usar-tabla-y-cuándo-un-bloque).

## Workflow

1. **Reunir contexto.** Lee los `.tf` de la clase, el README de la clase anterior, el
   [class-map](references/class-map.md), el [`AGENTS.md`](../../../AGENTS.md) del repo y el
   `README.md` raíz. No consultes la clase anterior entera: basta su tabla de contenidos y la
   sección donde resuma qué asume.
2. **Detectar el concepto nuevo.** Escribe en una frase qué se aprende en la clase y qué se asume.
   Si no encuentras un concepto nuevo, probablemente la clase es un refactor: nómbralo así.
3. **Verificar los hechos.** Los valores (defaults, nombres de recursos, versión del provider) salen
   del código; las salidas de comandos se comprueban ejecutando (`terraform init/validate`,
   `terraform output`, `terraform show`). **Nunca inventes una salida de consola.** Si un comando
   no se puede ejecutar, dilo en el README en vez de inventar el resultado.
4. **Diagramas.** Arquitectura → skill `stack-diagram`, en `diagrams/` de la raíz (no dentro de la
   clase). Flujos/secuencias/dependencias → Mermaid en línea. Detalle en
   [§ Diagramas](#diagramas).
5. **Escribir** el README con [references/readme-template.md](references/readme-template.md).
6. **Verificar**: `python3 scripts/check_readme.py <README.md>`, parsear los bloques Mermaid y mirar
   el PNG del diagrama en claro y oscuro.
7. **Actualizar la navegación**: tabla de clases del `README.md` raíz (link al README + icono 📄),
   índice de [`diagrams/README.md`](../../../diagrams/README.md) y
   [references/class-map.md](references/class-map.md).

## Estructura del README

El orden de [`02-outputs/README.md`](../../../02-outputs/README.md) es el canónico. Como resumen:

| Sección | Qué lleva |
|---------|-----------|
| Título `# <emoji> <clase> — <concepto>` | Emoji + nombre de carpeta + qué se aprende. |
| Cita inicial | Clase N del curso, a qué clase continúa y qué se asume. |
| Intro (2 párrafos) | El problema que resuelve la clase, sin tutorial. |
| Tabla de contenidos | Enlaces a todas las secciones. |
| Objetivos | Tabla numerada, 3–5 objetivos medibles. |
| Punto de partida / Qué cambia | **Condicional**: tabla comparativa si la clase es una variación de la anterior; bloque corto "se asume / es nuevo" si abre un tema propio (ver abajo). |
| Arquitectura | Imagen `stack-diagram` con `<picture>` claro/oscuro + créditos. |
| Estructura de archivos | Árbol comentado y filas que explican qué se versiona y qué no. |
| El concepto nuevo | Explicación + el bloque de código real, comentado. |
| Flujo | Diagrama Mermaid (secuencia, flujo o grafo) y 3–4 puntos clave. |
| Cómo ejecutar | Comandos mínimos + salida esperada real. |
| Usar / consumir lo nuevo | Comandos o patrones de uso. |
| Variables | Tabla con tipo y default. |
| Buenas prácticas | 4–6 bullets, cada uno con su porqué. |
| Errores comunes | Tabla síntoma / causa / solución, con mensajes reales. |
| Limpieza | Qué borra y cómo comprobarlo. `terraform destroy` va como último paso de "Cómo ejecutar" **salvo que falle a propósito** (p. ej. `prevent_destroy`): en ese caso solo va aquí y el flujo enlaza a esta sección. |
| Checklist | Casillas verificables al terminar. |
| Siguiente clase | Qué viene y qué se reutiliza. |

### Cuándo usar tabla y cuándo un bloque

La sección nació en `02-outputs` porque `01-intro` y `02-outputs` son casi el mismo archivo con un
`outputs.tf` extra: ahí una tabla fila a fila evita que el alumno se pregunte qué cambió. **No la
repitas por inercia** en todas las clases.

- **Tabla comparativa** (`Qué cambia respecto a X`, dos columnas): úsala cuando la clase es una
  **variación del mismo esqueleto** (mismo provider, mismos archivos, un recurso o una técnica
  distinta) y el alumno podría confundir qué se reutiliza. Ejemplos: `02` (agrega outputs), `07`
  (refactor a módulos), `08` (importa un recurso existente).
- **Bloque corto** (`Punto de partida`): úsalo cuando la clase **abre un tema propio** que no se
  parece a la anterior (backend remoto, `data` sources, VPC/EC2, CI/CD). Tres a seis bullets: qué se
  asume (con enlace a la clase donde se explicó) y qué es nuevo aquí. Una tabla con todas las filas
  cambiadas no compara nada, solo adelanta el índice.
- **Ninguna de las dos**: si la clase no continúa a otra (la primera), no hay nada que comparar.

Regla práctica: si más de la mitad de las filas de la tabla dirían "igual" o "no aplica", la tabla
sobra y el bloque corto comunica mejor.

## Reglas de contenido

- **Idioma**: español, tono directo y en segunda persona (lo que ya hace el curso).
- **No dupliques teoría**: `init`/`plan`/`apply` se muestran una vez (en `01-intro`) y luego solo
  aparecen como secuencia corta.
- **Lo que no se repite se enlaza**: enlaces relativos entre clases, nunca copiar secciones.
- **Veracidad**: mensajes de error, salidas y nombres de recursos copiados de la realidad. Si algo
  depende de la cuenta de AWS, usa un ejemplo genérico (`arn:aws:iam::123456789012:...`).
- **Tablas antes que párrafos** para defaults, comparaciones y errores.
- **Un solo foco**: si la clase tiene dos ideas fuertes, elige la principal y trata la otra como
  consecuencia; si de verdad son dos clases, dilo en el README.
- **Advertencias con criterio**: solo las que evitan un costo, una pérdida de datos o un error real
  (p. ej. `force_destroy`, `sensitive`, `apply` desde CI).
- **Sin datos sensibles ni de la cuenta**: ni IDs reales, ni buckets personales, ni correos.
- **Emojis en títulos sin selector de variación (VS16)**: no uses `▶️ ⚠️ ➡️ 🗺️ 🕸️ 🏷️` en headings.
  GitHub conserva el carácter invisible en el ancla y el enlace se vuelve frágil. Usa equivalentes
  como `🚀 🚨 🔜 🧭 🧬 🔖`. El script de verificación lo detecta.

## Diagramas

### Arquitectura (`stack-diagram`)

1. Iconos a un directorio temporal (no se versionan):
   `python3 scripts/fetch_icons.py /tmp/icons terraform "aws:aws/AWS-Cloud-logo" "s3:aws/s3" "laptop:lucide/laptop"`
2. Borrador a partir de `assets/template.html` del skill; compilar con
   `python3 scripts/build.py borrador.html /tmp/icons out.html --fonts assets/fonts`.
3. Renderizar `.canvas` a escala 2 en tema claro y oscuro (Playwright; si no está, sirve cualquier
   Chromium headless con `deviceScaleFactor: 2`).
4. Guardar en `diagrams/<clase>-<slug>.{html,png,png-dark}` y registrar en `diagrams/README.md`.

Reglas del diagrama: grupos `Tu máquina` (máquina local) y `AWS Cloud`; no más de 4–5 nodos; una
flecha acento (el flujo principal) y como mucho una neutral (estado); etiquetas en español; el
`.html` con `lang="es"`.

En el README, siempre con tema oscuro y créditos:

```html
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../diagrams/<clase>-<slug>-dark.png">
  <img alt="..." src="../diagrams/<clase>-<slug>.png" width="890">
</picture>

<sub>Iconos: Terraform (svgl), AWS Architecture Icons, Lucide. Fuente editable: [`diagrams/<clase>-<slug>.html`](../diagrams/<clase>-<slug>.html).</sub>
```

No repitas el mismo diagrama si la arquitectura no cambió: dilo ("misma arquitectura que la clase
anterior") y dibuja solo el flujo nuevo en Mermaid.

### Flujos (Mermaid)

- Bloques ` ```mermaid ` dentro del README; nada de archivos sueltos.
- Máximo 9 nodos y 12 flechas; etiquetas cortas.
- Verifica el parseo con el parser real de Mermaid (o al menos renderízalo) antes de dar por hecho
  el diagrama.
- Usa `sequenceDiagram` para pasos en el tiempo (comandos, apply, APIs) y `flowchart` para el ciclo
  de trabajo o dependencias.

## Verificación

```sh
python3 scripts/check_readme.py <ruta>/README.md
```

Comprueba anclas internas, enlaces relativos existentes, fences balanceados, imágenes referenciadas
y emojis con VS16 en títulos. Después revisa a mano:

- [ ] Los bloques Mermaid parsean.
- [ ] El PNG del diagrama se ve bien en claro y oscuro (sin flechas sobre texto).
- [ ] Los comandos y salidas del README son los reales.
- [ ] Cada sección nueva aporta; nada repite la clase anterior.
- [ ] La tabla de clases del README raíz enlaza a este README con 📄.
- [ ] `class-map.md` quedó actualizado.

## Errores que ya cometimos

- Poner una fila de tabla con un "¿esto va aquí?" dentro del texto (borrador sin limpiar).
- Documentar `terraform output -json` como si devolviera el valor plano: viene envuelto en
  `{sensitive, type, value}`.
- Escribir que el CI "solo planifica": el workflow aplica en `push` a `main`.
- Inventar un mensaje de error. Se verifica ejecutando.
- Repetir la explicación de outputs en la clase 03 cuando ya se explicaron en la 02.
- Exigir la tabla "Qué cambia" en clases que no son una variación de la anterior: en 03 se reemplazó
  por un bloque "Punto de partida" porque la tabla duplicaba cinco secciones del propio README.
- Terminar el README en `apply` y dejar `terraform destroy` solo en el checklist: el alumno se queda
  con recursos (y costos). Va como último paso de "Cómo ejecutar" **y** con su sección de Limpieza.
- Poner `terraform destroy` en el flujo cuando falla a propósito (`prevent_destroy`): en la clase 08 se
  quitó del flujo y se enlazó a Limpieza, donde están el `-target` y el `state rm`.
