---
tipo: estado
estado: activo
actualizado: 2026-12-06
---
# estado.md — scripts-linux (repo `scripts-linux`)

Lo primero que se lee y lo último que se escribe en cada sesión (regla 10 de la guía raíz). Lo decidido vive en
`docs/decisiones.md`; lo pendiente, aquí, en §Por hacer, con fecha y dueño. El remoto es **público**: nada personal
ni de un cliente en esta página.

## Hecho

**`script_sync_usb` se va a `qillqa` (2026-12-07).** Aprobado por el autor. La herramienta sincronizaba la carpeta
documental de un cliente entre dos laptops por un USB, y vivía aquí solo porque es un script de Linux, que no es un
criterio de dominio. Lo urgente era otra cosa: **este repositorio es público** y la herramienta nombraba en el
escaparate el sistema documental del cliente, su carpeta, su convención de series, su papelera y sus variables de
entorno, contra la regla 7 de la guía raíz. Se movió con sus catorce commits (`git subtree split`) a `qillqa/sync_usb`,
que no tiene remoto, y sus cuatro pendientes propios se fueron con ella al `estado.md` de allí.

Lo que el traslado **no** arregla: la historia pública de este repositorio conserva lo que decía, y uno de sus
commits llevó la clave de autorización en el código antes de sacarla. Sigue en §Por hacer, porque limpiarlo exige
reescribir un historial ya publicado y eso lo decide el autor.

| fecha | qué | dónde se ve |
|---|---|---|
| 2026-12-07 | **`script_limpiar_caches` y `script_snaps_viejos` se van unidas a `pichay`**: hacían el mismo oficio y solo se diferenciaban en el permiso (una limpia la carpeta de inicio, la otra necesita root para `/var/lib/snapd`), y repetían la fontanería del patrón MCL. En `pichay` quedan con una sola CLI, un solo `config.sh` y tres timers, ninguno residente. Entraron con su historia (`git subtree split`); etiqueta del corte aquí: `antes-unificar-pichay-2026-12-07` | `docs/decisiones.md` §3.8; `pichay/README.md` |
| 2026-12-07 | **`script_alerta_ram` se queda aquí**, por decisión del autor: «eso de ram es aparte, no debe ser parte de ese programa». Estuvo unas horas en `pichay` y volvió con su historia intacta (`git checkout 299a11d -- script_alerta_ram`: borrar archivos no borra historia) y con `alerta-ram.service` reinstalado y activo. Vigilar la memoria y liberar disco son oficios distintos: distinto disparador, distinta respuesta, distinta urgencia | `docs/decisiones.md` §3.8; `systemctl --user is-active alerta-ram.service` |
| 2026-12-06 | **El repo de GitHub pasa a llamarse `scripts-linux`** (antes `scripts_for_linux`): el nombre de GitHub dice el nombre real del proyecto. `origin` reapuntado, `meta/workspace.yml` y la documentación al día; GitHub redirige las URL viejas. La clave de `script_sync_usb` sigue en `~/.config/scripts_for_linux/` (ruta de configuración, no del repo). | `git remote -v`; `meta/workspace.yml` |
| 2026-10-31 | Las herramientas de medios (descarga de video, Whisper, fotos) pasan a `raphi` con su historia; el conversor de audio se retira (lo hace `raphi convertir_audio`) | `docs/decisiones.md` §2.7; `raphi/tests/test_backends_medios.py` |
| 2026-10-27 | **Las herramientas de archivos y de git salen con su GUI** (sesión 9 de la cola de la auditoría posterior): `git rm` de las siete, que viven con su historia en `filesystem-studio` y `git-studio`; sus pendientes (N-03, N-05–N-10, N-13, N-15 y los de cada herramienta) se fueron con ellas | `docs/decisiones.md` §2.6; `tests/run.sh` (44, 2 omitidas) |
| 2026-10-06 | ola 4, fase A (agente «linux»): L1–L3, un commit por ítem | la bitácora de abajo; `meta/programa/06-olas/ola-04-reingenieria.md` §2 |
| 2026-10-06 | ola 4, fase B (agente «studios»): las dos GUI salen al repo `gui-suites`; sus siete backends son suites de primer nivel | la bitácora de abajo; `docs/decisiones.md` §2.5 |

Bitácora de la ola 4 (etiqueta previa: `antes-ola-04-2026-10-06`):

- 2026-10-06 · L1a · `estado.md`; los pendientes de `docs/decisiones.md` pasan a §Por hacer y las citas a `§Pendientes` de los README apuntan aquí.
- 2026-10-06 · L1b · `tests/test_simulacion.py` + `tests/run.sh`: las suites que escriben corren en simulación sobre un `HOME` temporal sin escribir nada (las de red, hardware o datos personales, solo `--help` o `skip`; `pruebas:` en su `suite.yml`); `git_download_respos -n` ya no crea la carpeta destino y `photo_metadata apply` sin `--execute` ya no reescribe el plan.
- 2026-10-06 · L2 · `script_dni_a_copia` y `script_firma_digital` pasan con su historia a `herramientas-personales` (privado, sin remoto; `git subtree`) y salen de aquí con `git rm` (decisiones §1.7); ramas temporales del split borradas.
- 2026-10-06 · L3 · `script_backup_suite` sale del repo (`git rm`): la política de preservación tiene una sola herramienta, `meta/respaldos/bin/respaldar.sh` (copia 2 con papelera y verificación); `backup_suite` duplicaba `espejo` en otra carpeta del SSD y tenía el error `((failures++))` con `set -e` (P273/P275). Nada vivo la usaba (decisiones §1.8).

