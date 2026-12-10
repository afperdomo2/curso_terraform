#!/usr/bin/env python3
"""Verifica un README del curso antes de darlo por terminado.

Uso:
    python3 check_readme.py <README.md> [otro.md ...]

Comprueba:
  - enlaces internos (#ancla) contra las anclas reales de los títulos
  - enlaces y rutas relativas (imágenes incluidas) que existan en disco
  - bloques de código balanceados (```)
  - emojis con selector de variación (VS16) en títulos: GitHub deja un
    carácter invisible en el ancla y el enlace se vuelve frágil

Salida: 0 si todo está bien, 1 si hay errores. Los avisos no fallan.
"""
import re
import sys
from pathlib import Path

HEADING = re.compile(r"^(#{1,6})\s+(.+?)\s*#*\s*$", re.M)
MD_LINK = re.compile(r"\[[^\]]*\]\(([^)\s]+)\)")
HTML_SRC = re.compile(r'(?:src|srcset|href)="([^"]+)"')


def slug(text: str) -> str:
    """Aproximación al ancla de GitHub (github-slugger)."""
    s = text.strip().lower()
    s = re.sub(r"<[^>]+>", "", s)          # html inline
    s = re.sub(r"`", "", s)                # code spans
    s = re.sub(r"[^\w\- ]", "", s, flags=re.UNICODE)  # fuera puntuación y emoji
    return "#" + s.replace(" ", "-")


def strip_fences(text: str) -> str:
    """Quita los bloques de código: un `# comentario` no es un título."""
    return re.sub(r"^\s*```.*?^\s*```", "", text, flags=re.M | re.S)


def check(path: Path) -> int:
    raw = path.read_text(encoding="utf-8")
    text = strip_fences(raw)
    base = path.parent
    problems = []
    warnings = []

    headings = [m.group(2) for m in HEADING.finditer(text)]
    anchors = {slug(h) for h in headings}

    # fences balanceados (sobre el texto original)
    fences = len(re.findall(r"^\s*```", raw, re.M))
    if fences % 2:
        problems.append(f"bloques de código sin cerrar ({fences} fences, número impar)")

    # enlaces internos
    for link in MD_LINK.findall(text):
        if link.startswith("#") and link not in anchors:
            problems.append(f"ancla rota: {link}")

    # rutas relativas (markdown + html)
    targets = [l for l in MD_LINK.findall(text)] + HTML_SRC.findall(text)
    for target in targets:
        if target.startswith(("http://", "https://", "mailto:", "#", "data:")):
            continue
        clean = target.split("#", 1)[0].split("?", 1)[0]
        if not clean:
            continue
        if not (base / clean).exists():
            problems.append(f"ruta inexistente: {target}")

    # emojis frágiles en títulos
    for h in headings:
        if "\ufe0f" in h:
            warnings.append(f"título con VS16 (ancla frágil): {h}")

    print(f"== {path}")
    print(f"   títulos: {len(headings)} · anclas internas: {len(anchors)} · fences: {fences}")
    for p in problems:
        print(f"   ERROR  {p}")
    for w in warnings:
        print(f"   aviso  {w}")
    if not problems and not warnings:
        print("   OK")
    return 1 if problems else 0


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    status = 0
    for arg in sys.argv[1:]:
        status |= check(Path(arg))
    return status


if __name__ == "__main__":
    sys.exit(main())
