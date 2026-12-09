# Will855/.github — plantillas de CI reutilizables

Repo central con las **plantillas de CI** que usan los repos de Will855. Cada
repo tiene **un unico fichero** en `.github/workflows/ci.yml` que llama a una de
estas plantillas mediante `workflow_call`. Asi el CI se configura y se arregla en
un solo sitio, y cada repo se mantiene pequeno.

> **Regla de casa**: un repo = un `.github/workflows/ci.yml` = una llamada
> (`uses:`) a una plantilla de este repo. Nada de workflows sueltos por repo, nada
> de logica duplicada.

---

## Como se usa

### Opcion A — con el script `scripts/adopt.sh`

El script clona el repo destino, crea la rama `ci/minimo`, escribe el
`.github/workflows/ci.yml` con la llamada correcta **y NO commitea nada**: lo deja
listo para que lo revises.

```bash
scripts/adopt.sh Will855/fakeStore node
scripts/adopt.sh Will855/Portfolio_Frontend node --run-tests
scripts/adopt.sh Will855/carta static
scripts/adopt.sh Will855/app_prestamos node --working-dir backend
scripts/adopt.sh Will855/agy-pilot python --extra "extra-requirements: httpx"
```

Opciones: `--dir RUTA` (usar un checkout local), `--working-dir R`,
`--run-tests`, `--extra "clave: valor"` (repetible).

Despues, revision y push manual:

```bash
git add .github/workflows/ci.yml
git commit -m "chore(ci): CI minimo llamando a Will855/.github"
git push -u origin ci/minimo
gh pr create --fill
```

### Opcion B — a mano

`.github/workflows/ci.yml` del repo consumidor:

```yaml
name: CI

on:
  pull_request:
  push:
    branches: [main, master]

permissions:
  contents: read

concurrency:
  group: ci-${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: true

jobs:
  ci:
    name: CI
    uses: Will855/.github/.github/workflows/ci-node.yml@v1
    with:
      node-version: "22"
      run-tests: false
```

### Version de la plantilla (`@...`)

Las plantillas se referencian por un **tag** (`@v1`) para que el CI de los repos
consumidores no se rompa cuando se fusiona el PR de este repo y se borra la rama.
`scripts/adopt.sh` usa `CENTRAL_REF` (por defecto `v1`):

```bash
CENTRAL_REF=main scripts/adopt.sh Will855/fakeStore node   # tras fusionar el PR central
```

---

## Plantillas disponibles

| Fichero | Cuando usarla | Entradas (`with:`) |
|---|---|---|
| `.github/workflows/ci-node.yml` | Node/JS/TS: Next.js, Express, monorepos | `node-version`, `working-directory`, `package-manager` (`npm`/`pnpm`/`yarn`/`auto`), `pnpm-version` (vacio = la del campo `packageManager` del `package.json`), `cache`, `run-install`, `run-build`, `run-tests`, `test-command` |
| `.github/workflows/ci-go.yml` | Go | `go-version`, `working-directory`, `run-vet`, `run-tests`, `test-command` |
| `.github/workflows/ci-static.yml` | HTML/CSS/JS sin build | `path`, `fail-on-missing`, `scripts-ref` |
| `.github/workflows/ci-sql.yml` | Migraciones PL/pgSQL | `path`, `pattern`, `scripts-ref` |
| `.github/workflows/ci-python.yml` | Python | `python-version`, `working-directory`, `requirements-file`, `extra-requirements`, `test-path`, `run-tests`, `scripts-ref` |

Todas las plantillas:

* se disparan solo con `on: workflow_call` (nunca se ejecutan solas),
* piden `permissions: contents: read` (sin ningun permiso de escritura),
* tienen `concurrency` con `cancel-in-progress: true` (cancela los runs antiguos),
* tienen `timeout-minutes` en cada job (10 como maximo). Ojo: en el repo
  consumidor el job que llama a la plantilla **no** puede llevar
  `timeout-minutes` (GitHub lo rechaza: solo se admite en jobs con `steps`); el
  limite de tiempo va dentro de la plantilla.
* detectan si existe el script de `build` / `test` antes de ejecutarlo.

### Que hace exactamente cada una

* **ci-node**: instala dependencias (`npm ci` / `pnpm install --frozen-lockfile` /
  `yarn install --frozen-lockfile`, segun el lockfile), ejecuta `build` si el
  `package.json` define ese script, y ejecuta `test` si lo define y `run-tests`
  esta a `true`.
* **ci-go**: `go vet ./...` y `go test ./...`, con cache de modulos.
* **ci-static**: comprueba que todos los ficheros referenciados en los HTML y CSS
  (`src`, `href`, `url()`) existen en el repo. Script:
  `scripts/check_static_refs.py`.
