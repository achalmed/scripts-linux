#!/usr/bin/env bash
# =============================================================================
#  config.sh — Configuración centralizada de limpiar_caches
# =============================================================================
#
#  Todo valor ajustable vive aquí. Tras cambiar el calendario o los umbrales:  main.sh instalar --aplicar
#  Lo que llena el disco no son los proyectos del autor sino las cachés de las herramientas, que se
#  rellenan solas y nadie limpia: imágenes de máquina virtual de la aplicación de escritorio, cachés de
#  Chromium, modelos descargados en ~/.cache, la caché del navegador, runtimes de flatpak que ya no usa
#  ninguna app y la papelera. Esta suite las retira cada semana y avisa antes de que el disco se acabe.
# =============================================================================

# --- Raíz del workspace (core/env.sh), sin rutas de máquina ----------------
_d="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
while [ "$_d" != / ] && [ ! -f "$_d/core/env.sh" ]; do _d="$(dirname "$_d")"; done
[ -f "$_d/core/env.sh" ] || { echo "[ERROR] no encuentro core/env.sh subiendo desde ${BASH_SOURCE[0]}" >&2; exit 1; }
source "$_d/core/env.sh"; unset _d

# --- Periodicidad (OnCalendar de systemd: daily, weekly, monthly, «Sun 10:00»…) -
CALENDARIO="weekly"
RETRASO_AZAR="2h"          # RandomizedDelaySec: no coincide con el arranque ni con otras tareas
CALENDARIO_AVISO="*:0/30"  # cada media hora: solo mira el espacio libre y avisa, no borra nada
RETRASO_AZAR_AVISO="2m"

# --- Unidades systemd de usuario -------------------------------------------
# De usuario (no del sistema) porque todo lo que limpia es de la carpeta de inicio: nada pide root.
UNIDAD="limpiar-caches"              # limpiar-caches.service y limpiar-caches.timer
UNIDAD_AVISO="limpiar-caches-aviso"  # el aviso de disco: su .service y su .timer

# --- Aviso temprano de disco ----------------------------------------------
# Umbral de espacio libre (GB) desde el que se avisa, como script_alerta_ram avisa de la RAM.
UMBRAL_LIBRE_GB=15
# Niveles: "libre_GB_o_menos|sonido|urgencia|-", de más grave a menos. El último debe ser UMBRAL_LIBRE_GB.
# Los sonidos se buscan en DIR_SONIDOS; «-» es sin sonido. Urgencia de notify-send: critical se queda
# hasta que la cierras; normal se cierra sola tras NOTIF_DURACION_MS (en Plasma «low» no muestra ventana).
NIVELES_DISCO=(
    "5|dialog-error-critical.oga|critical"
    "10|battery-caution.oga|critical"
    "${UMBRAL_LIBRE_GB}|-|normal"
)
DIR_SONIDOS="/usr/share/sounds/ocean/stereo"   # tema de sonidos de Plasma 6
VOLUMEN=80                     # % que se pasa a paplay; no toca el volumen del sistema
NOMBRE_APP="Limpiar cachés"
NOTIF_DURACION_MS=15000        # cuánto dura en pantalla la de urgencia normal
NOTIF_ID=70031                 # id fijo de notify-send: cada aviso reemplaza al anterior y no se apilan

# --- Qué se limpia ---------------------------------------------------------
# Carpeta de la aplicación de escritorio; se arma desde la de configuración para no escribir la de inicio.
DIR_CONFIG="${XDG_CONFIG_HOME:-${HOME}/.config}"
DIR_CLAUDE="${DIR_CONFIG}/Claude"
DIR_CACHE="${XDG_CACHE_HOME:-${HOME}/.cache}"
DIR_ZEN="${HOME}/.var/app/app.zen_browser.zen/cache"   # Zen es flatpak: su caché vive en ~/.var/app
DIR_PAPELERA="${XDG_DATA_HOME:-${HOME}/.local/share}/Trash"

