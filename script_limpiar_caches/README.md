---
tipo: readme
estado: activo
---
# script_limpiar_caches/ — retira las cachés que vuelven a crecer y avisa antes de que el disco se acabe

<!-- suite:inicio -->
**Suite `limpiar_caches`** · objetivo *sistema* · estado *activo* · bash · interfaz cli

Retira las cachés de las herramientas que vuelven a crecer y avisa antes de que el disco se acabe.

- Escribe en: archivos, sistema · simula por defecto: sí
- Depende de: coreutils (du, df), findutils (find), flatpak, {'bleachbit (opcional': 'la entrada que le delega se salta si falta)'}, libnotify (notify-send), paplay (PipeWire o PulseAudio), systemd de usuario, core/env.sh, core/shell-lib/logger.sh
- Timer: `limpiar-caches.timer`
- Nota: Nada pide root: los dos timers son de usuario y las unidades llevan %h, no la carpeta de inicio. El segundo timer es limpiar-caches-aviso.timer, que cada media hora solo mira el espacio libre y lo notifica por KDE. Qué se limpia, qué no se toca nunca (lista NUNCA), el calendario y los umbrales de tamaño y de antigüedad están en config.sh. La entrada «bleachbit» le delega lo que esta suite no cubre y es seguro sin vigilancia; BLEACHBIT_A_MANO enumera lo que el timer no corre y por qué.

Comandos:

```bash
main.sh estado
main.sh limpiar --aplicar
main.sh avisar
main.sh instalar --aplicar
main.sh desinstalar --aplicar
```

<sub>Bloque generado desde `suite.yml` por `core/suites.py generar` (2026-12-06); no se edita a mano.</sub>
<!-- suite:fin -->

## Qué es

Lo que llena el disco no son los proyectos del autor: son las cachés de las herramientas, que se
rellenan solas y nadie limpia. El 2026-12-06 el disco quedó con 7,3 GB libres de 234 GB (97 % usado) y
el diagnóstico encontró 12 GB de imágenes de máquina virtual que la aplicación de escritorio descarga y
nunca retira, 12 GB en `~/.cache` (modelos descargados, cachés de pytest y de los propios proyectos) y
1,4 GB más de cachés de Chromium de esa misma aplicación. Se limpió a mano y el disco pasó a 33 GB.

Esta suite hace que eso no vuelva a pasar: lista cada caché con lo que liberaría hoy, la retira ahora
o cada semana con un timer de usuario, y avisa por una notificación de KDE cuando el espacio libre baja
del umbral, como `script_alerta_ram` avisa de la memoria.

Nada pide root: todo lo que toca cuelga de la carpeta de inicio. Las unidades llevan `%h` y no la ruta
literal de esa carpeta (normativa 5.1 y 5.3).

## Qué limpia y qué no toca nunca

Cada entrada de `ENTRADAS` (en `config.sh`) lleva sus dos umbrales: **antigüedad** (solo lo que no se
toca desde hace tantos días) y **tamaño** (solo si la entrada ocupa hoy al menos tantos MB). Así una
caché que se regenera en minutos se vacía entera y una que guarda trabajo reciente solo pierde lo viejo.

| entrada | qué es | umbrales |
|---|---|---|
| `vm-bundles` | imágenes de máquina virtual de la aplicación de escritorio | desde 200 MB, cualquier antigüedad |
| `claude-cache` · `claude-code-cache` | las cachés de Chromium de esa aplicación | desde 100 MB |
| `claude-registros` | sus registros | más de 7 días |
| `claude-code-bundles` · `claude-code-vm` | sus paquetes por versión: se guarda la más nueva | desde 200 MB |
| `cache-usuario` | el contenido de la caché del usuario (modelos, pytest, proyectos) | más de 14 días |
| `zen` | la caché del navegador Zen (flatpak) | desde 100 MB |
| `flatpak` | los runtimes que ya no usa ninguna app, en la instalación del usuario | — |
| `bleachbit` | lo que BleachBit limpia y esta suite no: miniaturas y caché de KDE | — |
| `papelera` | la papelera | más de 30 días |

### Reparto con BleachBit

BleachBit ya estaba instalado y configurado cuando el disco llegó al 97 %, y no lo evitó: no tiene
timer, así que solo limpia cuando se abre, y no tiene limpiador para lo que de verdad creció. De ahí el
reparto, con un solo timer:

- **Esta suite** se queda la caché del usuario y la papelera: los limpiadores equivalentes de BleachBit
  (`system.cache`, `system.trash`) no tienen umbral de antigüedad y se llevarían también lo de hoy.
- **La entrada `bleachbit`** le delega lo que esta suite no cubre y es seguro sin vigilancia ni root.
- **`BLEACHBIT_A_MANO`** enumera lo que el timer no corre, con su motivo, y `estado` dice cuánto hay
  esperando: los registros rotados de `/var/log` y la caché de apt, que piden root. Fuera quedan
  `bash.history` y los `*.recent_documents`: no liberan espacio y borran historial que se usa.