* **ci-sql**: **comprobacion superficial**, no es un parser de SQL. Valida que
  cada `.sql` termine en `;` y que no mezcle tabs con espacios en la indentacion.
  Script: `scripts/check_sql_migrations.py`. Para validar PL/pgSQL de verdad hace
  falta un Postgres (ver `adversarial/` en los repos con Docker).
* **ci-python**: instala `pytest` (+ `requirements.txt` si existe, + lo que pidas
  en `extra-requirements`) y ejecuta los tests que encuentre.

---

## Repos de Will855 -> plantilla recomendada

### Repos que ya tienen CI (no se tocan)

| Repo | Stack | Estado |
|---|---|---|
| Carrito-de-Compras-JavaScript | HTML/CSS/JS | ya tiene CI |
| copa-urb | Node (frontend) + backend | ya tiene CI (2 workflows) |
| CRUD-NodeJS | Node | ya tiene CI |
| formulario | HTML/CSS/JS + PHP | ya tiene CI |
| HeadPhones | HTML/CSS/JS | ya tiene CI |
| rick-doom-c137 | HTML/CSS/JS | ya tiene CI |

### Repos que reciben CI minimo

| Repo | Stack detectado | Plantilla | `with:` |
|---|---|---|---|
| agy-pilot | Python (`pilot/`, tests con `pytest`) | `ci-python.yml` | `extra-requirements: httpx`, `test-path: pilot/tests` |
| app_prestamos | Node/TS (`backend/`, `package-lock.json`) + PL/pgSQL (`backend/scripts/migrations/`) | `ci-node.yml` + `ci-sql.yml` | `working-directory: backend` / `path: backend/scripts/migrations` |
| carta | HTML/CSS/JS sin build | `ci-static.yml` | — |
| fakeStore | Next.js + npm (`package-lock.json`) | `ci-node.yml` | `package-manager: npm` |
| Odontologia | HTML/CSS/JS sin build (`src/`) | `ci-static.yml` | — |
| Portfolio_Frontend | Next.js + pnpm + Jest | `ci-node.yml` | `package-manager: pnpm`, `run-tests: true` |
| quirona | Next.js + pnpm (`pnpm-lock.yaml`) | `ci-node.yml` | `package-manager: pnpm` |
| TechnoMonsterPage | HTML/CSS/JS sin build | `ci-static.yml` | — |

### Repos que NO llevan CI

| Repo | Motivo |
|---|---|
| knowledge-base | Solo documentacion en Markdown: no hay codigo, ni build, ni tests que ejecutar |
| Will855 | Repo de perfil: solo un `README.md`, no hay codigo |
| simplappv2 | **Ya tiene CI** (`.github/workflows/ci.yml`: pnpm + turbo build). No se toca para no duplicar workflows |

---

## Badge de estado

En el `README.md` del repo consumidor, arriba del todo:

```markdown
[![CI](https://github.com/Will855/REPO/actions/workflows/ci.yml/badge.svg)](https://github.com/Will855/REPO/actions/workflows/ci.yml)
```

Sustituye `REPO` por el nombre del repo. El badge sale del workflow `ci.yml`
del propio repo (el reusable central aparece como parte del check, pero el badge
del workflow del repo es el que se ve en el README).

---

## `.github/settings.yml` (configuracion de la cuenta)

Este fichero esta en formato **Probot Settings**
(<https://github.com/probot/settings>) y deja activados:

* `secret_scanning` — deteccion de secretos en el contenido y en los pushes.
* `secret_scanning_push_protection` — bloquea los pushes que introducen secretos.

**OJO**: este fichero **solo surte efecto si instalas la GitHub App
"Settings" (probot/settings) en la cuenta de Will855**
(<https://github.com/apps/settings-app/installations/new>).

**Hasta que instales la app**, lo que se aplica de verdad en los repos es el
script del bot: `~/bin/gh-policy apply` (que no toca la visibilidad ni el codigo
de los repos).

Este fichero es una declaracion de intenciones y de configuracion; no cambia
nada por si solo, y no habilita ni deshabilita nada a mano.

---

## Notas

* Los 67 forks de la cuenta **no se tocan**: este repo central es solo para los
  repos propios.
* Las plantillas nunca escriben en el repo: solo leen (`contents: read`).
* `scripts/check_static_refs.py` y `scripts/check_sql_migrations.py` se ejecutan
  desde el propio repo central: las plantillas los descargan con
  `actions/checkout` en `.central-ci/`, del ref indicado en la entrada
  `scripts-ref` (por defecto `v1`, el mismo tag que usan los consumidores).
  **Si se cambian los scripts, hay que volver a mover el tag `v1`**:

  ```bash
  git tag -f v1 && git push -f origin v1
  ```
