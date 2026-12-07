#!/usr/bin/env bash
# =============================================================================
#  lib/servicio.sh — Instalar y desinstalar los dos timers de usuario
# =============================================================================
#
#  Son dos pares de unidades: UNIDAD (la limpieza, semanal, con retraso al azar) y UNIDAD_AVISO (el
#  aviso de disco, cada media hora, que solo lee). De usuario, porque todo lo que se limpia es de la
#  carpeta de inicio y nada pide root.
#
#  Las unidades se renderizan desde systemd/*.in. La ruta de la suite entra como `%h/<relativa>`, el
#  especificador de systemd para la carpeta de inicio: ninguna unidad escribe la ruta literal (N 5.1 y
#  5.3). Si la suite viviera fuera de la carpeta de inicio se escribiría su ruta absoluta y se avisa.
# =============================================================================

# --- carpeta_unidades() ----------------------------------------------------
carpeta_unidades() {
    echo "${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
}

# --- suite_con_especificador() ---------------------------------------------
# Output: la ruta de la suite como la escribe la unidad: «%h/Documents/…» si cuelga de la carpeta de
# inicio; su ruta absoluta si no (y entonces avisa, porque la unidad deja de ser portable).
suite_con_especificador() {
    local casa
    casa="${HOME%/}"
    if [ "${SCRIPT_DIR#"${casa}"/}" != "${SCRIPT_DIR}" ]; then
        echo "%h/${SCRIPT_DIR#"${casa}"/}"
    else
        log_warn "la suite no cuelga de la carpeta de inicio: la unidad llevará su ruta absoluta."
        echo "${SCRIPT_DIR}"
    fi
}

# --- renderizar() ----------------------------------------------------------
# Arguments: $1 plantilla (.in). Output: la unidad con los valores de config.sh puestos.
renderizar() {
    sed -e "s|@SUITE@|$(suite_con_especificador)|g" \
        -e "s|@CALENDARIO@|${CALENDARIO}|g" \
        -e "s|@RETRASO_AZAR@|${RETRASO_AZAR}|g" \
        -e "s|@CALENDARIO_AVISO@|${CALENDARIO_AVISO}|g" \
        -e "s|@RETRASO_AZAR_AVISO@|${RETRASO_AZAR_AVISO}|g" \
        -e "s|@UMBRAL_LIBRE_GB@|${UMBRAL_LIBRE_GB}|g" \
        "$1"
}

# --- unidades() ------------------------------------------------------------
# Output: el nombre de cada unidad que se instala, una por línea.
unidades() {
    printf '%s\n' "${UNIDAD}.service" "${UNIDAD}.timer" "${UNIDAD_AVISO}.service" "${UNIDAD_AVISO}.timer"
}

# --- instalar_servicio() ---------------------------------------------------
# Arguments: $1 aplicar (true/false).
instalar_servicio() {
    local aplicar="$1" destino unidad
    destino="$(carpeta_unidades)"
    log_section "Instalar ${UNIDAD}.timer (${CALENDARIO}) y ${UNIDAD_AVISO}.timer (${CALENDARIO_AVISO})"
    if [ "$aplicar" != true ]; then
        log_info "simulación: escribiría en ${destino} las cuatro unidades y haría"
        log_info "«systemctl --user enable --now ${UNIDAD}.timer ${UNIDAD_AVISO}.timer». Las unidades:"
        while IFS= read -r unidad; do
            log_plain ""
            renderizar "${SCRIPT_DIR}/systemd/${unidad}.in"
        done < <(unidades)
        log_plain ""
        log_info "para hacerlo: main.sh instalar --aplicar"
        return 0
    fi
    mkdir -p "$destino"
    while IFS= read -r unidad; do
        renderizar "${SCRIPT_DIR}/systemd/${unidad}.in" > "${destino}/${unidad}"
    done < <(unidades)
    systemctl --user daemon-reload
    systemctl --user enable --now "${UNIDAD}.timer" "${UNIDAD_AVISO}.timer"
    log_ok "instalado: ${UNIDAD}.timer (${CALENDARIO}) y ${UNIDAD_AVISO}.timer (${CALENDARIO_AVISO})."
    log_info "compruébalo con «systemctl --user list-timers»; su salida, en «journalctl --user -u ${UNIDAD}»."
    return 0
}

# --- desinstalar_servicio() ------------------------------------------------
# Arguments: $1 aplicar (true/false).
desinstalar_servicio() {
    local aplicar="$1" destino unidad puesto=0
    destino="$(carpeta_unidades)"
    log_section "Desinstalar ${UNIDAD} y ${UNIDAD_AVISO}"
    while IFS= read -r unidad; do
        [ -f "${destino}/${unidad}" ] && puesto=1
    done < <(unidades)
    if [ "$puesto" -eq 0 ]; then
        log_skip "no está instalado (${destino} no tiene sus unidades)."
        return 0
    fi
    if [ "$aplicar" != true ]; then
        log_info "simulación: detendría los dos timers y borraría sus cuatro unidades de ${destino}."
        log_info "para hacerlo: main.sh desinstalar --aplicar"
        return 0
    fi
    systemctl --user disable --now "${UNIDAD}.timer" "${UNIDAD_AVISO}.timer" || true
    while IFS= read -r unidad; do
        rm -f "${destino}/${unidad}"
    done < <(unidades)
    systemctl --user daemon-reload
    log_ok "desinstalado"
    return 0
}
