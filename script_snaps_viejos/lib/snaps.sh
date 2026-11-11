#!/usr/bin/env bash
# =============================================================================
#  lib/snaps.sh — Las revisiones viejas: cuáles son, cuánto ocupan, retirarlas
# =============================================================================
#
#  Una revisión vieja es una fila de «snap list --all» cuya columna Notes (la última) dice «disabled»
#  (sola o con otras: «base,disabled»). Su archivo es CARPETA_SNAPS/<nombre>_<revisión>.snap.
# =============================================================================

# --- revisiones_viejas() ---------------------------------------------------
# Output: «nombre revisión» por línea (nada si no hay). Lee la salida de snap list --all de stdin
# si se le pasa «-» (así se prueba sin snapd).
revisiones_viejas() {
    if [ "${1:-}" = - ]; then cat; else snap list --all; fi \
        | awk 'NR > 1 && $NF ~ /(^|,)disabled(,|$)/ { print $1, $3 }'
}

# --- bytes_de() ------------------------------------------------------------
# Arguments: $1 nombre, $2 revisión. Output: bytes del .snap (0 si no se puede leer).
bytes_de() {
    stat -c %s "${CARPETA_SNAPS}/${1}_${2}.snap" 2>/dev/null || echo 0
}

# --- mostrar_viejas() ------------------------------------------------------
# Lista cada revisión vieja con su tamaño y el total. Devuelve en VIEJAS_N cuántas hay.
mostrar_viejas() {
    local nombre rev bytes total=0
    VIEJAS_N=0
    while read -r nombre rev; do
        [ -n "$nombre" ] || continue
        bytes="$(bytes_de "$nombre" "$rev")"
        total=$((total + bytes))
        VIEJAS_N=$((VIEJAS_N + 1))
        log_plain "$(printf '  %-22s revisión %-8s %6s MB' "$nombre" "$rev" "$((bytes / 1048576))")"
    done < <(revisiones_viejas)
    if [ "$VIEJAS_N" -eq 0 ]; then
        log_ok "no hay revisiones viejas."
    else
        log_info "${VIEJAS_N} revisiones viejas, $((total / 1048576)) MB en ${CARPETA_SNAPS}."
    fi
    return 0
}

# --- mostrar_estado() ------------------------------------------------------
mostrar_estado() {
    log_section "Revisiones viejas de los snaps"
    mostrar_viejas
    log_section "Limpieza periódica (${UNIDAD}.timer)"
    if [ -f "${CARPETA_UNIDADES}/${UNIDAD}.timer" ]; then
        log_info "instalada: $(systemctl is-enabled "${UNIDAD}.timer" 2>/dev/null || echo desconocido), calendario ${CALENDARIO}."
        systemctl list-timers "${UNIDAD}.timer" --no-pager 2>/dev/null | sed -n '2p' | while read -r linea; do log_plain "  próxima: ${linea}"; done
    else
        log_skip "no instalada. Para activarla: main.sh instalar --aplicar"
    fi
    return 0
}

# --- limpiar() -------------------------------------------------------------
# Arguments: $1 aplicar (true/false), $2 sin preguntar (true/false).
limpiar() {
    local aplicar="$1" si="$2" respuesta
    log_section "Retirar las revisiones viejas"
    mostrar_viejas
    [ "$VIEJAS_N" -gt 0 ] || return 0
    if [ "$aplicar" != true ]; then
        log_info "simulación: no se tocó nada. Para retirarlas: main.sh limpiar --aplicar (pide sudo)."
        return 0
    fi
    if [ "$si" != true ]; then
        if [ ! -t 0 ]; then
            log_error "sin terminal no se pregunta: use --si para confirmar."
            exit 2
        fi
        read -r -p "¿Retirar estas ${VIEJAS_N} revisiones? [s/N] " respuesta
        case "$respuesta" in s|S|si|sí|Si|Sí) ;; *) log_skip "cancelado."; return 0 ;; esac
    fi
    sudo sh "${SCRIPT_DIR}/systemd/snaps-viejos-limpiar.sh"
    return 0
}
