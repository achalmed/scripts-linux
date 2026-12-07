#!/usr/bin/env bash
# tests/run.sh — corre las pruebas de scripts-linux con pytest, con la carpeta temporal en disco y sin caché.
# Uso: tests/run.sh [opciones de pytest]   (p. ej. -k audio_converter)
# La carpeta temporal va a ~/.cache (no a /tmp, que es RAM); pytest no deja .pytest_cache en el repo.
set -euo pipefail

DIR_PRUEBAS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_TMP="${XDG_CACHE_HOME:-$HOME/.cache}/pytest/linux-ola4"
mkdir -p "$BASE_TMP"

export PYTHONDONTWRITEBYTECODE=1

# El intérprete se resuelve, no se da por supuesto: el .venv del repo primero y `python3` después. El 2026-12-07
# una migración de conda se llevó el pytest que vivía en la base de Anaconda y estas pruebas dejaron de poder
# correr; peor, otro repo confirmó un commit que rompía las suyas porque la herramienta para notarlo había
# desaparecido esa hora. La verificación de un repo no debe depender de un entorno que otro administra.
REPO="$(cd "$DIR_PRUEBAS/.." && pwd)"
if [ -x "$REPO/.venv/bin/python" ]; then
    PY="$REPO/.venv/bin/python"
else
    PY="$(command -v python3 || true)"
fi
if [ -z "$PY" ] || ! "$PY" -c "import pytest" 2>/dev/null; then
    cat >&2 <<AYUDA
tests/run.sh: no encuentro pytest. El entorno de este repo se crea así:

    /usr/bin/python3 -m venv --system-site-packages "$REPO/.venv"
    "$REPO/.venv/bin/python" -m pip install -r "$REPO/requirements.txt"

(--system-site-packages a propósito: las pruebas usan PySide6 y PyQt6 del sistema.)
AYUDA
    exit 1
fi

exec "$PY" -m pytest "$DIR_PRUEBAS" --basetemp "$BASE_TMP" -p no:cacheprovider -q "$@"
