#!/usr/bin/env bash
# =============================================================================
#  lib/cli.sh — Interfaz de línea de comandos
# =============================================================================
#
#  Un subcomando y tres banderas. Los OPT_* parten de config.sh. Todo simula salvo --aplicar.
# =============================================================================

OPT_SUBCOMANDO=""
OPT_APLICAR=false
OPT_SI=false
OPT_VERBOSE="${DEFAULT_VERBOSE}"

# --- show_help() -----------------------------------------------------------
show_help() {
    cat <<AYUDA
Uso: main.sh <subcomando> [opciones]

Lo que llena el disco son las cachés de las herramientas, que se rellenan solas y nadie limpia.
Esta suite las retira ahora o cada cierto tiempo (${CALENDARIO}) con un timer de usuario, y avisa
cuando quedan menos de ${UMBRAL_LIBRE_GB} GB libres.

Subcomandos:
  estado        El disco, lo que cada caché liberaría hoy y si los timers están puestos (solo lee).
  limpiar       Retira ya lo que se puede retirar (simula sin --aplicar).
  avisar        Mira el espacio libre y, si está bajo el umbral, lo notifica (solo lee; lo corre el timer).
  instalar      Pone ${UNIDAD}.timer y ${UNIDAD_AVISO}.timer (simula sin --aplicar).
  desinstalar   Los detiene y borra sus unidades (simula sin --aplicar).

Opciones:
  --aplicar     Hacerlo de verdad (con limpiar, instalar o desinstalar).
  --si          No preguntar antes de limpiar (para usarlo sin terminal).
  -v, --verbose Mensajes de depuración.
  -h, --help    Esta ayuda.

Qué se limpia, qué no se toca nunca, el calendario y los umbrales se cambian en config.sh
(y después: main.sh instalar --aplicar).
AYUDA
}

# --- parse_args() ----------------------------------------------------------
# Arguments: "$@" de main.sh. Sale con 2 si los argumentos no son válidos.
parse_args() {
    while [ $# -gt 0 ]; do
        case "$1" in
            -h|--help)    show_help; exit 0 ;;
            --aplicar)    OPT_APLICAR=true ;;
            --si|-y)      OPT_SI=true ;;
            -v|--verbose) OPT_VERBOSE=true ;;
            estado|limpiar|avisar|instalar|desinstalar)
                if [ -n "${OPT_SUBCOMANDO}" ]; then
                    echo "[ERROR] un solo subcomando por vez (ya hay «${OPT_SUBCOMANDO}»)" >&2; exit 2
                fi
                OPT_SUBCOMANDO="$1" ;;
            *) echo "[ERROR] argumento desconocido: $1 (ver --help)" >&2; exit 2 ;;
        esac
        shift
    done
    if [ -z "${OPT_SUBCOMANDO}" ]; then
        show_help; exit 2
    fi
    if [ "${OPT_APLICAR}" = true ] && { [ "${OPT_SUBCOMANDO}" = estado ] || [ "${OPT_SUBCOMANDO}" = avisar ]; }; then
        echo "[ERROR] --aplicar no vale con ${OPT_SUBCOMANDO} (solo lee)" >&2; exit 2
    fi
    return 0
}
