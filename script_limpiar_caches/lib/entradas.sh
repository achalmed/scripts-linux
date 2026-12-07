#!/usr/bin/env bash
# =============================================================================
#  lib/entradas.sh — Qué ocupa cada caché, qué se puede retirar y cómo se retira
# =============================================================================
#
#  Una entrada de ENTRADAS (config.sh) se resuelve en una lista de candidatos: las rutas concretas que
#  se borrarían. De ahí salen los bytes que liberaría y, con --aplicar, lo que se borra. Dos umbrales
#  por entrada deciden si se actúa: `dias` (solo lo que no se toca desde hace tanto) y `mb_min` (solo
#  si la entrada ocupa hoy al menos eso).
#
#  El guardia protegida() mira en los dos sentidos: refusa una ruta que esté DENTRO de una carpeta de
#  NUNCA y también una que CONTENGA una de ellas. La segunda dirección es la que de verdad protege:
#  ${DIR_CLAUDE} parece una caché y dentro vive Partitions, con las sesiones del navegador.
# =============================================================================

NUNCA_MOTIVO=""

# --- normalizar() ----------------------------------------------------------
# Arguments: $1 ruta. Output: la ruta sin barra final (y sin barras dobles), para comparar prefijos.
normalizar() {
    local r="$1"
    while [ "${r}" != "${r%//}" ]; do r="${r%/}"; done
    r="${r%/}"
    echo "${r:-/}"
}

# --- protegida() -----------------------------------------------------------
# Arguments: $1 ruta. Returns: 0 si NUNCA la cubre (y deja el motivo en NUNCA_MOTIVO), 1 si no.
# Protege en los dos sentidos: la ruta dentro de una protegida, y la protegida dentro de la ruta.
protegida() {
    local ruta nunca
    ruta="$(normalizar "$1")"
    NUNCA_MOTIVO=""
    for nunca in "${NUNCA[@]}"; do
        nunca="$(normalizar "$nunca")"
        [ -n "$nunca" ] && [ "$nunca" != / ] || continue
        if [ "$ruta" = "$nunca" ] || [ "${ruta#"${nunca}"/}" != "$ruta" ] || [ "${nunca#"${ruta}"/}" != "$nunca" ]; then
            NUNCA_MOTIVO="$nunca"
            return 0
        fi
    done
    return 1
}

