---
tipo: decision
titulo: "Decisiones de scripts-linux"
estado: activo
---
# Decisiones de scripts-linux

Por qué el repo es como es. Una entrada por decisión, con su fecha y el commit o la fase que la
aplicó; lo vigente que resulta de cada una está en `../README.md`, `../CLAUDE.md` y el README de
cada herramienta, y lo pendiente, en `../estado.md` §Por hacer. Las entradas no se renumeran: se añaden al final de su sección.

## 1. Forma del repo

**1.1 Una suite por carpeta, con el patrón `main` + `config` + `lib`** (2026-07-05, `7dd4326`;
contrato común 2026-09-07, FS1–FS3). Cada herramienta es autónoma y declara su manifiesto en
`suite.yml` (`core/suite.schema.yml`); la raíz del workspace y el logger salen de `core/`
(`core/env.sh`, `core/env.py`, `core/shell-lib`, `core/py-common`). Los bloques `suite:` y
`suites:` de los README los escribe `core/suites.py generar --aplicar` desde los `suite.yml`.

**1.2 PDF y ofimática fuera de este repo** (2026-07-13, `756aa73`). `script_pdf-suite` y el
contador de páginas salieron de aquí; desde el 2026-10-27 sus operaciones viven en el motor de `raphi`
(`raphi/motor/`), que retiró los dos backends.

**1.3 Sin derivados de árbol en git** (2026-09-20, DOC2). `estructura.txt`, que escribe
`script_proyect_tree`, es un derivado que `meta/docs/historial/NORMATIVA_ARCHIVOS.md` §15.8 (D07) no admite
dentro de un repo: se retiró del árbol versionado y queda ignorado por `.gitignore`. La
herramienta sigue sirviendo para la vista previa de Filesystem Studio, `--list`, `--stats` y
salidas fuera de git.

**1.4 Las visiones de producto son historia, no pendientes** (2026-09-20, DOC8/D15; a docs/historial/
el 2026-10-03). Superada por §1.5 (2026-10-04).

**1.5 Las visiones de producto se retiran del repo** (2026-10-04, DOC10). Las tres «visiones» de
Backup Studio, Filesystem Studio y Git Studio (notas del vault del 2026-07-13 y del 2026-07-20) eran la
transcripción de una conversación con un asistente, no una descripción del proyecto: se eliminan (git
conserva su historia) y queda aquí lo que de ellas sigue siendo cierto. Proponían un motor de respaldo con
versionado, cifrado, restauración y destinos remotos; un administrador de archivos con base de datos,
reglas y modo vigilancia, y un gestor de repositorios con analítica, doctor y publicación de versiones.
Nada de eso se construyó ni tiene dueño: lo construido es un respaldo rsync por perfiles
(`script_backup_suite/`) y las dos GUI que describen sus README. Las notas del vault
(`notas/proyecto-*-studio.md`) remiten a esta entrada.

**1.6 Forma única del README de una herramienta** (2026-10-04, DOC10). Cada suite, GUI o backend tiene
un README con `Qué es`, `Uso` (opciones sacadas del parser), `Estructura` y `Límite honesto`, y el
bloque `suite:` generado. El H1 no lleva versión: la versión es una constante del código y la imprime
`--version` donde existe. Lo que el código corrigió en el pasado está en el historial de git, no en el
README.

**1.7 Lo personal sale a un repo privado** (2026-10-06, ola 4, L2). `script_dni_a_copia` y
`script_firma_digital` trabajan con documentos y datos personales del autor, y este repo es público:
pasaron con su historia (`git subtree split` + `git subtree add` desde la ruta local) a
`herramientas-personales`, privado y sin remoto, y aquí se retiraron con `git rm`. El historial de este
repo sigue conservando un número de documento (`estado.md` §Por hacer).

**1.8 Sin herramienta de respaldo propia** (2026-10-06, ola 4, L3). `script_backup_suite` sale del repo
(`git rm`; el historial la conserva). La política de preservación tiene una sola herramienta:
`meta/respaldos/bin/respaldar.sh` (copia 2 con papelera y verificación). `script_backup_suite` duplicaba
`espejo` en otra carpeta del SSD y tenía el error `((failures++))` con `set -e` (P273/P275): el primer
contador a cero cortaba el respaldo sin resumen. Nada vivo la usaba (ni unidades systemd, ni
`~/.dotfiles`, ni otro proyecto). Las entradas 1.5, 3.3 y 3.4 que la citan quedan como historia.

