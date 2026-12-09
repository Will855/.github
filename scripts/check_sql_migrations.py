#!/usr/bin/env python3
"""Comprobacion superficial de migraciones SQL (PL/pgSQL).

NO es un parser de SQL: no valida la sintaxis real de PostgreSQL (para eso hace
falta un Postgres de verdad). Solo comprueba dos cosas:

  1. Que cada fichero .sql termine en ';'.
  2. Que la indentacion no mezcle tabs y espacios en el mismo fichero.

Uso: check_sql_migrations.py [DIRECTORIO] [PATRON]
  DIRECTORIO por defecto: "."
  PATRON por defecto: "*.sql"
Salida: 0 si todo esta bien, 1 si hay algun problema.
"""
import fnmatch
import os
import sys

SKIP_DIRS = {".git", ".github", "node_modules", ".central-ci"}


def find_sql_files(root, pattern):
    found = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS and not d.startswith(".")]
        for name in sorted(filenames):
            if fnmatch.fnmatch(name, pattern):
                found.append(os.path.join(dirpath, name))
    return sorted(found)


def last_statement_line(lines):
    for line in reversed(lines):
        stripped = line.strip()
        if not stripped or stripped.startswith("--"):
            continue
        return stripped
    return None


def indentation_mix(lines):
    """Devuelve True si el fichero usa tabs y espacios como indentacion."""
    has_tab = False
    has_space = False
    for line in lines:
        if not line.strip():
            continue
        indent = line[: len(line) - len(line.lstrip())]
        if "\t" in indent:
            has_tab = True
        elif indent.startswith(" "):
            has_space = True
        if has_tab and has_space:
            return True
    return False


def main(argv):
    root = os.path.abspath(argv[1] if len(argv) > 1 else ".")
    pattern = argv[2] if len(argv) > 2 else "*.sql"

    if not os.path.isdir(root):
        print(f"ERROR: '{root}' no es un directorio.")
        return 2

    files = find_sql_files(root, pattern)
    problems = []

    for path in files:
        rel = os.path.relpath(path, root)
        with open(path, "r", encoding="utf-8", errors="replace") as fh:
            lines = fh.read().splitlines()

        last = last_statement_line(lines)
        if last is None:
            problems.append((rel, "el fichero esta vacio"))
        elif not last.endswith(";"):
            problems.append((rel, f"la ultima sentencia no termina en ';': {last!r}"))

        if indentation_mix(lines):
            problems.append((rel, "la indentacion mezcla tabs y espacios"))

    print(f"Ficheros .sql analizados: {len(files)} (patron: {pattern})")

    if problems:
        print("")
        print(f"PROBLEMAS en {len(problems)} ficheros:")
        for rel, msg in problems:
            print(f"  - {rel}: {msg}")
        return 1

    print("OK: todas las migraciones terminan en ';' y no mezclan tabs con espacios.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