# --- insensata() -----------------------------------------------------------
# Arguments: $1 ruta. Returns: 0 si borrarla sería un disparate (la raíz, la carpeta de inicio, menos de
# tres segmentos o una ruta relativa). Última red tras protegida(): un `rm -rf` no se lanza a ciegas.
insensata() {
    local ruta segmentos
    ruta="$(normalizar "$1")"
    case "$ruta" in /) return 0 ;; /*) ;; *) return 0 ;; esac
    [ "$ruta" != "$(normalizar "$HOME")" ] || return 0
    segmentos="${ruta//[!\/]/}"
    [ "${#segmentos}" -ge 3 ] || return 0
    return 1
}

# --- bytes_de() ------------------------------------------------------------
# Arguments: $1 ruta. Output: bytes que ocupa EN DISCO (0 si no se puede leer).
# Bloques (`--block-size=1`) y no tamaño aparente (`-b`): la pregunta es cuánto disco se recupera, y
# una imagen de máquina virtual qcow2 es dispersa (aparenta 300 GB y ocupa 20). Con `-b` la suite
# prometería un espacio que no existe.
bytes_de() {
    du -s --block-size=1 -- "$1" 2>/dev/null | awk 'END { print ($1 == "" ? 0 : $1) }'
}

# --- bytes_de_lista() ------------------------------------------------------
# Input (stdin): una ruta por línea. Output: bytes que ocupan en disco entre todas (0 si está vacía).
# Va por `du --files0-from=-` y no por argumentos: la papelera puede tener miles de nombres y con
# espacios. Un nombre con un salto de línea dentro no se cuenta (ver «Límite honesto» del README).
bytes_de_lista() {
    tr '\n' '\0' | du -sc --block-size=1 --files0-from=- 2>/dev/null | awk 'END { print ($1 == "" ? 0 : $1) }'
}

# --- formato() -------------------------------------------------------------
# Arguments: $1 bytes. Output: «1,4 GB», «320 MB» o «12 kB», con la coma decimal del español.
formato() {
    local b="${1:-0}"
    if [ "$b" -ge 1073741824 ]; then
        printf '%d,%d GB' "$(( b / 1073741824 ))" "$(( b % 1073741824 * 10 / 1073741824 ))"
    elif [ "$b" -ge 1048576 ]; then
        printf '%d MB' "$(( b / 1048576 ))"
    elif [ "$b" -ge 1024 ]; then
        printf '%d kB' "$(( b / 1024 ))"
    else
        printf '%d B' "$b"
    fi
}

# --- flatpak_instalacion() -------------------------------------------------
# Arguments: $1 user|system. Output: la carpeta de esa instalación. Returns: 1 si no existe.
# Preguntar a flatpak por una instalación que no existe la CREA (y entonces la simulación escribiría):
# por eso se comprueba antes la carpeta y, si no está, no hay runtimes sin usar que buscar.
flatpak_instalacion() {
    local dir
    case "$1" in
        user)   dir="${XDG_DATA_HOME:-${HOME}/.local/share}/flatpak" ;;
        system) dir="/var/lib/flatpak" ;;
        *)      return 1 ;;
    esac
    [ -d "$dir" ] || return 1
    echo "$dir"
}

# --- flatpak_sin_usar() ----------------------------------------------------
# Arguments: $1 instalaciones separadas por coma (user, system). Output: un id de runtime por línea.
# No hay «--dry-run»: se lanza la desinstalación interactiva respondiendo «n», que solo lista y aborta.
flatpak_sin_usar() {
    local inst
    command -v flatpak &>/dev/null || return 0
    for inst in ${1//,/ }; do
        flatpak_instalacion "$inst" >/dev/null || continue
        printf 'n\nn\nn\n' | flatpak uninstall --unused "--${inst}" 2>/dev/null \
            | awk '$0 ~ /^[[:space:]]*[0-9]+\.[[:space:]]+\[/ { print $3 }'
    done
}

# --- flatpak_bytes() -------------------------------------------------------
# Arguments: $1… ids de runtime. Output: bytes, con el tamaño instalado que informa flatpak (decimal).
flatpak_bytes() {
    local ids
    [ "$#" -gt 0 ] || { echo 0; return 0; }
    command -v flatpak &>/dev/null || { echo 0; return 0; }
    ids=" $(printf '%s\n' "$@" | sort -u | tr '\n' ' ')"
    flatpak list --columns=application,size 2>/dev/null \
        | awk -F'\t' -v ids="$ids" 'index(ids, " " $1 " ") {
            n = $2 + 0
            u = $2; sub(/^[0-9.,]+[[:space:]]*/, "", u)
            if (u ~ /^k/) n *= 1000
            else if (u ~ /^M/) n *= 1000000
            else if (u ~ /^G/) n *= 1000000000
            total += n
        } END { printf "%d\n", total + 0 }'
}

# --- bleachbit_disponible() ------------------------------------------------
# Returns: 0 si bleachbit está instalado y ya tiene su archivo de configuración.
# Preguntarle en seco ESCRIBE ese archivo si no existe (igual que flatpak con su instalación), y la
# simulación no debe escribir nada; además, si nunca se abrió no hay nada configurado que limpiar.
bleachbit_disponible() {
    command -v bleachbit &>/dev/null || return 1
    [ -f "${DIR_CONFIG}/bleachbit/bleachbit.ini" ] || return 1
    return 0
}

