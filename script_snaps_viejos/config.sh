#!/usr/bin/env bash
# =============================================================================
#  config.sh — Configuración centralizada de snaps_viejos
# =============================================================================
#
#  Todo valor ajustable vive aquí. Tras cambiar el calendario:  main.sh instalar --aplicar
#  snapd guarda, de cada snap, la revisión en uso y la anterior (refresh.retain, mínimo 2): la anterior queda
#  «disabled» y vuelve a aparecer con cada actualización. Esta suite la retira cada cierto tiempo.
# =============================================================================

# --- Raíz del workspace (core/env.sh), sin rutas de máquina ----------------
_d="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
while [ "$_d" != / ] && [ ! -f "$_d/core/env.sh" ]; do _d="$(dirname "$_d")"; done
[ -f "$_d/core/env.sh" ] || { echo "[ERROR] no encuentro core/env.sh subiendo desde ${BASH_SOURCE[0]}" >&2; exit 1; }
source "$_d/core/env.sh"; unset _d

# --- Periodicidad (OnCalendar de systemd: daily, weekly, monthly, «Sun 10:00»…) -
CALENDARIO="weekly"
RETRASO_AZAR="1h"          # RandomizedDelaySec: no coincide con el arranque ni con otras tareas

# --- Dónde vive cada cosa (fuera del repo y de la carpeta de inicio: corre como root) -
UNIDAD="snaps-viejos"                                  # snaps-viejos.service y snaps-viejos.timer
CARPETA_UNIDADES="/etc/systemd/system"
AYUDANTE="/usr/local/sbin/snaps-viejos-limpiar"        # copia del ayudante de systemd/, autónoma
CARPETA_SNAPS="/var/lib/snapd/snaps"                   # <nombre>_<revisión>.snap: de aquí sale el tamaño

DEFAULT_VERBOSE=false