## 2. Las dos GUI y sus herramientas (desde el 2026-10-27, en `filesystem-studio` y `git-studio`)

**2.1 Siete scripts sueltos pasan a ser backends de dos GUI PySide6** (Filesystem Studio el
2026-07-13, `756aa73`; Git Studio el mismo día, `5ad12ec`). Los scripts se conservaron intactos en
la carpeta `backend/` de cada GUI, con su `suite.yml` y su README, y siguieron siendo CLI (desde la ola 4, §2.5,
son suites de primer nivel).

**2.2 La GUI porta, no envuelve** (2026-07-13). Para tener progreso, cancelación y datos
estructurados, los servicios de la carpeta app/services/ de cada GUI reescriben en Python la lógica
de los backends. Hay dos excepciones en Filesystem Studio: la creación de hard links importa la
`lib/` de `script_hardlinks-creator`, y el árbol en modo «proyectos» ejecuta el `main.sh` de
`script_proyect_tree`. Consecuencia: un cambio de comportamiento se hace en el backend y en el
servicio que lo porta.

**2.3 Un registro de repos propio de Git Studio** (2026-07-13; precisada el 2026-10-04). `repos-config.yml`
de `script_git_sync_respos/` lo leen `sync.sh`, `status.sh` y la GUI
(`git-studio/studio/git_app/services/config_service.py`, que lo encuentra por `SCRIPTS_LINUX`), y la GUI lo
reescribe entero al añadir o clonar. Es
un inventario escrito a mano, paralelo a `meta/workspace.yml` (el manifiesto del workspace), y no
coincide con él: ver `../estado.md` §Por hacer. Las áreas `Academic_Class-*` se sustituyeron por `docencia/contenido` el
2026-09-15 (`e7ce35b`, M6).

**2.4 Cada GUI lleva su propia infraestructura** (2026-10-04, al retirar las visiones). Las visiones
proponían un núcleo común a todas las GUI; no se hizo. Filesystem Studio y Git Studio llevan copias
idénticas del cargador de `.ui`, los temas, el formato, los *workers* y la consola integrada
(las carpetas `utils/`, `workers/` y `widgets/` del paquete `app` de cada una), y su
controller base casi igual. Consecuencia: un
arreglo en esa infraestructura se hacía en las dos. Superada por §2.5: lo duplicado pasó a `comun/` del repo
`gui-suites`.

**2.5 Las GUI salen a `gui-suites`; los backends se quedan como suites** (2026-10-06, ola 4, fase B). Filesystem
Studio y Git Studio pasan con su historia (`git subtree`) al repo privado `gui-suites` (`filesystem/`, `git/`), junto a
Quarto Studio; los siete backends dejan la carpeta `backend/` de su GUI y son suites de primer nivel de este repo
(`git mv`), con su `suite.yml`, su README y su prueba de simulación. Las GUI encuentran los backends por
`SCRIPTS_LINUX` de `core/env.py`, no por ruta relativa, y Git Studio sigue leyendo y escribiendo el mismo
`repos-config.yml` de esa suite. Motivo: un repo público de herramientas CLI no tiene por qué cargar con
tres copias de la misma infraestructura Qt (`meta/programa/06-olas/ola-04-reingenieria.md` §3). Etiqueta previa:
`antes-ola-04-studios-2026-10-06`. Superada por §2.6.

**2.6 Cada studio, con sus herramientas, a un repo propio** (2026-10-27, pedido del autor del 2026-10-25; sesión 9
de la cola de la auditoría posterior). Las cinco herramientas de archivos (`script_proyect_tree`,
`script_count_files_by_extension`, `script_create_folders_batch`, `script_hardlinks-creator`,
`script_hardlinks-detector`) y las dos de git (`script_git_sync_respos`, con `repos-config.yml`, y
`script_git_download_respos`) salen de aquí con `git rm` y viven, con su historia (`git filter-repo` de un clon), junto
a su GUI en los repos `filesystem-studio` y `git-studio`; `gui-suites` se retira y lo común de los studios pasa a
`core/py-common/gui_comun`. Este repo deja de tener consumidores por `SCRIPTS_LINUX`, que sale de `core/env.sh`
(N 5.19). §1.3, §2.1–§2.5 y §3 quedan como historia de esas herramientas. Etiqueta previa:
`antes-studios-independientes-2026-10-27`; propuesta en
`meta/programa/08-mantenimiento/studios-independientes-2026-10-27.md`.