# --- bleachbit_excepto() ---------------------------------------------------
# Output: los --except que pide BLEACHBIT_EXCEPTO (la lista NUNCA no alcanza a los limpiadores de
# BleachBit: sus rutas las decide él, así que las exclusiones de esta entrada son las suyas).
bleachbit_excepto() {
    local limpiador
    for limpiador in ${BLEACHBIT_EXCEPTO//,/ }; do
        [ -n "$limpiador" ] && printf '%s\n' "--except=${limpiador}"
    done
    return 0
}

# --- bleachbit_cifras() ----------------------------------------------------
# Arguments: $1 limpiadores separados por coma. Output: «bytes archivos» de su previsualización, que
# no borra nada. BleachBit escribe los tamaños con unidad (552.5MB, 4.1kB, 1.2GiB): se pasan a bytes
# aquí, decimales o binarias según cómo esté configurado.
bleachbit_cifras() {
    local -a excepto=()
    bleachbit_disponible || { echo "0 0"; return 0; }
    while IFS= read -r linea; do [ -n "$linea" ] && excepto+=("$linea"); done < <(bleachbit_excepto)
    bleachbit --preview "${excepto[@]}" ${1//,/ } 2>/dev/null | awk '
        function bytes(s,    n, u) {
            n = s + 0
            u = s; sub(/^[0-9.,]+[[:space:]]*/, "", u)
            if (u ~ /^[kK]i/) n *= 1024
            else if (u ~ /^Mi/) n *= 1048576
            else if (u ~ /^Gi/) n *= 1073741824
            else if (u ~ /^Ti/) n *= 1099511627776
            else if (u ~ /^[kK]/) n *= 1000
            else if (u ~ /^M/) n *= 1000000
            else if (u ~ /^G/) n *= 1000000000
            else if (u ~ /^T/) n *= 1000000000000
            return n
        }
        /^Disk space to be recovered:/ { tam = bytes($NF) }
        /^Files to be deleted:/        { n = $NF + 0 }
        END { printf "%d %d\n", tam + 0, n + 0 }'
}

# --- candidatos() ----------------------------------------------------------
# Arguments: $1 tipo, $2 ruta, $3 dias, $4 opcion. Output: una ruta (o un id de flatpak) por línea.
# `find -mtime +N` es «más de N días»: para «al menos `dias` días» se pide +(dias-1).
candidatos() {
    local tipo="$1" ruta="$2" dias="$3" opcion="$4" guardar
    case "$tipo" in
        contenido)
            [ -d "$ruta" ] || return 0
            if [ "$dias" -gt 0 ]; then
                find "$ruta" -mindepth 1 -maxdepth 1 -name "$opcion" -mtime "+$(( dias - 1 ))" -print 2>/dev/null
            else
                find "$ruta" -mindepth 1 -maxdepth 1 -name "$opcion" -print 2>/dev/null
            fi
            ;;
        versiones)
            [ -d "$ruta" ] || return 0
            guardar="${opcion:-1}"
            case "$guardar" in ''|*[!0-9]*) guardar=1 ;; esac
            # solo carpetas: un paquete por versión es una carpeta, y al lado puede haber archivos de
            # control de la aplicación (.sdk-version) que no son versiones y no se tocan
            # las carpetas de más nueva a más vieja; las `guardar` primeras se conservan
            find "$ruta" -mindepth 1 -maxdepth 1 -type d -printf '%T@\t%p\n' 2>/dev/null \
                | sort -rn | tail -n "+$(( guardar + 1 ))" | cut -f2-
            ;;
        papelera)
            # la antigüedad se mide en el archivo .trashinfo, que se escribe al tirar algo: el mtime de
            # lo tirado es el del archivo original y no dice cuándo se borró
            [ -d "${ruta}/info" ] || return 0
            if [ "$dias" -gt 0 ]; then
                find "${ruta}/info" -mindepth 1 -maxdepth 1 -name '*.trashinfo' -mtime "+$(( dias - 1 ))" -print 2>/dev/null
            else
                find "${ruta}/info" -mindepth 1 -maxdepth 1 -name '*.trashinfo' -print 2>/dev/null
            fi
            ;;
        flatpak)
            flatpak_sin_usar "$opcion"
            ;;
    esac
    return 0
}

# --- papelera_pareja() -----------------------------------------------------
# Arguments: $1 ruta de la papelera, $2 archivo .trashinfo. Output: lo tirado y su .trashinfo.
papelera_pareja() {
    local base
    base="$(basename "$2")"
    base="${base%.trashinfo}"
    printf '%s\n' "$2"
    [ -e "${1}/files/${base}" ] && printf '%s\n' "${1}/files/${base}"
    return 0
}

