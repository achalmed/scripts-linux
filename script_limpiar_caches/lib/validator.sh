#!/usr/bin/env bash
# =============================================================================
#  lib/validator.sh — Dependencias, entorno y coherencia de la configuración
# =============================================================================
#
#  Falla rápido si falta algo que el subcomando necesita (exit 5 = dependencia).
# =============================================================================

# --- validate_entradas() ---------------------------------------------------
# Cada línea de ENTRADAS debe tener los siete campos y un tipo conocido, y ninguna ruta puede caer en
# NUNCA: una entrada mal escrita se descubre aquí y no cuando el timer ya borró algo.
validate_entradas() {
    local entrada id tipo ruta dias mb_min opcion resto falta=0
    if [ "${#ENTRADAS[@]}" -eq 0 ]; then
        log_error "ENTRADAS está vacía en config.sh: no hay nada que limpiar."
        exit 5
    fi
    for entrada in "${ENTRADAS[@]}"; do
        IFS='|' read -r id tipo ruta dias mb_min opcion resto <<<"$entrada"
        if [ -z "$id" ] || [ -z "$tipo" ] || [ -z "$ruta" ] || [ -z "$resto" ]; then
            log_error "entrada mal escrita en config.sh (se esperan siete campos): ${entrada}"
            falta=1; continue
        fi
        case "$tipo" in
            contenido|versiones|flatpak|papelera|bleachbit) ;;
            *) log_error "tipo desconocido «${tipo}» en la entrada ${id} (contenido · versiones · flatpak · papelera · bleachbit)."; falta=1 ;;
        esac
        case "$dias" in ''|*[!0-9]*) log_error "«dias» no es un número en la entrada ${id}: ${dias}"; falta=1 ;; esac
        case "$mb_min" in ''|*[!0-9]*) log_error "«mb_min» no es un número en la entrada ${id}: ${mb_min}"; falta=1 ;; esac
        # flatpak y bleachbit no llevan ruta: la suya la decide la herramienta (ver BLEACHBIT_EXCEPTO)
        if [ "$tipo" != flatpak ] && [ "$tipo" != bleachbit ] && protegida "$ruta"; then
            log_error "la entrada ${id} apunta a ${ruta}, que la lista NUNCA de config.sh protege (${NUNCA_MOTIVO})."
            falta=1
        fi
    done
    [ "$falta" -eq 0 ] || exit 5
    return 0
}

# --- validate_niveles() ----------------------------------------------------
# El último nivel de NIVELES_DISCO debe empezar en UMBRAL_LIBRE_GB y cada sonido declarado debe existir.
validate_niveles() {
    local nivel desde sonido ultimo falta=0
    if [ "${#NIVELES_DISCO[@]}" -eq 0 ]; then
        log_error "NIVELES_DISCO está vacía en config.sh: el aviso no tendría umbral."
        exit 5
    fi
    ultimo="${NIVELES_DISCO[$(( ${#NIVELES_DISCO[@]} - 1 ))]}"
    IFS='|' read -r desde _ _ <<<"$ultimo"
    if [ "$desde" != "${UMBRAL_LIBRE_GB}" ]; then
        log_error "el último nivel de NIVELES_DISCO empieza en ${desde} GB y UMBRAL_LIBRE_GB es ${UMBRAL_LIBRE_GB}."
        falta=1
    fi
    for nivel in "${NIVELES_DISCO[@]}"; do
        IFS='|' read -r desde sonido _ <<<"$nivel"
        if [ "$sonido" != - ] && [ ! -f "${DIR_SONIDOS}/${sonido}" ]; then
            log_warn "no existe el sonido ${DIR_SONIDOS}/${sonido} (revisa NIVELES_DISCO en config.sh): ese nivel avisará sin sonido."
        fi
    done
    [ "$falta" -eq 0 ] || exit 5
    return 0
}

# --- validate_binarios() --------------------------------------------------
# du, find y df son de coreutils y findutils: sin ellos no hay ni medición. notify-send y paplay solo
# hacen falta para el aviso, y su ausencia no debe impedir la limpieza: se avisa y se sigue.
validate_binarios() {
    local bin
    for bin in du find df; do
        if ! command -v "$bin" &>/dev/null; then
            log_error "falta «$bin» en PATH."
            exit 5
        fi
    done
    return 0
}

# --- validate_aviso() ------------------------------------------------------
validate_aviso() {
    if ! command -v notify-send &>/dev/null; then
        log_warn "falta «notify-send»: el aviso se verá solo en la salida y en el journal, no en pantalla."
    fi
    if ! command -v paplay &>/dev/null; then
        log_warn "falta «paplay»: el aviso no sonará."
    fi
    return 0
}

# --- validate_bleachbit() --------------------------------------------------
# La entrada «bleachbit» delega en una herramienta externa. Si no está, se avisa y se sigue: las otras
# nueve entradas no dependen de ella. El aviso solo sale si alguna entrada la pide.
validate_bleachbit() {
    local entrada tipo
    for entrada in "${ENTRADAS[@]}"; do
        IFS='|' read -r _ tipo _ _ _ _ _ <<<"$entrada"
        [ "$tipo" = bleachbit ] || continue
        if ! command -v bleachbit &>/dev/null; then
            log_warn "falta «bleachbit»: la entrada que delega en él no hará nada (apt install bleachbit)."
        elif [ ! -f "${DIR_CONFIG}/bleachbit/bleachbit.ini" ]; then
            log_warn "BleachBit no tiene ${DIR_CONFIG}/bleachbit/bleachbit.ini: ábrelo una vez para que lo cree."
        fi
        return 0
    done
    return 0
}

# --- validate_plantillas() -------------------------------------------------
validate_plantillas() {
    local f
    for f in "${UNIDAD}.service.in" "${UNIDAD}.timer.in" "${UNIDAD_AVISO}.service.in" "${UNIDAD_AVISO}.timer.in"; do
        if [ ! -f "${SCRIPT_DIR}/systemd/${f}" ]; then
            log_error "no existe ${SCRIPT_DIR}/systemd/${f}."
            exit 5
        fi
    done
    if ! command -v systemctl &>/dev/null; then
        log_error "falta systemctl: las unidades solo se instalan con systemd."
        exit 5
    fi
    return 0
}