- **`/tmp` no se limpia desde aquí** y `system.tmp` está prohibido en `BLEACHBIT_EXCEPTO`, no solo
  omitido: aquí `/tmp` es RAM, así que se vacía al reiniciar y no devuelve disco, y guarda el trabajo en
  curso de las sesiones abiertas (`bleachbit --preview system.tmp` lo lista). El porqué medido, en
  `docs/decisiones.md` §3.7.

**Nunca se toca**, y está como lista explícita en `config.sh` con el motivo de cada una: los entornos
conda con que corren `datafw`, `simuladores` y `divulgacion` (normativa 5.6); las sesiones ya iniciadas
del navegador del panel; el archivo fotográfico (`$PICTURES_DIR`, curado durante años y sin
duplicados); las transcripciones de las sesiones, que son historial de trabajo y no caché; y todas las
carpetas sensibles del workspace (diario, personal, despacho, registro docente,
`herramientas-personales`, `huella-studio` y los datos de la autoauditoría; normativa 6.5).

El guardia mira en los **dos sentidos**: refusa borrar algo que esté dentro de una carpeta protegida y
también algo que contenga una de ellas. La segunda dirección es la que de verdad protege: la carpeta de
configuración de la aplicación parece una caché y dentro vive la de las sesiones del navegador.

## Uso

```bash
script_limpiar_caches/main.sh estado                  # el disco, lo que cada caché liberaría hoy, si los timers están puestos
script_limpiar_caches/main.sh limpiar                 # simulación: qué se retiraría
script_limpiar_caches/main.sh limpiar --aplicar       # las retira ya (pregunta; --si para no preguntar)
script_limpiar_caches/main.sh avisar                  # mira el espacio libre y, si está bajo, lo notifica
script_limpiar_caches/main.sh instalar                # simulación: muestra las cuatro unidades
script_limpiar_caches/main.sh instalar --aplicar      # activa los dos timers de usuario
script_limpiar_caches/main.sh desinstalar --aplicar   # los quita
systemctl --user list-timers                          # cuándo corren
journalctl --user -u limpiar-caches                   # lo que retiró cada vez
```

## Estructura

| archivo | qué es |
|---|---|
| `main.sh` | orquesta: argumentos, logger, validación, subcomando |
| `config.sh` | el calendario, los umbrales, la tabla `ENTRADAS` y la lista `NUNCA` con su motivo |
| `lib/cli.sh`, `lib/logger.sh`, `lib/validator.sh` | argumentos, envoltorio del logger de `core/`, dependencias y coherencia de la configuración |
| `lib/entradas.sh` | el guardia de exclusión, qué ocupa cada caché, qué se puede retirar, el borrado y el puente con BleachBit |
| `lib/aviso.sh` | el espacio libre, los niveles y la notificación de KDE |
| `lib/servicio.sh` | instala y desinstala los dos timers; renderiza las unidades con `%h` |
| `systemd/*.in` | las plantillas de las cuatro unidades (limpieza y aviso, cada una con su `.service` y su `.timer`) |

## Límite honesto

- **No cambia por qué crecen**: las cachés vuelven a llenarse; esto solo las vacía cada cierto tiempo.
  Si una se llena en días y no en semanas, se baja el calendario en `config.sh`.
- **Los registros no se buscan por extensión**: solo se vacía la carpeta de registros de la aplicación;
  buscar `*.log` por todas partes borraría archivos de LevelDB, que son estado vivo y se llaman igual.
- **El tamaño de los runtimes de flatpak es el que informa flatpak** (tamaño instalado, en MB
  decimales): el total de esa entrada es aproximado. `flatpak uninstall --unused` no tiene simulación,
  así que para listarlos se lanza su desinstalación interactiva respondiendo «no», que solo lista.
- **Los runtimes del sistema piden sudo**: la entrada `flatpak` trae solo la instalación del usuario,
  que es la que el timer puede limpiar sin pedir contraseña. Para la del sistema se añade `system` a su
  campo `opcion` y entonces `limpiar --aplicar` hay que correrlo desde la terminal.
- **Se miden bloques en disco, no tamaño aparente**: una imagen de máquina virtual qcow2 es dispersa
  (puede aparentar 300 GB y ocupar 20), así que contar el tamaño aparente prometería un espacio que no
  existe. La contrapartida es que de un archivo disperso se informa lo que de verdad se recupera, que
  es menos de lo que `ls` muestra.
- **Un nombre de archivo con un salto de línea dentro no se cuenta ni se borra**: las listas van por
  líneas. Los nombres con espacios y tildes sí.
- **A BleachBit no se le pregunta sin su `bleachbit.ini`**: `--preview` no borra nada pero crea ese
  archivo si falta, y la simulación no debe escribir; si se reinstala, hay que abrirlo una vez. Su
  entrada se salta y lo dice. La lista `NUNCA` tampoco le alcanza (sus rutas las decide él): lo que se
  le quiera prohibir va en `BLEACHBIT_EXCEPTO`, que se le pasa como `--except`.
- **El aviso necesita sesión gráfica**: sin ella `notify-send` falla en silencio y el aviso queda en el
  journal. Si falta `paplay`, no suena.
