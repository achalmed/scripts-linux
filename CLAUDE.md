---
tipo: guia_ia
estado: activo
---
# CLAUDE.md — scripts-linux

Guía para el asistente. En español, como todo el ecosistema. `AGENTS.md` es un enlace a este
archivo. Léase antes: `README.md` (qué es, uso, estructura), el `suite.yml` y el README de la
herramienta que se toque, `estado.md` (dónde está y qué queda pendiente) y `docs/decisiones.md`
(por qué el repo es así).

## Reglas que no se negocian

- **Cada suite es autónoma y sigue el patrón `main` + `config` + `lib`**, en Bash y en Python por
  igual (`core/suite.schema.yml` §`patron`; excepción aceptada: `script_sync_usb`, un solo archivo):

  ```
  script_<nombre>/
  ├── main.sh|main.py     # entrada: solo orquestación (≈120 líneas como máximo)
  ├── config.sh|config.py # valores editables: rutas, exclusiones, opciones de rsync, colores
  └── lib/                # un módulo por responsabilidad
      ├── cli.*           # parseo de argumentos (OPT_* en Bash / argparse en Python)
      ├── logger.*        # envoltorio del logger de core/ (shell-lib o py-common)
      ├── validator.*     # dependencias, entradas y entorno
      └── ...             # dominio: scanner, processor, renderer, …
  ```

  **`main` orquesta, `lib/` implementa.** La entrada carga `config`, luego los módulos de `lib/`
  en orden de dependencia y ejecuta fases numeradas (parsear → logger → validar → confirmar →
  procesar → resumen). La lógica de negocio nunca vive en `main`. **Los tunables nuevos van al
  `config`**, no a un módulo de `lib/`.
- **Sin rutas de máquina ni logger propio**: la raíz se resuelve con `core/env.sh` o `core/env.py`
  y `lib/logger.*` envuelve el de `core/`. Las herramientas Bash usan `set -euo pipefail` y
  resuelven `SCRIPT_DIR` para funcionar desde cualquier directorio; las Python anteponen su carpeta
  a `sys.path`.
- **Lo destructivo pide confirmación** salvo `--no-confirm`/`--auto`/`-y`/`--si`, y la simulación
  (`--dry-run`, `--simulate`, `-d`, `-n`, `--check`) se respeta de punta a punta. La bandera de
  simulación **no es la misma en todas las suites**: compruébala en su `--help` o en su `suite.yml`
  antes de escribirla en un README. Un script nuevo de un solo archivo se lleva al patrón modular
  antes de ampliarlo; los bugs que esa migración corrija van al mensaje de commit, no al README.
- **Las herramientas de archivos y de git no viven aquí**: desde el 2026-10-27 están, con su GUI, en los repos
  `filesystem-studio` y `git-studio` (`docs/decisiones.md` §2.6). Una herramienta nueva de ese ámbito va allí.
- **Las de espacio en disco y vigilancia de recursos tampoco**: desde el 2026-12-07 están unidas en el repo
  `qullqa` (`docs/decisiones.md` §3.8). Allí fueron `script_limpiar_caches`, `script_snaps_viejos` y
  `script_alerta_ram`, que hacían el mismo oficio por separado. Una herramienta nueva que libere disco, que
  mire un recurso y avise, o que respalde, **no se añade aquí**: es una entrada o un oficio de Qullqa.
- **Lo generado no se edita**: los bloques `<!-- suite:inicio -->`/`<!-- suites:inicio -->` de los
  README salen de los `suite.yml` (`core/suites.py generar --aplicar`); el índice de
  `docs/README.md`, de `core/docs.py indice`; `reports/` no se versiona.
- **Dónde va cada cosa nueva** (NORMATIVA §15.11, concretada aquí): el uso o una opción de una
  herramienta, a su README (`Qué es`, `Uso`, `Estructura`, `Límite honesto`; sin versión en el H1,
  `docs/decisiones.md` §1.6); el porqué, a `docs/decisiones.md`; un fallo o una tarea, a
  `estado.md` §Por hacer con fecha y dueño; quién invoca una herramienta desde otro proyecto, a `docs/README.md`
  §Consumidores; un dato que un `suite.yml` contiene, al `suite.yml` (el bloque se regenera). Nunca un
  `.md` por sesión ni en la raíz, ni historia de bugs en un README, ni cantidades que cambian (las
  cuenta `python3 core/suites.py listar`).
