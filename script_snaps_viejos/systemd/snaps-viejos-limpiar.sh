#!/bin/sh
# snaps-viejos-limpiar — retira las revisiones deshabilitadas (las viejas) de cada snap. Corre como root.
#
# Fuente: scripts-linux/script_snaps_viejos/systemd/snaps-viejos-limpiar.sh. «main.sh instalar --aplicar» lo copia a
# /usr/local/sbin (la unidad no apunta a la carpeta de inicio); no se edita la copia instalada.
# Autónomo a propósito: no carga core/ ni la suite, porque root no debe ejecutar código de una carpeta del usuario.
# Una revisión que snapd no deja quitar (una actualización en curso) se avisa y se sigue con las demás.
set -u
retiradas=0
fallidas=0
viejas=$(snap list --all | awk 'NR > 1 && $NF ~ /(^|,)disabled(,|$)/ { print $1, $3 }')
if [ -z "$viejas" ]; then
    echo "sin revisiones viejas"
    exit 0
fi
# La lista va por un archivo temporal y no por una tubería: así los contadores no se pierden en un subshell.
lista=$(mktemp)
trap 'rm -f "$lista"' EXIT
printf '%s\n' "$viejas" > "$lista"
while read -r nombre revision; do
    if snap remove "$nombre" --revision="$revision" >/dev/null 2>&1; then
        echo "retirada: ${nombre} revisión ${revision}"
        retiradas=$((retiradas + 1))
    else
        echo "no se pudo retirar ${nombre} revisión ${revision} (¿actualización en curso?); queda para la próxima vez" >&2
        fallidas=$((fallidas + 1))
    fi
done < "$lista"
echo "retiradas: ${retiradas} · pendientes: ${fallidas}"
[ "$fallidas" -eq 0 ]
