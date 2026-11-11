---
tipo: readme
estado: activo
---
# script_snaps_viejos/ — retira las revisiones viejas de los snaps, ahora o cada semana

<!-- suite:inicio -->
<!-- suite:fin -->

## Qué es

snapd guarda de cada snap la revisión en uso y la anterior (`refresh.retain`, cuyo mínimo es 2): la anterior queda
«disabled» y vuelve a aparecer con cada actualización. Con Firefox, Thunderbird, Telegram, GNOME y Mesa son más de
1,5 GB que nadie usa. Esta suite las lista con su tamaño, las retira ahora o instala un timer del sistema que lo hace
cada semana (`CALENDARIO` en `config.sh`).

## Uso

```bash
script_snaps_viejos/main.sh estado                  # las revisiones viejas, cuánto ocupan, si el timer está activo
script_snaps_viejos/main.sh limpiar                 # simulación: qué se retiraría
script_snaps_viejos/main.sh limpiar --aplicar       # las retira ya (pregunta; pide sudo)
script_snaps_viejos/main.sh instalar                # simulación: muestra las unidades
script_snaps_viejos/main.sh instalar --aplicar      # activa snaps-viejos.timer (pide sudo)
script_snaps_viejos/main.sh desinstalar --aplicar   # lo quita todo
journalctl -u snaps-viejos                          # lo que retiró cada vez
```

## Estructura

| archivo | qué es |
|---|---|
| `main.sh` | orquesta: argumentos, logger, validación, subcomando |
| `config.sh` | calendario, nombres de la unidad y del ayudante, carpeta de los `.snap` |
| `lib/cli.sh`, `lib/logger.sh`, `lib/validator.sh` | argumentos, envoltorio del logger de `core/`, dependencias |
| `lib/snaps.sh` | qué revisiones son viejas (columna Notes con `disabled`), su tamaño y la limpieza inmediata |
| `lib/servicio.sh` | instala y desinstala el timer del sistema |
| `systemd/snaps-viejos-limpiar.sh` | el ayudante que corre como root; se copia a `/usr/local/sbin` y no carga nada del repo |
| `systemd/*.in` | las plantillas de `snaps-viejos.service` y `snaps-viejos.timer` |

## Límite honesto

- No cambia cuántas revisiones guarda snapd: la anterior reaparece con cada actualización, hasta el siguiente pase.
- Una revisión que snapd no deja quitar (una actualización en curso) se avisa y queda para el pase siguiente.
- Tras editar el ayudante del repo hay que volver a `instalar --aplicar`: el timer corre la copia instalada.