- **Español con tildes** en mensajes, comentarios y docs. Nada del despacho ni de sus personas en este
  repo, ni secretos ni datos personales en un documento: es público.

## Cómo se verifica un cambio

```bash
# desde ~/Documents
python3 core/archivos.py validar scripts-linux     # A01–A14 y D01–D12
python3 core/suites.py validar                          # cada suite.yml contra el esquema
python3 core/suites.py generar                          # ¿bloques de README desfasados? (simula)
python3 core/docs.py verificar scripts-linux        # el índice de docs/ al día
bash -n scripts-linux/script_sync_usb/main.py           # (o el main.sh de la suite que toques)
python3 -m py_compile scripts-linux/script_sync_usb/main.py
scripts-linux/tests/run.sh                              # cada suite que escribe, en simulación, no escribe nada
meta/doctor/main.sh --breve
```

La prueba automática es `tests/run.sh` (pytest; `-k <suite>` para una): cada suite que escribe corre en
simulación sobre un `HOME` temporal y no debe escribir nada; una suite nueva que escriba entra ahí y declara
`pruebas:`. Lo demás se prueba con `--help` y con la simulación sobre una carpeta de prueba.

## Detalles que cuesta redescubrir

- **Nombres que despistan**: el árbol, los hard links y Git Studio ya no están aquí (`filesystem-studio`,
  `git-studio`; `docs/decisiones.md` §2.6); el PDF, la descarga de video, la transcripción y las fotos viven en
  `raphi` (`docs/decisiones.md` §1.2 y §2.7). Una herramienta nueva de documentos, imágenes, audio o video va allí.
- **Aquí no hay herramienta de respaldo ni de limpieza**: la preservación tiene una sola
  (`meta/respaldos/bin/respaldar.sh`, que pasa a `qullqa` en su fase siguiente) y la limpieza de disco vive en
  `qullqa` (`docs/decisiones.md` §1.8 y §3.8). No se añade otra.
- **`script_sync_usb` está atada al archivo documental del SGDP** (`docs/decisiones.md` §3.2):
  sincroniza una carpeta `SGDP`, gana el más nuevo con papelera .sgdp-papelera/, conserva ambos en
  conflicto, mueve a la papelera los PDF gemelos de nombre antiguo y pide una clave fija en el código
  (`SGDP_USB_CLAVE` la evita; `--si` omite la confirmación). Nunca escribas la clave en un documento.
- **Lo personal no entra aquí**: `script_dni_a_copia` y `script_firma_digital` viven en
  `herramientas-personales` (privado, sin remoto; `docs/decisiones.md` §1.7). Una herramienta nueva que
  trabaje con documentos o datos personales va allí, no a este repo público.
## Dónde está cada cosa

| pregunta | documento |
|---|---|
| qué suites hay, cómo se invocan, qué escribe cada una | `README.md` y el bloque generado `suites:` |
| dónde está el repo; qué queda pendiente | `estado.md` |
| por qué el repo es así | `docs/decisiones.md` (mapa por lector en `docs/README.md`) |
| de dónde salieron las dos GUI y sus herramientas, y adónde fueron | `docs/decisiones.md` §1.5 y §2 (§2.6) |
| quién usa estas herramientas desde otros proyectos | `docs/README.md` §Consumidores |
| manual de una suite de primer nivel | `<suite>/README.md` |
| el contrato de suite, el patrón y los bloques generados | `core/suite.schema.yml`, `core/README.md` |
| las suites de este repo entre las del workspace | `meta/INDICE_SCRIPTS.md` (generado) |
| normativa de archivos, cabeceras y documentación | `meta/docs/historial/NORMATIVA_ARCHIVOS.md` (§6, §9, §15) |