# Una entrada por línea: "id|tipo|ruta|dias|mb_min|opcion|qué es".
#   tipo       contenido  cada hijo directo de la carpeta (la carpeta queda, vacía)
#              versiones  los hijos, guardando los `opcion` más nuevos (bundles por versión)
#              flatpak    los runtimes que ya no usa ninguna app (`opcion` = instalaciones, p. ej. «user» o «user,system»)
#              papelera   lo tirado a la papelera (archivos, info y, si existe, expunged)
#              bleachbit  lo que BleachBit limpia y esta suite no (`opcion` = sus limpiadores; `ruta` y
#                         `dias` no se usan, porque BleachBit no tiene umbral de antigüedad)
#   dias       solo lo que no se toca desde hace tantos días (0 = cualquier antigüedad)
#   mb_min     solo si la entrada ocupa hoy al menos tantos MB (0 = siempre)
#   opcion     depende del tipo; en «contenido» es el patrón de los hijos que cuentan («*» = todos)
# Los dos umbrales son por entrada: así una caché que se regenera en minutos se vacía entera y una que
# guarda trabajo reciente solo pierde lo viejo.
ENTRADAS=(
    "vm-bundles|contenido|${DIR_CLAUDE}/vm_bundles|0|200|*|imágenes de máquina virtual que la aplicación de escritorio descarga y nunca limpia"
    "claude-cache|contenido|${DIR_CLAUDE}/Cache|0|100|*|caché HTTP de Chromium de la aplicación de escritorio"
    "claude-code-cache|contenido|${DIR_CLAUDE}/Code Cache|0|100|*|caché de JavaScript compilado de la aplicación de escritorio"
    "claude-registros|contenido|${DIR_CLAUDE}/logs|7|0|*|los registros de la aplicación de escritorio"
    "claude-code-bundles|versiones|${DIR_CLAUDE}/claude-code|0|200|1|los paquetes de la CLI por versión: se guarda la más nueva"
    "claude-code-vm|versiones|${DIR_CLAUDE}/claude-code-vm|0|200|1|los paquetes de máquina virtual por versión: se guarda la más nueva"
    "cache-usuario|contenido|${DIR_CACHE}|14|0|*|~/.cache: modelos descargados, cachés de pytest y de los proyectos"
    "zen|contenido|${DIR_ZEN}|0|100|*|la caché del navegador Zen (flatpak)"
    "flatpak|flatpak|-|0|0|user|los runtimes de flatpak que ya no usa ninguna app"
    "bleachbit|bleachbit|-|0|0|thumbnails.cache,kde.cache|lo que BleachBit limpia y esta suite no: miniaturas y caché de KDE"
    "papelera|papelera|${DIR_PAPELERA}|30|0|*|la papelera, pasados los días de gracia"
)

# --- BleachBit ---------------------------------------------------------------
# La entrada «bleachbit» delega en BleachBit (ya instalado) lo que esta suite no cubre, para que haya
# un solo timer y no dos herramientas pisándose. Solo entran sus limpiadores seguros sin vigilancia y
# sin root: miniaturas y caché de KDE se regeneran solas. Fuera quedan, a propósito:
#   · system.cache y system.trash, que son las entradas «cache-usuario» y «papelera» de esta suite,
#     con umbral de antigüedad; los de BleachBit no lo tienen y se llevarían también lo de hoy;
#   · bash.history y los *.recent_documents, que no liberan espacio y borran historial que el autor usa;
#   · system.tmp, prohibido en BLEACHBIT_EXCEPTO (ver abajo);
#   · los de BLEACHBIT_A_MANO, de abajo.
# La lista NUNCA no alcanza a BleachBit (sus rutas las decide él): lo que se le prohíbe va aquí.
# `system.tmp` está prohibido por decisión del autor (2026-12-07) y no solo omitido: aunque alguien lo
# pusiera en una entrada o en BLEACHBIT_A_MANO, el --except lo anula. /tmp no se limpia desde esta
# suite porque aquí es RAM (se vacía al reiniciar, no da disco) y porque guarda el trabajo en curso de
# las sesiones abiertas: al medirlo, la mayoría de lo que BleachBit iba a borrar eran los directorios de
# trabajo de las sesiones de Claude Code. Y BleachBit no sabe excluir una ruta, solo un limpiador
# entero, así que no hay versión segura que dejar puesta (el porqué, en docs/decisiones.md §3.7).
BLEACHBIT_EXCEPTO="system.tmp"   # limpiadores que nunca se le piden, separados por coma

# Lo que BleachBit puede limpiar y el timer NO corre, con el motivo: `estado` muestra lo que liberaría
# cada uno y la orden para hacerlo a mano. Formato: "limpiadores|por qué no va en el timer".
BLEACHBIT_A_MANO=(
    "system.rotated_logs|pide root: los registros rotados viven en /var/log"
    "apt.clean,apt.autoclean|pide root: la caché de paquetes de apt"
)

# --- Qué NO se toca nunca --------------------------------------------------
# Lista explícita, con el motivo de cada una. El guardia de lib/entradas.sh refusa borrar algo que esté
# dentro de una de estas carpetas y también algo que contenga una de ellas: si alguna vez se configurara
# ${DIR_CLAUDE} entero, dentro vive Partitions. Las que core/env.sh resuelve entran por su variable (N 5.2).
NUNCA=(
    "${HOME}/anaconda""3"               # los entornos conda con que corren datafw, simuladores y divulgacion (N 5.6)
    "${DIR_CLAUDE}/Partitions"          # las sesiones ya iniciadas del navegador del panel: borrarlas obliga a entrar de nuevo
    "${PICTURES_DIR}"                   # archivo fotográfico curado por el autor durante años, sin duplicados
    "${HOME}/.claude/projects"          # transcripciones de las sesiones: es historial de trabajo, no caché
    "${DOCS_ROOT}/diario"               # sensible (N 6.5): el diario personal
    "${PERSONAL_DIR}"                   # sensible: archivo personal y administrativo
    "${DESPACHO_DIR}"                   # sensible: los registros del despacho
    "${CLASS_DIR}/registro"             # sensible: datos de estudiantes y calificaciones
    "${DOCS_ROOT}/herramientas-personales"  # sensible: documento de identidad y firma
    "${DOCS_ROOT}/huella-studio"        # sensible: la autoauditoría de la huella digital
    "${HUELLA_DATOS_DIR}"               # sensible: los datos de la autoauditoría
)

# --- Salida ----------------------------------------------------------------
DEFAULT_VERBOSE=false