**2.7 Las herramientas de medios, a `raphi`; el conversor de audio se retira** (2026-10-31, propuesta aprobada por el
autor: `meta/programa/08-mantenimiento/familia-studios-2026-10-31.md`). `script_video_downloader`,
`script_whisper_transcriber` (con el cuaderno de `vendor/`) y `scripts_photo_metadata_suite` salen con `git rm` y
viven, con su historia, en `raphi/backends/` (`video-downloader`, `whisper-transcriber`, `photo-metadata`), donde el
motor de Raphi las expone como operaciones. `script_audio_converter` llegó también con su historia y se retiró allí
mismo: `raphi convertir_audio` hace lo mismo (tasa fija con `--tasa`, etiquetas del original, carpetas con `-r`), y
el autor pidió que no quedaran herramientas duplicadas. Aquí quedan las de sistema y de uso personal. §3.1 queda como
historia del descargador. Etiqueta previa: `antes-medios-a-raphi-2026-10-31`; respaldo y `UNDO.sh` en
`$RESPALDOS_DIR/renombres/2026-10-31-medios-a-raphi/`.

## 3. Herramientas concretas

**3.1 `--clip` corta con ffmpeg, no con `--download-sections`** (2026-07-25, `90fb4ad`). La
opción de yt-dlp trunca los formatos DASH; `script_video_downloader` corta desde las URL crudas
y verifica con ffprobe.
Las grabaciones de vivos de Facebook son la excepción (2026-10-06): su manifiesto DASH es «dynamic» con una
ventana de segundos y ffmpeg no puede saltar dentro de él (se queda esperando sin escribir). `script_video_downloader/lib/clipper_dash.sh`
usa la plantilla por número de segmento que trae el propio manifiesto (`FBPredictedMedia`), calibra el número del
INICIO contra la marca de tiempo real con ffprobe, baja solo los segmentos del tramo y deja el corte y la
verificación al camino de siempre.

**3.2 `script_sync_usb` se acepta fuera del patrón** (2026-09-15, `b39900b`, M10 D2). Vino de
una carpeta del archivo de un cliente como un solo `main.py` con lanzadores `.sh` y `.bat`; se incorporó
sin `config` ni `lib/` (patrón `M··`, que `core/suites.py validar` marca como aviso).
**Cerrada el 2026-12-07**: la herramienta se fue a `qillqa/sync_usb` con sus catorce commits, por dominio y
porque este repositorio es público y ella nombraba el archivo documental de un cliente (regla 7 de la guía
raíz). La excepción al patrón se va con ella; aquí ya no hay ninguna.

**3.3 El destino del log se llama `RUTA_LOG`, no `LOG_FILE`** (2026-10-03). `script_backup_suite` y
`script_video_downloader` asignaban `LOG_FILE` en su `config.sh`, y ese nombre es del logger de
`core/` (`core/docs/logger.md`): cada mensaje se copiaba al log de la suite en el directorio
personal (`backup_suite.log`, `video_downloader.log`) aunque `--log` estuviera apagado. Ahora `config.sh` declara `RUTA_LOG`, y
`logger_init` solo asigna `LOG_FILE` con `--log` (y lo vacía sin él, aunque venga del entorno).

**3.4 `HOME_DIR` sale de `core/env.sh`** (2026-10-03). Los `config.sh` de `script_backup_suite` y
`script_video_downloader` escribían `HOME_DIR="/home/${USUARIO}"` (y un usuario de respaldo a mano),
contra la regla 5 del `CLAUDE.md` raíz. Ahora cargan `core/env.sh` y usan la carpeta madre de
`DOCS_ROOT`, que `env.sh` resuelve por la ubicación del script y no por `$HOME`: con `sudo` sigue
siendo el directorio personal de quien invoca. `USUARIO` cae en `id -un`.

