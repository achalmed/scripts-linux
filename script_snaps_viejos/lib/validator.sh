#!/usr/bin/env bash
# =============================================================================
#  lib/validator.sh — Dependencias y entorno
# =============================================================================
#
#  Falla rápido si falta algo que el subcomando necesita (exit 5 = dependencia).
# =============================================================================

# --- validate_snap() -------------------------------------------------------
validate_snap() {
    if ! command -v snap &>/dev/null; then
        log_error "falta «snap» en PATH: este equipo no usa snapd."
        exit 5
    fi
    return 0
}

# --- validate_aplicar() ----------------------------------------------------
# Lo que escribe en el sistema necesita sudo y systemd del sistema.
validate_aplicar() {
    local bin
    for bin in sudo systemctl install; do
        if ! command -v "$bin" &>/dev/null; then
            log_error "falta «$bin» en PATH."
            exit 5
        fi
    done
    return 0
}

# --- validate_plantillas() -------------------------------------------------
validate_plantillas() {
    local f
    for f in "${UNIDAD}.service.in" "${UNIDAD}.timer.in" "snaps-viejos-limpiar.sh"; do
        if [ ! -f "${SCRIPT_DIR}/systemd/${f}" ]; then
            log_error "no existe ${SCRIPT_DIR}/systemd/${f}."
            exit 5
        fi
    done
    return 0
}
