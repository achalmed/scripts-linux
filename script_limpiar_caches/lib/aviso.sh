#!/usr/bin/env bash
# =============================================================================
#  lib/aviso.sh — El aviso temprano: cuánto disco queda libre y cómo se hace ver
# =============================================================================
#
#  Mismo trato que script_alerta_ram le da a la RAM: niveles de más grave a menos, notificación de KDE
#  (notify-send) con urgencia por nivel y sonido del tema Ocean. Dos diferencias, por el dominio:
#    · El disco se llena en horas, no en segundos: no hace falta un proceso vivo, basta un timer que
#      mire cada media hora (CALENDARIO_AVISO). Así no hay nada residente consumiendo RAM.
#    · Por eso tampoco hay estado entre pasadas: el id de la notificación es fijo (NOTIF_ID), y cada
#      aviso reemplaza al anterior en vez de apilarse. Nada se escribe en disco.
# =============================================================================

NIVEL_DESDE=0; NIVEL_SONIDO=""; NIVEL_URGENCIA=""

# --- libre_bytes() ---------------------------------------------------------
# Output: bytes libres en el sistema de archivos donde vive la carpeta de inicio.
libre_bytes() {
    df -B1 --output=avail -- "$HOME" 2>/dev/null | awk 'NR == 2 { print $1 }' || echo 0
}

# --- usado_pct() -----------------------------------------------------------
usado_pct() {
    df --output=pcent -- "$HOME" 2>/dev/null | awk 'NR == 2 { gsub(/[^0-9]/, "", $1); print $1 }' || echo 0
}

# --- elegir_nivel() --------------------------------------------------------
# Arguments: $1 GB libres. Fija NIVEL_* con el primer nivel cuyo umbral se alcanza (NIVELES_DISCO va de
# más grave a menos). Returns: 1 si queda más espacio que UMBRAL_LIBRE_GB (nada que avisar).
elegir_nivel() {
    local libre_gb="$1" nivel desde
    for nivel in "${NIVELES_DISCO[@]}"; do
        IFS='|' read -r desde NIVEL_SONIDO NIVEL_URGENCIA <<<"$nivel"
        if [ "$libre_gb" -le "$desde" ]; then
            NIVEL_DESDE="$desde"
            return 0
        fi
    done
    return 1
}

# --- sonar() ---------------------------------------------------------------
# Arguments: $1 archivo en DIR_SONIDOS («-» para no sonar). paplay usa 0–65536 = 0–100 %; no toca el
# volumen del sistema. En segundo plano para no frenar el aviso.
sonar() {
    local archivo="${DIR_SONIDOS}/$1"
    [ "$1" != - ] || return 0
    [ -f "$archivo" ] || return 0
    command -v paplay &>/dev/null || return 0
    paplay --volume="$(( VOLUMEN * 65536 / 100 ))" "$archivo" &>/dev/null &
    return 0
}

# --- notificar() -----------------------------------------------------------
# Arguments: $1 urgencia, $2 icono, $3 título, $4 cuerpo. Sin sesión gráfica falla en silencio.
notificar() {
    local duracion=()
    command -v notify-send &>/dev/null || return 0
    [ "$1" = normal ] && duracion=(-t "${NOTIF_DURACION_MS}")
    notify-send -r "${NOTIF_ID}" -a "${NOMBRE_APP}" -u "$1" "${duracion[@]}" -i "$2" "$3" "$4" 2>/dev/null || true
    return 0
}

# --- avisar() --------------------------------------------------------------
# Lo que corre el timer del aviso: mira el espacio libre y, si está bajo el umbral, lo hace visible.
# Solo lee: nunca borra ni escribe nada.
avisar() {
    local libre libre_gb pct cuerpo
    libre="$(libre_bytes)"
    libre_gb=$(( libre / 1073741824 ))
    pct="$(usado_pct)"
    if ! elegir_nivel "$libre_gb"; then
        log_ok "disco con $(formato "$libre") libres (${pct}% usado): sobre el umbral de ${UMBRAL_LIBRE_GB} GB."
        return 0
    fi
    log_section "Cachés que se pueden retirar"
    informe
    cuerpo="Quedan $(formato "$libre") libres (${pct}% usado)."$'\n'"Limpiar las cachés liberaría $(formato "$INFORME_TOTAL")."$'\n'"Para hacerlo: limpiar-caches limpiar --aplicar"
    sonar "${NIVEL_SONIDO}"
    notificar "${NIVEL_URGENCIA}" drive-harddisk "Disco casi lleno: $(formato "$libre") libres" "$cuerpo"
    log_warn "disco con $(formato "$libre") libres (${pct}% usado): aviso ${NIVEL_URGENCIA} (nivel ${NIVEL_DESDE} GB)."
    return 0
}

# --- bleachbit_a_mano() ----------------------------------------------------
# Lo que BleachBit puede limpiar y el timer no corre (BLEACHBIT_A_MANO): cuánto liberaría cada grupo y
# por qué queda a mano. Solo lee.
bleachbit_a_mano() {
    local grupo limpiadores motivo bytes n total=0
    [ "${#BLEACHBIT_A_MANO[@]}" -gt 0 ] || return 0
    bleachbit_disponible || return 0
    log_section "BleachBit, lo que el timer no corre"
    for grupo in "${BLEACHBIT_A_MANO[@]}"; do
        IFS='|' read -r limpiadores motivo <<<"$grupo"
        read -r bytes n <<<"$(bleachbit_cifras "$limpiadores")"
        total=$(( total + bytes ))
        log_plain "$(printf '  %-26s %10s  %s' "$limpiadores" "$(formato "$bytes")" "$motivo")"
    done
    log_plain ""
    log_info "a mano liberarían $(formato "$total"): bleachbit --clean <limpiadores> (los de root, con sudo)."
    return 0
}

# --- mostrar_estado() ------------------------------------------------------
mostrar_estado() {
    local libre pct t activo
    libre="$(libre_bytes)"
    pct="$(usado_pct)"
    log_section "Disco"
    log_summary_row "Libre" "$(formato "$libre") (${pct}% usado)"
    if elegir_nivel "$(( libre / 1073741824 ))"; then
        log_summary_row "Aviso" "sí: nivel ${NIVEL_DESDE} GB, urgencia ${NIVEL_URGENCIA}"
    else
        log_summary_row "Aviso" "no (empieza bajo ${UMBRAL_LIBRE_GB} GB libres)"
    fi
    log_section "Cachés que se pueden retirar"
    informe
    bleachbit_a_mano
    log_section "Limpieza periódica"
    for t in "${UNIDAD}.timer:${CALENDARIO}" "${UNIDAD_AVISO}.timer:${CALENDARIO_AVISO}"; do
        if [ -f "$(carpeta_unidades)/${t%%:*}" ]; then
            activo="$(systemctl --user is-enabled "${t%%:*}" 2>/dev/null || echo desconocido)"
            log_summary_row "${t%%:*}" "${activo} · ${t#*:}"
            systemctl --user list-timers "${t%%:*}" --no-pager 2>/dev/null | sed -n '2p' \
                | while read -r linea; do [ -n "$linea" ] && log_plain "    próxima: ${linea}"; done
        else
            log_summary_row "${t%%:*}" "no instalada"
        fi
    done
    if [ ! -f "$(carpeta_unidades)/${UNIDAD}.timer" ]; then
        log_skip "para activarla: main.sh instalar --aplicar"
    fi
    return 0
}