**3.5 `script_alerta_ram` es un servicio que no termina, no un timer** (2026-10-27). La alarma recuerda entre
mediciones si ya avisó, cuándo repitió y qué notificación reemplazar (`notify-send -r`), y solo se rearma al bajar
de `REARME` (histéresis: sin ella sonaría en bucle con la RAM oscilando en el umbral). Un timer arrancaría cada vez
sin ese estado. Mide `MemTotal − MemAvailable`, no `MemFree`, que la caché de disco deja casi siempre baja. El
volumen va en `paplay --volume` para no tocar el del sistema.
El aviso escala con el porcentaje y con la insistencia (más volumen y más repeticiones en cada aviso ignorado), y usa
el tema Ocean: los sonidos de `freedesktop` duran 0,1–0,5 s y no se oían. En Plasma la urgencia `low` no muestra
ventana emergente, así que el nivel más bajo es `normal`. Las apps son las unidades `app-*` de `app.slice` (una por
app lanzada desde Plasma, con todos sus procesos), no los nombres de proceso: así un navegador cuenta una vez, se
cierra entero con `systemctl --user stop` y los contenedores o servicios del sistema nunca se ofrecen para cerrar.
La ventana para cerrar se abre en el 92 % y no en el 95 %, y también ante una subida brusca (3 puntos entre dos
mediciones, cada 2 s), porque en un equipo sin swap del 95 % al 100 % se pasa en un instante: el 2026-10-27 el
*OOM killer* del kernel cerró `claude-desktop` antes de que diera tiempo a elegir. Para ponerla encima de las demás
se carga en KWin un script por D-Bus solo mientras está abierta (kdialog no tiene «siempre encima» y en Wayland una
app no puede ponerse delante sola); se prefirió a una regla de ventana en `kwinrulesrc` porque no deja
configuración persistente que desinstalar.
Desde el 2026-10-31 la lista es una ventana viva (`script_alerta_ram/lib/lista_viva.py`) y no `kdialog`, que solo muestra la foto del
momento en que se abrió: con la RAM cambiando de segundo en segundo hay que ver qué app crece y si lo cerrado la
bajó, y para eso la ventana sigue abierta después de cerrar. Es PyQt6 con el Python del sistema (`python3-pyqt6`, lo
trae Plasma; el servicio corre con `PATH=/usr/bin` y PySide6 no está allí) y cuesta unos 40 MB propios, porque las
bibliotecas de Qt ya están cargadas. La ventana no decide qué es una app ni cierra nada: lee `main.sh apps` (la
misma `apps_abiertas`, con sus exclusiones) y escribe en stdout lo que se manda cerrar, que `cierre.sh` detiene. Sin
PyQt6, o con `LISTA_VIVA=false`, vuelve `kdialog`.

**3.6 El disco se cuida vaciando cachés, no tocando proyectos** (2026-12-06, `script_limpiar_caches`).
El 2026-12-06 el disco quedó con 7,3 GB libres de 234 GB. El diagnóstico descartó la sospecha fácil —que
sobraran proyectos o respaldos— y encontró que lo que crecía sin control eran las cachés de las
herramientas: 12 GB de imágenes de máquina virtual que la aplicación de escritorio descarga y nunca
retira, 12 GB en la caché del usuario (modelos descargados, cachés de pytest y de los propios proyectos)
y 1,4 GB más de cachés de Chromium de esa aplicación. Vaciarlas a mano devolvió 26 GB. De ahí la suite,
con tres decisiones.

La primera: **los umbrales son por entrada, no globales**. Cada caché tiene su propio mínimo de tamaño y
de antigüedad en `ENTRADAS` (`config.sh`), porque no son lo mismo una caché de Chromium, que se regenera
en minutos y se vacía entera, y la caché del usuario, donde una herramienta puede dejar trabajo de ayer.

