#!/usr/bin/env bash
# =============================================================================
#  main.sh — Limpiar cachés
# =============================================================================
#
#  Punto de entrada. Su único rol es orquestar los módulos de lib/:
#    1. Cargar configuración y módulos
#    2. Parsear argumentos CLI
#    3. Inicializar logger
#    4. Validar dependencias y la configuración según el subcomando
#    5. Ejecutar el subcomando (estado · limpiar · avisar · instalar · desinstalar)
#
#  La lógica de negocio vive en lib/. Todo simula salvo --aplicar.
# =============================================================================

set -euo pipefail

# --- Directorio del script (funciona desde cualquier CWD) ------------------
SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

# --- Cargar configuración y módulos en orden de dependencia ----------------
source "${SCRIPT_DIR}/config.sh"
source "${SCRIPT_DIR}/lib/logger.sh"
source "${SCRIPT_DIR}/lib/entradas.sh"
source "${SCRIPT_DIR}/lib/aviso.sh"
source "${SCRIPT_DIR}/lib/validator.sh"
source "${SCRIPT_DIR}/lib/cli.sh"
source "${SCRIPT_DIR}/lib/servicio.sh"

# --- main() ----------------------------------------------------------------
main() {
    # --- FASE 1: Parsear argumentos ----------------------------------------
    parse_args "$@"

    # --- FASE 2: Inicializar logger ----------------------------------------
    logger_init "${OPT_VERBOSE}"

    # --- FASE 3: Validar lo que el subcomando necesita ---------------------
    case "${OPT_SUBCOMANDO}" in
        estado|limpiar)          validate_binarios; validate_entradas; validate_niveles; validate_bleachbit ;;
        avisar)                  validate_binarios; validate_entradas; validate_niveles; validate_aviso ;;
        instalar)                validate_entradas; validate_niveles; validate_plantillas ;;
        desinstalar)             validate_plantillas ;;
    esac

    # --- FASE 4: Ejecutar ---------------------------------------------------
    case "${OPT_SUBCOMANDO}" in
        estado)      mostrar_estado ;;
        limpiar)     limpiar "${OPT_APLICAR}" "${OPT_SI}" ;;
        avisar)      avisar ;;
        instalar)    instalar_servicio "${OPT_APLICAR}" ;;
        desinstalar) desinstalar_servicio "${OPT_APLICAR}" ;;
    esac
    return 0
}

main "$@"