# --- revisar_entrada() -----------------------------------------------------
# Arguments: $1 línea de ENTRADAS. Deja el resultado en las E_* y devuelve 0 si hay algo que retirar.
#   E_ID E_TIPO E_RUTA E_QUE   lo declarado
#   E_OCUPA    bytes que ocupa la entrada hoy
#   E_LIBERA   bytes que se liberarían
#   E_N        cuántos candidatos
#   E_MOTIVO   por qué no se actúa (vacío si sí se actúa)
#   E_LISTA    los candidatos, uno por línea (vacío si no se actúa)
revisar_entrada() {
    local dias mb_min opcion lista info
    IFS='|' read -r E_ID E_TIPO E_RUTA dias mb_min opcion E_QUE <<<"$1"
    E_OCUPA=0; E_LIBERA=0; E_N=0; E_MOTIVO=""; E_LISTA=""

    if [ "$E_TIPO" = bleachbit ]; then
        # BleachBit no tiene umbral de antigüedad: el campo `dias` de esta entrada no se usa
        if ! bleachbit_disponible; then
            E_MOTIVO="BleachBit no está instalado o nunca se abrió (no tiene su bleachbit.ini)"
            return 1
        fi
        read -r E_LIBERA E_N <<<"$(bleachbit_cifras "$opcion")"
        E_OCUPA="$E_LIBERA"
        if [ "${E_N:-0}" -eq 0 ]; then
            E_MOTIVO="nada que retirar"
            return 1
        fi
        if [ "$mb_min" -gt 0 ] && [ "$E_OCUPA" -lt $(( mb_min * 1048576 )) ]; then
            E_MOTIVO="liberaría $(formato "$E_OCUPA"), menos del mínimo de ${mb_min} MB"
            E_LIBERA=0
            return 1
        fi
        E_LISTA="$opcion"
        return 0
    fi
    if [ "$E_TIPO" = flatpak ]; then
        lista="$(candidatos "$E_TIPO" "$E_RUTA" "$dias" "$opcion")"
    elif [ ! -d "$E_RUTA" ]; then
        E_MOTIVO="no existe (todavía no se llenó)"
        return 1
    else
        E_OCUPA="$(bytes_de "$E_RUTA")"
        lista="$(candidatos "$E_TIPO" "$E_RUTA" "$dias" "$opcion")"
    fi

    if [ -z "$lista" ]; then
        E_MOTIVO="nada que retirar"
        return 1
    fi
    E_N="$(printf '%s\n' "$lista" | grep -c .)"

    if [ "$E_TIPO" = papelera ]; then
        # cada .trashinfo arrastra lo tirado que describe: se borran los dos
        local pareja=""
        while IFS= read -r info; do
            [ -n "$info" ] || continue
            pareja+="$(papelera_pareja "$E_RUTA" "$info")"$'\n'
        done <<<"$lista"
        lista="${pareja%$'\n'}"
    fi
    if [ "$E_TIPO" = flatpak ]; then
        local -a refs=()
        while IFS= read -r info; do [ -n "$info" ] && refs+=("$info"); done <<<"$lista"
        E_LIBERA="$(flatpak_bytes "${refs[@]}")"
        E_OCUPA="$E_LIBERA"
    else
        E_LIBERA="$(printf '%s\n' "$lista" | bytes_de_lista)"
    fi

    if [ "$mb_min" -gt 0 ] && [ "$E_OCUPA" -lt $(( mb_min * 1048576 )) ]; then
        E_MOTIVO="ocupa $(formato "$E_OCUPA"), menos del mínimo de ${mb_min} MB"
        E_LIBERA=0
        return 1
    fi
    E_LISTA="$lista"
    return 0
}

