#!/usr/bin/env bash
# adopt.sh — prepara el fichero .github/workflows/ci.yml de un repo para que llame
# a una plantilla reutilizable de Will855/.github.
#
# El script NO commitea nada: deja el fichero listo en la rama ci/minimo para que
# el owner lo revise antes de hacer el push y abrir el PR.
#
# Uso:
#   scripts/adopt.sh <owner/repo> [plantilla] [opciones]
#
#   Plantillas: node | go | static | sql | python
#
#   Opciones:
#     --dir RUTA        Usar un checkout local en vez de clonar (no hace falta rama)
#     --working-dir R   Directorio de trabajo que se pasa a la plantilla
#     --run-tests       Activar la ejecucion de tests (plantillas node/python)
#     --extra "k: v"    Entrada extra para la plantilla (repetible)
#
# Ejemplos:
#   scripts/adopt.sh Will855/fakeStore node
#   scripts/adopt.sh Will855/Portfolio_Frontend node --run-tests
#   scripts/adopt.sh Will855/carta static
#   scripts/adopt.sh Will855/app_prestamos node --working-dir backend

set -euo pipefail

CENTRAL_REPO="Will855/.github"
# Version (tag o rama) de las plantillas. Por defecto el tag v1, que sobrevive al
# borrado de la rama del PR central. Tras fusionar ese PR: CENTRAL_REF=main ...
CENTRAL_REF="${CENTRAL_REF:-v1}"
BRANCH="${BRANCH:-ci/minimo}"

TARGET=""
TEMPLATE=""
WORKING_DIR=""
RUN_TESTS="false"
EXTRA_ARGS=()

while [ $# -gt 0 ]; do
  case "$1" in
    --dir)        DIR="$2"; shift 2 ;;
    --working-dir) WORKING_DIR="$2"; shift 2 ;;
    --run-tests)  RUN_TESTS="true"; shift ;;
    --extra)      EXTRA_ARGS+=("$2"); shift 2 ;;
    -h|--help)    sed -n '2,25p' "$0"; exit 0 ;;
    *)            if [ -z "$TARGET" ]; then TARGET="$1"; else TEMPLATE="$1"; fi; shift ;;
  esac
done

if [ -z "$TARGET" ]; then
  echo "Uso: scripts/adopt.sh <owner/repo> [plantilla] [opciones]" >&2
  exit 2
fi

if [ -z "$TEMPLATE" ]; then
  echo "Falta la plantilla (node | go | static | sql | python)." >&2
  exit 2
fi

WORK_DIR="${DIR:-}"
CLEANUP=""

if [ -z "$WORK_DIR" ]; then
  CLEANUP="$(mktemp -d)"
  WORK_DIR="$CLEANUP/$TARGET"
  echo "Clonando $TARGET en $WORK_DIR ..."
  git clone --depth 1 "https://github.com/$TARGET.git" "$WORK_DIR"
  git -C "$WORK_DIR" checkout -b "$BRANCH"
fi

mkdir -p "$WORK_DIR/.github/workflows"

case "$TEMPLATE" in
  node)
    cat > "$WORK_DIR/.github/workflows/ci.yml" <<EOF
name: CI

on:
  pull_request:
  push:
    branches: [main, master]

permissions:
  contents: read

concurrency:
  group: ci-\${{ github.workflow }}-\${{ github.ref }}
  cancel-in-progress: true

jobs:
  ci:
    name: CI
    uses: $CENTRAL_REPO/.github/workflows/ci-node.yml@$CENTRAL_REF
    timeout-minutes: 10
    with:
      node-version: "22"
      working-directory: "$WORKING_DIR"
      run-tests: $RUN_TESTS
EOF
    ;;
  go)
    cat > "$WORK_DIR/.github/workflows/ci.yml" <<EOF
name: CI

on:
  pull_request:
  push:
    branches: [main, master]

permissions:
  contents: read

concurrency:
  group: ci-\${{ github.workflow }}-\${{ github.ref }}
  cancel-in-progress: true

jobs:
  ci:
    name: CI
    uses: $CENTRAL_REPO/.github/workflows/ci-go.yml@$CENTRAL_REF
    timeout-minutes: 10
    with:
      go-version: "1.22"
      working-directory: "$WORKING_DIR"
EOF
    ;;
  static)
    cat > "$WORK_DIR/.github/workflows/ci.yml" <<EOF
name: CI

on:
  pull_request:
  push:
    branches: [main, master]

permissions:
  contents: read

concurrency:
  group: ci-\${{ github.workflow }}-\${{ github.ref }}
  cancel-in-progress: true

jobs:
  ci:
    name: CI
    uses: $CENTRAL_REPO/.github/workflows/ci-static.yml@$CENTRAL_REF
    timeout-minutes: 5
    with:
      path: "$WORKING_DIR"
EOF
    ;;
  sql)
    cat > "$WORK_DIR/.github/workflows/ci.yml" <<EOF
name: CI

on:
  pull_request:
  push:
    branches: [main, master]

permissions:
  contents: read

concurrency:
  group: ci-\${{ github.workflow }}-\${{ github.ref }}
  cancel-in-progress: true

jobs:
  ci:
    name: CI
    uses: $CENTRAL_REPO/.github/workflows/ci-sql.yml@$CENTRAL_REF
    timeout-minutes: 5
    with:
      path: "$WORKING_DIR"
      pattern: "*.sql"
EOF
    ;;
  python)
    cat > "$WORK_DIR/.github/workflows/ci.yml" <<EOF
name: CI

on:
  pull_request:
  push:
    branches: [main, master]

permissions:
  contents: read

concurrency:
  group: ci-\${{ github.workflow }}-\${{ github.ref }}
  cancel-in-progress: true

jobs:
  ci:
    name: CI
    uses: $CENTRAL_REPO/.github/workflows/ci-python.yml@$CENTRAL_REF
    timeout-minutes: 10
    with:
      python-version: "3.12"
      working-directory: "$WORKING_DIR"
      run-tests: $RUN_TESTS
EOF
    ;;
  *)
    echo "Plantilla desconocida: $TEMPLATE" >&2
    exit 2
    ;;
esac

# Entradas extra (--extra "clave: valor")
for extra in ${EXTRA_ARGS+"${EXTRA_ARGS[@]}"}; do
  key="${extra%%:*}"
  value="${extra#*:}"
  value="$(echo "$value" | sed 's/^ *//')"
  printf '      %s: "%s"\n' "$key" "$value" >> "$WORK_DIR/.github/workflows/ci.yml"
done

echo ""
echo "Fichero creado: $WORK_DIR/.github/workflows/ci.yml"
echo "NO se ha commiteado nada. Revisa el fichero y, si te vale:"
echo "  git -C $WORK_DIR add .github/workflows/ci.yml"
echo "  git -C $WORK_DIR commit -m 'chore(ci): CI minimo calling $CENTRAL_REPO'"
echo "  git -C $WORK_DIR push -u origin $BRANCH"
echo "  gh pr create --repo $TARGET --base <rama-por-defecto> --head $BRANCH --title 'chore(ci): CI minimo' --body '...'"
echo ""

if [ -n "$CLEANUP" ]; then
  echo "(checkout temporal en $CLEANUP; se puede borrar cuando ya no haga falta)"
fi
