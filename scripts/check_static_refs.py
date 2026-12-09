#!/usr/bin/env python3
"""Comprueba que los ficheros referenciados en HTML/CSS existen en el repo.

Es una comprobacion superficial: mira los atributos src/href de los HTML y las
propiedades url() de los CSS, y verifica que el fichero local referenciado exista
en el arbol del repo. Las referencias remotas (http, https, data:, mailto:...)
se ignoran.

Uso: check_static_refs.py [RAIZ]   (RAIZ por defecto: ".")
Salida: 0 si todo esta bien, 1 si falta algun fichero.
"""
import os
import re
import sys

SKIP_DIRS = {".git", ".github", "node_modules", ".central-ci", ".next", "dist", "build"}
ATTR_RE = re.compile(r"""\b(?:src|href|poster|data-src)\s*=\s*["']([^"']+)["']""", re.IGNORECASE)
CSS_URL_RE = re.compile(r"""url\(\s*["']?([^"')]+)["']?\s*\)""", re.IGNORECASE)
SKIP_PREFIXES = ("http://", "https://", "//", "data:", "mailto:", "tel:", "javascript:", "#", "blob:", "about:")


def iter_files(root):
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS and not d.startswith(".")]
        for name in filenames:
            if name.lower().endswith((".html", ".htm", ".css")):
                yield os.path.join(dirpath, name)


def collect_refs(path):
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as fh:
            text = fh.read()
    except OSError as exc:
        print(f"  ! no se pudo leer {path}: {exc}")
        return []
    refs = []
    if path.lower().endswith(".css"):
        refs.extend(CSS_URL_RE.findall(text))
    else:
        refs.extend(ATTR_RE.findall(text))
    return [r.strip() for r in refs if r.strip()]


def is_ignored(ref):
    return ref.startswith(SKIP_PREFIXES)


def resolve(ref, source, root):
    """Devuelve la ruta del fichero referenciado, o None si hay que ignorarla."""
    ref = ref.split("#", 1)[0].split("?", 1)[0]
    if not ref or is_ignored(ref):
        return None
    if ref.startswith("/"):
        target = os.path.join(root, ref.lstrip("/"))
    else:
        target = os.path.normpath(os.path.join(os.path.dirname(source), ref))
    return target


def main(argv):
    root = os.path.abspath(argv[1] if len(argv) > 1 else ".")
    if not os.path.isdir(root):
        print(f"ERROR: la raiz '{root}' no es un directorio.")
        return 2

    missing = []
    checked_files = 0
    checked_refs = 0

    for path in sorted(iter_files(root)):
        checked_files += 1
        for ref in collect_refs(path):
            checked_refs += 1
            target = resolve(ref, path, root)
            if target is None:
                continue
            if not os.path.exists(target):
                missing.append((os.path.relpath(path, root), ref, os.path.relpath(target, root)))

    print(f"Ficheros HTML/CSS analizados: {checked_files}")
    print(f"Referencias locales comprobadas: {checked_refs}")

    if missing:
        print("")
        print(f"FALTAN {len(missing)} ficheros referenciados:")
        for source, ref, target in missing:
            print(f"  - {source}: '{ref}' -> no existe '{target}'")
        return 1

    print("OK: todas las referencias locales existen.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
