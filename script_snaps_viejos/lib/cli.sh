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

snapd guarda de cada snap la revisión en uso y la anterior; la anterior queda
«disabled» y reaparece con cada actualización. Esta suite la retira ahora o
cada cierto tiempo (${CALENDARIO}) con un timer del sistema.

Subcomandos:
  estado        Las revisiones viejas, cuánto ocupan y si el timer está activo (solo lee).
  limpiar       Retira ya las revisiones viejas (simula sin --aplicar; con --aplicar pide sudo).
  instalar      Copia el ayudante a ${AYUDANTE} y activa ${UNIDAD}.timer (simula sin --aplicar).
  desinstalar   Detiene el timer y borra la unidad y el ayudante (simula sin --aplicar).

Opciones:
  --aplicar     Hacerlo de verdad (con limpiar, instalar o desinstalar).
  --si          No preguntar antes de limpiar (para usarlo sin terminal).
  -v, --verbose Mensajes de depuración.
  -h, --help    Esta ayuda.

El calendario se cambia en config.sh (y después: main.sh instalar --aplicar).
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
            estado|limpiar|instalar|desinstalar)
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
    if [ "${OPT_APLICAR}" = true ] && [ "${OPT_SUBCOMANDO}" = estado ]; then
        echo "[ERROR] --aplicar no vale con estado (solo lee)" >&2; exit 2
    fi
    return 0
}