# --- retirar_entrada() -----------------------------------------------------
# Arguments: $1 línea de ENTRADAS (ya revisada), con E_* puestas. Borra lo que E_LISTA dice.
retirar_entrada() {
    local ruta opcion fallos=0
    if [ "$E_TIPO" = bleachbit ]; then
        local -a excepto=()
        while IFS= read -r ruta; do [ -n "$ruta" ] && excepto+=("$ruta"); done < <(bleachbit_excepto)
        if bleachbit --clean "${excepto[@]}" ${E_LISTA//,/ } >/dev/null 2>&1; then
            log_ok "${E_ID}: BleachBit retiró ${E_N} archivo(s), $(formato "$E_LIBERA") liberados."
            return 0
        fi
        log_warn "${E_ID}: BleachBit falló; queda para el próximo pase."
        return 1
    fi
    if [ "$E_TIPO" = flatpak ]; then
        IFS='|' read -r _ _ _ _ _ opcion _ <<<"$1"
        for ruta in ${opcion//,/ }; do
            flatpak_instalacion "$ruta" >/dev/null || continue
            flatpak uninstall --unused --noninteractive -y "--${ruta}" >/dev/null 2>&1 \
                || { log_warn "flatpak no pudo retirar los runtimes de la instalación «${ruta}»."; fallos=1; }
        done
        [ "$fallos" -eq 0 ] || return 1
        log_ok "${E_ID}: runtimes sin usar retirados ($(formato "$E_LIBERA"))."
        return 0
    fi
    while IFS= read -r ruta; do
        [ -n "$ruta" ] || continue
        if protegida "$ruta"; then
            log_warn "no toco ${ruta}: la protege ${NUNCA_MOTIVO} (NUNCA en config.sh)."
            fallos=1; continue
        fi
        if insensata "$ruta"; then
            log_warn "no toco ${ruta}: no es una ruta sobre la que borrar sea sensato."
            fallos=1; continue
        fi
        rm -rf -- "$ruta" || { log_warn "no se pudo borrar ${ruta}."; fallos=1; }
    done <<<"$E_LISTA"
    if [ "$fallos" -eq 0 ]; then
        log_ok "${E_ID}: ${E_N} elemento(s), $(formato "$E_LIBERA") liberados."
    else
        log_warn "${E_ID}: quedó algo sin retirar; se verá en el próximo pase."
    fi
    return "$fallos"
}

# --- informe() -------------------------------------------------------------
# Recorre ENTRADAS, imprime una línea por entrada y deja el total en INFORME_TOTAL y las que actuarían
# en INFORME_N. Solo lee.
informe() {
    local entrada
    INFORME_TOTAL=0; INFORME_N=0
    for entrada in "${ENTRADAS[@]}"; do
        if revisar_entrada "$entrada"; then
            INFORME_TOTAL=$(( INFORME_TOTAL + E_LIBERA ))
            INFORME_N=$(( INFORME_N + 1 ))
            log_plain "$(printf '  %-20s %10s  %s' "$E_ID" "$(formato "$E_LIBERA")" "${E_N} elemento(s) · ${E_QUE}")"
        else
            log_plain "$(printf '  %-20s %10s  %s' "$E_ID" "—" "${E_MOTIVO} · ${E_QUE}")"
        fi
    done
    log_plain ""
    log_info "la próxima pasada liberaría $(formato "$INFORME_TOTAL") en ${INFORME_N} de ${#ENTRADAS[@]} entradas."
    return 0
}

# --- limpiar() -------------------------------------------------------------
# Arguments: $1 aplicar (true/false), $2 sin preguntar (true/false).
limpiar() {
    local aplicar="$1" si="$2" respuesta entrada antes
    log_section "Cachés que se pueden retirar"
    informe
    [ "$INFORME_N" -gt 0 ] || return 0
    if [ "$aplicar" != true ]; then
        log_info "simulación: no se tocó nada. Para retirarlas: main.sh limpiar --aplicar"
        return 0
    fi
    if [ "$si" != true ]; then
        if [ ! -t 0 ]; then
            log_error "sin terminal no se pregunta: use --si para confirmar."
            exit 2
        fi
        read -r -p "¿Retirar estos $(formato "$INFORME_TOTAL")? [s/N] " respuesta
        case "$respuesta" in s|S|si|sí|Si|Sí) ;; *) log_skip "cancelado."; return 0 ;; esac
    fi
    antes="$(libre_bytes)"
    log_section "Retirando"
    for entrada in "${ENTRADAS[@]}"; do
        if revisar_entrada "$entrada"; then retirar_entrada "$entrada" || true; fi
    done
    log_plain ""
    log_ok "disco libre: de $(formato "$antes") a $(formato "$(libre_bytes)")."
    return 0
}