La segunda: **la lista de exclusión es explícita y lleva su motivo escrito al lado**. No se derivan las
exclusiones de ninguna regla: están enumeradas en `NUNCA` con el porqué de cada una (los entornos conda
de la normativa 5.6, las sesiones ya iniciadas del navegador del panel, el archivo fotográfico, las
transcripciones de las sesiones, que son historial de trabajo, y las carpetas sensibles de la normativa
6.5). El guardia mira en los dos sentidos —una ruta dentro de una protegida y una que contenga una
protegida—, porque el peligro real no es apuntar a la carpeta protegida sino a su madre: la carpeta de
configuración de la aplicación parece una caché entera y dentro vive la de las sesiones del navegador.
La ruta de los entornos conda se arma por trozos para no escribir ese literal en el código (normativa
5.5), la técnica que `meta/CLAUDE.md` documenta.

La tercera: **el aviso es un timer, no un proceso vivo**. `script_alerta_ram` tiene que estar residente
porque sin swap la RAM se llena en segundos; el disco se llena en horas, así que basta mirar cada media
hora (`limpiar-caches-aviso.timer`) y no hay nada consumiendo RAM. Por eso tampoco hay estado entre
pasadas: el id de la notificación es fijo y cada aviso reemplaza al anterior en vez de apilarse. La
forma de notificar sí es la de `script_alerta_ram`: niveles de más grave a menos, urgencia de
`notify-send` por nivel y sonidos del tema Ocean (en Plasma la urgencia `low` no muestra ventana).

Los dos timers son de usuario y no del sistema —al revés que `script_snaps_viejos`, donde `snap remove`
exige root— porque todo lo que se limpia cuelga de la carpeta de inicio. Las unidades llevan `%h` y no
la ruta literal de esa carpeta (normativa 5.1 y 5.3).

Dos añadidos del mismo día. **El reparto con BleachBit** (que ya estaba instalado y configurado, y no
evitó el 97 %: no tiene timer, así que solo limpia cuando se abre). En vez de dos herramientas
pisándose, un solo timer: la suite se queda la caché del usuario y la papelera, porque los limpiadores
equivalentes de BleachBit no tienen umbral de antigüedad y se llevarían también lo de hoy; la entrada
`bleachbit` le delega lo que la suite no cubre y es seguro sin vigilancia ni root; y `BLEACHBIT_A_MANO`
enumera lo que el timer no corre con su motivo, de modo que `estado` dice cuánto hay esperando (los
registros rotados de `/var/log` y la caché de apt piden root; `system.tmp` borraría archivos de
aplicaciones abiertas). Como con flatpak, a BleachBit no se le pregunta si no tiene su `bleachbit.ini`:
`--preview` no borra nada pero crea ese archivo, y la simulación no debe escribir.

Y **se mide en bloques, no en tamaño aparente**. `du -b` informa lo que un archivo aparenta, y una
imagen qcow2 es dispersa: puede aparentar 300 GB y ocupar 20. En la caché del usuario la diferencia
medida fue de 3,5×, así que la suite prometía un espacio que no existe. La contrapartida, dicha en el
README, es que de un archivo disperso se informa menos de lo que muestra `ls`, que es lo correcto.

**3.7 `/tmp` no se limpia desde esta suite** (2026-12-07, decisión del autor). `system.tmp` de BleachBit
era el limpiador con más volumen de los que quedaban a mano (619 MB), y aun así sale de la lista por dos
razones que se midieron al ir a correrlo. En este equipo `/tmp` es RAM: vaciarlo no devuelve ni un byte
de disco, que es el problema que esta suite resuelve, y además se vacía solo al reiniciar. Y guarda
trabajo vivo: el 2026-12-06, de los 5327 archivos que BleachBit iba a borrar, 712 colgaban de los
directorios de trabajo de las sesiones de Claude Code abiertas en ese momento, incluida la que estaba
haciendo la medición. BleachBit no sabe excluir una ruta, solo un limpiador
entero, así que no existe una variante que se pueda dejar puesta.

No se retiró solo de la lista: está prohibido en `BLEACHBIT_EXCEPTO`, que se le pasa como `--except`
(comprobado: con esa bandera la previsualización no devuelve ninguna cifra). Un comentario se borra;
una prohibición activa sigue valiendo si alguien vuelve a poner el limpiador en una entrada.

**3.8 Tres suites de este repo se van unidas a `pichay`** (2026-12-07, decisión del autor). Mirando el
repo en el gestor de archivos preguntó en qué se diferenciaban `script_limpiar_caches`,
`script_snaps_viejos` y `script_sync_usb`, y zanjó: «para qué tener varios, prefiero tener uno solo pero
completo; vas creando uno y otro generando confusiones y duplicidades».