Bitácora de la fase B (etiqueta previa: `antes-ola-04-studios-2026-10-06`):

- 2026-10-06 · B1 · los backends de `scripts_filesystem_studio/backend/` y `scripts_git_studio/backend/` pasan a suites de primer nivel (`git mv`, con `repos-config.yml`, `archivos.txt` y `reports/` ignorados); cabeceras y README sin `backend/`; `tests/test_simulacion.py` los busca en la raíz.
- 2026-10-06 · B2 · las dos GUI salen con `git rm` tras copiarse con su historia (`git subtree`) a `gui-suites` (`filesystem/`, `git/`), donde sus pruebas pasan; los dos reportes viejos de `reports/` (ignorados) se movieron a `gui-suites/<studio>/reports/`. README, CLAUDE.md y `docs/` remiten a `gui-suites` (decisiones §2.5).

## En curso

nada en curso

## Por hacer

- 2026-12-07 · dueño: el autor · **Cuatro rutas citadas en `docs/decisiones.md` ya no existen** y el validador
  lo marca como retroceso (RQ-DOC-06 · D 4.3: 1 → 4 avisos, ningún fallo): `raphi/motor/`,
  `meta/respaldos/bin/respaldar.sh`, `core/py-common/gui_comun` y `script_video_downloader/lib/clipper_dash.sh`.
  Son citas históricas de cosas que se movieron (raphi, waqaychay, gui-comun): decidir si se marcan como
  históricas o se re-apuntan a donde viven hoy. No lo causó la salida de `sync_usb`: las cuatro ya se citaban
  antes (`git show bbe6ed6:docs/decisiones.md`).

Prioritarios (seguridad y datos personales):

- 2026-10-06 · dueño: el autor · el historial público conserva un número de documento en `script_dni_a_copia` (commit 23e6d7b); reescribirlo (`git filter-repo`) lo decide el autor. La herramienta ya no está aquí: vive en `herramientas-personales` (privado), con sus pendientes.

Registro de tiempo (`script_registro_tiempo`, borrador desde el 2026-10-25):

- 2026-10-25 · dueño: el autor · **primera prueba real del plugin dentro de Super Productivity**: las pruebas lo corren contra un PluginAPI simulado (`tests/plugin_registro_tiempo.test.mjs`) y la API REST se leyó en el código de SP 18.10, pero no se ejercitó con la aplicación abierta. Con SP abierto: `main.py plugin --aplicar`, subir el .zip, `main.py recoger --aplicar` y comprobar en el panel que «Importar ahora» crea las tareas de «Registro automático»; si algo falla, el mensaje del panel o de la consola de SP va aquí.
- 2026-10-25 · dueño: el autor · instalar ActivityWatch con `awatcher` (KDE Wayland) y aw-watcher-web en Zen: sin ellos no hay tiempo de pantalla (Zen borra su historial al cerrar). Instalar `main.py timer --aplicar` después.
- 2026-10-25 · dueño: el autor · `planificar` no crea etiquetas ni proyectos (la API REST no puede): si se quiere, que el plugin los cree al recibir un plan; hoy los crea solo desde `estructura_sp`.


Estructura del repo:


Herramientas:

- 2026-10-04 · dueño: el autor · N-11: en `scripts_photo_metadata_suite` no todo se deshace: `embed-date` y `sync-digikam` escriben con `-overwrite_original` sin registro; `fix-names` no tiene `undo`.
- 2026-10-04 · dueño: el autor · N-12: `script_video_downloader` crea su carpeta de archivo aun con `--simulate`.
- 2026-10-06 · dueño: el autor · `video_downloader --simulate` y `photo_metadata sync-digikam` quedan sin probar (red y base de digiKam).
- 2026-10-04 · dueño: el autor · `scripts_photo_metadata_suite` carga Pillow y numpy en todos los subcomandos, y `fix-names` exige `exiftool` aunque solo renombre.
- 2026-10-04 · dueño: orquestador DOC10 · manifiestos desfasados: varios `suite.yml` dicen cosas que el código no hace (resumen, `simula_por_defecto`, `escribe_en`, `depende_de`, `nota:` con historia); su corrección regenera bloques de README y `meta/INDICE_SCRIPTS.md`, y la hace la regeneración global.

## Futuro

- Las carpetas de herramientas siguen en snake_case (`script_<nombre>`), fuera del kebab-case de la normativa 2.3 (aviso RQ-IDN-03); renombrarlas es un cambio estructural (regla 4 de la guía raíz) que rompe las citas de otros proyectos y se haría en una ola propia.
