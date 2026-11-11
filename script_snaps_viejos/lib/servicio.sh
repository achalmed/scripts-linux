#!/usr/bin/env bash
# =============================================================================
#  lib/servicio.sh — Instalar y desinstalar el timer del sistema
# =============================================================================
#
#  snap remove exige root, así que el timer es del sistema (no de usuario). Para que root no ejecute nada de
#  una carpeta del usuario, el ayudante se COPIA a AYUDANTE y la unidad apunta a esa copia; las unidades se
#  renderizan desde systemd/*.in con los valores de config.sh. Sin --aplicar solo se muestra lo que se haría.
# =============================================================================

# --- renderizar() ----------------------------------------------------------
# Arguments: $1 plantilla (.in). Output: la unidad con los valores puestos.
renderizar() {
    sed -e "s|@AYUDANTE@|${AYUDANTE}|g" -e "s|@CALENDARIO@|${CALENDARIO}|g" -e "s|@RETRASO_AZAR@|${RETRASO_AZAR}|g" "$1"
}

# --- instalar_servicio() ---------------------------------------------------
# Arguments: $1 aplicar (true/false).
instalar_servicio() {
    local aplicar="$1" tmp t
    log_section "Instalar ${UNIDAD}.timer (${CALENDARIO})"
    if [ "$aplicar" != true ]; then
        log_info "simulación: copiaría el ayudante a ${AYUDANTE}, escribiría ${CARPETA_UNIDADES}/${UNIDAD}.service y .timer"
        log_info "y haría «sudo systemctl enable --now ${UNIDAD}.timer». Las unidades:"
        for t in service timer; do
            log_plain ""
            renderizar "${SCRIPT_DIR}/systemd/${UNIDAD}.${t}.in"
        done
        log_plain ""
        log_info "para hacerlo: main.sh instalar --aplicar (pide sudo)"
        return 0
    fi
    tmp="$(mktemp -d)"
    renderizar "${SCRIPT_DIR}/systemd/${UNIDAD}.service.in" > "${tmp}/${UNIDAD}.service"
    renderizar "${SCRIPT_DIR}/systemd/${UNIDAD}.timer.in" > "${tmp}/${UNIDAD}.timer"
    sudo install -D -m 755 "${SCRIPT_DIR}/systemd/snaps-viejos-limpiar.sh" "${AYUDANTE}"
    sudo install -m 644 "${tmp}/${UNIDAD}.service" "${tmp}/${UNIDAD}.timer" "${CARPETA_UNIDADES}/"
    rm -rf "$tmp"
    sudo systemctl daemon-reload
    sudo systemctl enable --now "${UNIDAD}.timer"
    log_ok "instalado: ${UNIDAD}.timer (${CALENDARIO}); su salida, en «journalctl -u ${UNIDAD}»."
    return 0
}

# --- desinstalar_servicio() ------------------------------------------------
# Arguments: $1 aplicar (true/false).
desinstalar_servicio() {
    local aplicar="$1"
    log_section "Desinstalar ${UNIDAD}.timer"
    if [ ! -f "${CARPETA_UNIDADES}/${UNIDAD}.timer" ] && [ ! -f "${AYUDANTE}" ]; then
        log_skip "no está instalado."
        return 0
    fi
    if [ "$aplicar" != true ]; then
        log_info "simulación: detendría ${UNIDAD}.timer y borraría sus unidades y ${AYUDANTE}. Para hacerlo: main.sh desinstalar --aplicar"
        return 0
    fi
    sudo systemctl disable --now "${UNIDAD}.timer" || true
    sudo rm -f "${CARPETA_UNIDADES}/${UNIDAD}.service" "${CARPETA_UNIDADES}/${UNIDAD}.timer" "${AYUDANTE}"
    sudo systemctl daemon-reload
    log_ok "desinstalado"
    return 0
}