La auditoría le dio la razón y encontró más de lo que había señalado:

- `limpiar_caches` y `snaps_viejos` hacen **el mismo oficio** —liberar espacio borrando lo regenerable
  con un umbral de antigüedad— y solo se diferencian en el permiso: una corre como el usuario sobre la
  carpeta de inicio y la otra necesita root para `/var/lib/snapd`. Eso justifica dos *modos*, no dos
  programas. Y `snaps_viejos` **nunca llegó a instalarse**: tenía su plantilla de timer desde el
  2026-11-10 y `systemctl list-timers` devolvía cero, con 616 MB acumulados.
- `alerta_ram` y el aviso de disco de `limpiar_caches` comparten mecánica —«mira un recurso, compara
  con un umbral, avisa con `notify-send` y `paplay`»—, y el propio código lo admitía: «Mismo trato que
  `script_alerta_ram` le da a la RAM». Se unieron, y **el autor lo deshizo el mismo día**: «eso de ram
  es aparte, no debe ser parte de ese programa». Es la decisión correcta y conviene dejar escrito por
  qué, para no volver a proponerlo: la presión de RAM se resuelve cerrando aplicaciones *ahora* y
  obliga a un proceso despierto midiendo cada dos segundos; el disco lleno se resuelve limpiando y
  basta mirarlo cada media hora. Distinto disparador, distinta respuesta, distinta urgencia. Compartir
  cuarenta líneas de `sonar()` y `notificar()` no justifica juntarlos. `script_alerta_ram` se queda
  aquí con su historia, y `pichay` quedó sin nada residente.
- Las tres repetían la fontanería del patrón MCL: tres `logger.sh`, tres `cli.sh`, tres `validator.sh`
  y tres `servicio.sh`, casi idénticos.

`script_sync_usb` tampoco se va, y es importante por qué: no borra nada y no vigila nada; mueve archivos
entre dos equipos por un USB. Es transporte, no mantenimiento. El autor volvió a preguntarlo el 2026-12-07
—«¿esto para qué es? ¿hace función de respaldo también?»— y la respuesta, comprobada leyendo el código, es
que no: va en **las dos** direcciones, no propaga supresiones, conserva ambas versiones en conflicto y su
papelera es para deshacer una sobrescritura, no para guardar historia. Un respaldo va en una dirección y se
mide en no perder nada; esto se mide en que dos personas vean lo mismo. Meterlo en `waqaychay` sería el mismo
error que meter la alerta de RAM en `pichay`.

Dicho eso, su casa natural tampoco es este repo: está **atada al archivo documental de un cliente** (
su carpeta, su convención de nombres y su clave), así que pertenece a `qillqa`, no a una colección de utilidades de
Linux. Queda anotado en `estado.md` como pendiente del autor; no se mueve sin su decisión. Meterlo sería cometer el mismo error que
el autor reclama, en el otro sentido. Lo mismo vale para `script_registro_tiempo`, cuyo `suite.yml`
declara `objetivo: personal`: son horas de lectura y tareas, y está aquí solo porque «es un script de
Linux», que no es un criterio de dominio.

En `pichay` quedan las dos con una sola CLI, un solo `config.sh` y una sola fontanería; los snaps pasan a
ser el tipo `snaps` de `ENTRADAS`, con su ayudante root y la opción `--solo` para que el timer del sistema
corra esa entrada sin tocar las de la carpeta de inicio. Tres timers, ninguno residente.

Los **respaldos** tampoco son de `pichay`: «respaldos y mantenimiento son cosas muy distintas, no van a
estar juntos» (autor, 2026-12-07). Serán su propio proyecto, fuera de `meta`, y eso se decide aparte.

Entraron con su historia (`git subtree split`), así que la cadena de custodia se conserva (normativa
10.11). La etiqueta del corte, aquí: `antes-unificar-pichay-2026-12-07`. `script_alerta_ram` estuvo
unas horas fuera y volvió con `git checkout 299a11d -- script_alerta_ram`: su historia nunca salió de
este repo, porque borrar archivos no borra historia.
