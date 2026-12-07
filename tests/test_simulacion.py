# tests/test_simulacion.py — cada suite que escribe, en simulación sobre un HOME temporal, no escribe nada (ola 4, L1b).
"""Prueba de simulación de las suites de scripts-linux.

Para cada suite que escribe (``escribe_en`` distinto de ``[ninguno]`` en su ``suite.yml``) y admite
simulación (``--dry-run``, ``--simulate``, ``-d``, ``-n``, ``--check`` o «sin ``--execute``»), la
ejecuta sobre un ``HOME`` temporal y una carpeta de trabajo temporal con entradas mínimas, y compara
un listado con tamaño y mtime de la carpeta temporal y del propio repo antes y después: nada se crea,
nada se modifica, nada se borra.

Las suites que necesitan red, GUI o hardware se marcan ``skip`` con su motivo o se
prueban solo con ``--help`` (que tampoco debe escribir).

Se corre con ``tests/run.sh`` (fija ``--basetemp`` fuera de /tmp y ``-p no:cacheprovider``).
"""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parent.parent
# las herramientas de archivos y de git (y sus GUI) viven desde el 2026-10-27 en los repos filesystem-studio y git-studio

# Carpetas que no forman parte del contenido que una suite podría tocar: el propio git y los
# cachés que crea pytest al importar este archivo.
IGNORAR = {".git", ".pytest_cache"}


def instantanea(raiz: Path) -> dict[str, tuple[int, int, str]]:
    """{ruta relativa: (tamaño, mtime_ns, tipo)} de todo lo que cuelga de ``raiz`` (sin seguir enlaces)."""
    foto: dict[str, tuple[int, int, str]] = {}
    for dirpath, dirnames, filenames in os.walk(raiz, followlinks=False):
        dirnames[:] = [d for d in dirnames if d not in IGNORAR]
        for nombre in dirnames + filenames:
            p = Path(dirpath) / nombre
            st = p.lstat()
            tipo = "l" if p.is_symlink() else ("d" if p.is_dir() else "f")
            # el mtime de una carpeta cambia si se crea o borra algo dentro: también cuenta
            foto[str(p.relative_to(raiz))] = (0 if tipo == "d" else st.st_size, st.st_mtime_ns, tipo)
    return foto


def diferencias(antes: dict, despues: dict) -> list[str]:
    nuevas = sorted(set(despues) - set(antes))
    borradas = sorted(set(antes) - set(despues))
    cambiadas = sorted(k for k in set(antes) & set(despues) if antes[k] != despues[k])
    return [f"+ {k}" for k in nuevas] + [f"- {k}" for k in borradas] + [f"~ {k}" for k in cambiadas]


@pytest.fixture
def entorno(tmp_path: Path):
    """HOME, XDG_* y carpeta de trabajo temporales; devuelve (home, trabajo, env)."""
    home = tmp_path / "home"
    trabajo = tmp_path / "trabajo"
    for d in (home, trabajo, home / ".config", home / ".cache", home / ".local" / "share", home / ".local" / "state"):
        d.mkdir(parents=True, exist_ok=True)
    env = {k: v for k, v in os.environ.items() if not k.startswith(("LOG_FILE", "SGDP_USB", "GITHUB_TOKEN"))}
    env.update({
        "HOME": str(home),
        "XDG_CONFIG_HOME": str(home / ".config"),
        "XDG_CACHE_HOME": str(home / ".cache"),
        "XDG_DATA_HOME": str(home / ".local" / "share"),
        "XDG_STATE_HOME": str(home / ".local" / "state"),
        "PYTHONDONTWRITEBYTECODE": "1",
        "TERM": env.get("TERM") or "dumb",
        "NO_COLOR": "1",
        "LC_ALL": "C.UTF-8",
    })
    return home, trabajo, env


def correr_sin_escribir(cmd: list[str], raiz_tmp: Path, cwd: Path, env: dict, *, rc_esperado=(0,), entrada="",
                        timeout=120) -> subprocess.CompletedProcess:
    """Corre ``cmd`` y falla si cambió algo en ``raiz_tmp`` o en el repo, o si el código de salida no es el esperado."""
    antes_tmp, antes_repo = instantanea(raiz_tmp), instantanea(REPO)
    r = subprocess.run(cmd, cwd=cwd, env=env, input=entrada, capture_output=True, text=True, timeout=timeout)
    salida = f"\n--- stdout ---\n{r.stdout[-3000:]}\n--- stderr ---\n{r.stderr[-3000:]}"
    cambios = diferencias(antes_tmp, instantanea(raiz_tmp)) + [f"repo: {c}" for c in diferencias(antes_repo, instantanea(REPO))]
    assert not cambios, "la simulación escribió:\n" + "\n".join(cambios) + salida
    assert r.returncode in rc_esperado, f"código de salida {r.returncode}{salida}"
    return r


def requiere(*binarios: str):
    falta = [b for b in binarios if shutil.which(b) is None]
    return pytest.mark.skipif(bool(falta), reason=f"falta en PATH: {', '.join(falta)}")


def requiere_modulos(*modulos: str):
    import importlib.util
    falta = [m for m in modulos if importlib.util.find_spec(m) is None]
    return pytest.mark.skipif(bool(falta), reason=f"faltan módulos de Python: {', '.join(falta)}")


PY = sys.executable


# --------------------------------------------------------------------------- sistema

@pytest.mark.parametrize("sub", ["instalar", "desinstalar", "estado"])
def test_alerta_ram_sin_aplicar(entorno, sub):
    """Sin ``--aplicar``, instalar y desinstalar solo informan; estado solo lee."""
    home, trabajo, env = entorno
    correr_sin_escribir(["bash", str(REPO / "script_alerta_ram" / "main.sh"), sub], home.parent, trabajo, env)


def test_alerta_ram_aplicar_fuera_de_lugar(entorno):
    """``--aplicar`` con un subcomando que no escribe es un error de argumentos (2), sin escribir."""
    home, trabajo, env = entorno
    correr_sin_escribir(["bash", str(REPO / "script_alerta_ram" / "main.sh"), "estado", "--aplicar"],
                        home.parent, trabajo, env, rc_esperado=(2,))


@requiere("snap")
@pytest.mark.parametrize("sub", ["estado", "limpiar", "instalar", "desinstalar"])
def test_snaps_viejos_sin_aplicar(entorno, sub):
    """Sin ``--aplicar``, snaps_viejos solo lee ``snap list --all`` y muestra lo que haría."""
    home, trabajo, env = entorno
    correr_sin_escribir(["bash", str(REPO / "script_snaps_viejos" / "main.sh"), sub], home.parent, trabajo, env)


def test_snaps_viejos_aplicar_sin_confirmar(entorno):
    """``estado --aplicar`` es un error de argumentos; ``limpiar --aplicar`` sin terminal ni ``--si`` no retira nada."""
    home, trabajo, env = entorno
    main = str(REPO / "script_snaps_viejos" / "main.sh")
    correr_sin_escribir(["bash", main, "estado", "--aplicar"], home.parent, trabajo, env, rc_esperado=(2,))
    if shutil.which("snap"):
        correr_sin_escribir(["bash", main, "limpiar", "--aplicar"], home.parent, trabajo, env, rc_esperado=(0, 2))


def test_snaps_viejos_cuales_son_viejas():
    """Una revisión es vieja si la columna Notes (la última) dice «disabled», sola o con otras notas."""
    muestra = (
        "Name     Version  Rev    Tracking       Publisher   Notes\n"
        "core24   20260824 2124   latest/stable  canonical**  base,disabled\n"
        "core24   20261001 2200   latest/stable  canonical**  base\n"
        "firefox  158.0-2  9057   latest/stable  mozilla**    disabled\n"
        "firefox  159.0-1  9137   latest/stable  mozilla**    -\n"
        "disabled 1.0      7      latest/stable  alguien      -\n"
    )
    suite = REPO / "script_snaps_viejos"
    r = subprocess.run(["bash", "-c", f'source "{suite}/config.sh"; source "{suite}/lib/logger.sh"; '
                        f'source "{suite}/lib/snaps.sh"; revisiones_viejas -'],
                       input=muestra, capture_output=True, text=True, timeout=30)
    assert r.returncode == 0, r.stderr
    assert r.stdout.split("\n")[:-1] == ["core24 2124", "firefox 9057"]


@pytest.mark.parametrize("sub", ["estado", "limpiar", "avisar", "instalar", "desinstalar"])
def test_limpiar_caches_sin_aplicar(entorno, sub):
    """Sin ``--aplicar`` ninguna suborden escribe: ``estado`` y ``avisar`` solo leen; las otras informan.

    Con el ``HOME`` temporal, las cachés que mira no existen, y preguntar a flatpak por una
    instalación inexistente la crearía: por eso la suite comprueba antes la carpeta.
    """
    home, trabajo, env = entorno
    correr_sin_escribir(["bash", str(REPO / "script_limpiar_caches" / "main.sh"), sub], home.parent, trabajo, env)


@pytest.mark.parametrize("sub", ["estado", "avisar"])
def test_limpiar_caches_aplicar_fuera_de_lugar(entorno, sub):
    """``--aplicar`` con una suborden que solo lee es un error de argumentos (2), sin escribir."""
    home, trabajo, env = entorno
    correr_sin_escribir(["bash", str(REPO / "script_limpiar_caches" / "main.sh"), sub, "--aplicar"],
                        home.parent, trabajo, env, rc_esperado=(2,))


def test_limpiar_caches_nunca_protege():
    """La lista NUNCA protege en los dos sentidos: lo que está dentro y lo que contiene una protegida."""
    suite = REPO / "script_limpiar_caches"
    guion = (f'source "{suite}/config.sh"; source "{suite}/lib/logger.sh"; source "{suite}/lib/entradas.sh"; '
             'for p in "$@"; do if protegida "$p"; then echo "protegida"; else echo "libre"; fi; done')
    casos = [
        ("$HOME/Pictures/2024/foto.jpg", "protegida"),   # dentro de una protegida
        ("$HOME/.config/Claude", "protegida"),           # contiene Partitions
        ("$HOME/.claude", "protegida"),                  # contiene .claude/projects
        ("$HOME/.config/Claude/Cache", "libre"),         # hermana de Partitions: sí se limpia
        ("$HOME/.cache/matplotlib", "libre"),
    ]
    r = subprocess.run(["bash", "-c", guion, "--", *[c.replace("$HOME", str(Path.home())) for c, _ in casos]],
                       capture_output=True, text=True, timeout=30)
    assert r.returncode == 0, r.stderr
    assert r.stdout.split() == [esperado for _, esperado in casos]


def test_limpiar_caches_bleachbit_no_se_le_pregunta_en_vano(entorno):
    """Con un ``HOME`` temporal, a BleachBit no se le pregunta: hacerlo escribiría su ``bleachbit.ini``.

    ``bleachbit --preview`` no borra nada, pero crea su archivo de configuración si no existe —la misma
    trampa que flatpak con su instalación—, y la simulación no debe escribir. Por eso la entrada exige
    que el ``.ini`` ya esté; aquí no está, así que la entrada se salta y nada se escribe.
    """
    home, trabajo, env = entorno
    r = correr_sin_escribir(["bash", str(REPO / "script_limpiar_caches" / "main.sh"), "estado"],
                            home.parent, trabajo, env)
    assert "BleachBit no está instalado o nunca se abrió" in r.stdout
    assert not (home / ".config" / "bleachbit").exists()


@pytest.mark.parametrize("tamano, esperado", [
    ("552.5MB", 552_500_000),      # decimal, como lo escribe por omisión (units_iec = False)
    ("1.5GiB", 1_610_612_736),     # binario, si se configuran unidades IEC
    ("4.1kB", 4_100),
    ("0B", 0),
])
def test_limpiar_caches_bleachbit_unidades(tmp_path, tamano, esperado):
    """Las cifras de BleachBit llegan con unidad en el texto: se convierten a bytes, decimales o IEC.

    Un ``bleachbit`` de pega en el PATH devuelve una previsualización fija: así se prueba la conversión
    sin depender de la herramienta ni de lo que haya hoy en el disco.
    """
    casa = tmp_path / "casa"
    (casa / ".config" / "bleachbit").mkdir(parents=True)
    (casa / ".config" / "bleachbit" / "bleachbit.ini").write_text("[bleachbit]\n", encoding="utf-8")
    falso = tmp_path / "bin"
    falso.mkdir()
    (falso / "bleachbit").write_text(
        "#!/bin/sh\n"
        f'echo "Disk space to be recovered: {tamano}"\n'
        'echo "Files to be deleted: 3041"\n', encoding="utf-8")
    (falso / "bleachbit").chmod(0o755)

    suite = REPO / "script_limpiar_caches"
    guion = (f'source "{suite}/config.sh"; source "{suite}/lib/logger.sh"; '
             f'source "{suite}/lib/entradas.sh"; bleachbit_cifras thumbnails.cache')
    env = {k: v for k, v in os.environ.items() if not k.startswith(("XDG_", "LOG_FILE"))}
    env.update({"HOME": str(casa), "PATH": f"{falso}:{env['PATH']}", "LC_ALL": "C.UTF-8"})
    r = subprocess.run(["bash", "-c", guion], env=env, capture_output=True, text=True, timeout=30)
    assert r.returncode == 0, r.stderr
    assert r.stdout.split() == [str(esperado), "3041"]


def test_limpiar_caches_umbrales_y_exclusiones(tmp_path):
    """Sobre una casa falsa: los umbrales de tamaño y de antigüedad deciden, y lo excluido no se toca.

    La suite mide bloques en disco, no tamaño aparente, así que lo que tiene que pasar (o no pasar) un
    umbral de tamaño se reserva con ``posix_fallocate``: bloques de verdad, en milisegundos y sin
    escribir datos. Donde el tamaño no decide basta un archivo disperso (``truncate``), que no gasta
    disco. ``--aplicar --si`` debe dejar exactamente lo que está bajo un umbral o protegido, y al final
    la prueba borra lo suyo para no dejar cientos de MB en la carpeta temporal de pytest.
    """
    casa = tmp_path / "casa"
    claude = casa / ".config" / "Claude"
    zen = casa / ".var" / "app" / "app.zen_browser.zen" / "cache"
    for d in (claude / "vm_bundles", claude / "Cache", claude / "Code Cache", claude / "logs",
              claude / "Partitions" / "sesion", claude / "claude-code", casa / ".cache" / "viejo",
              casa / ".cache" / "de hoy", casa / ".local" / "share" / "Trash" / "files",
              casa / ".local" / "share" / "Trash" / "info", casa / "Pictures", casa / ".claude" / "projects",
              zen):
        d.mkdir(parents=True, exist_ok=True)

    def archivo(ruta: Path, mb: int, dias: int = 0, *, reservado: bool = False):
        """``ruta`` de ``mb``: con bloques de verdad si un umbral de tamaño la mira, dispersa si no."""
        with open(ruta, "wb") as f:
            if reservado:
                os.posix_fallocate(f.fileno(), 0, mb * 1024 * 1024)
            else:
                f.truncate(mb * 1024 * 1024)
        if dias:
            edad = os.path.getmtime(ruta) - dias * 86400
            os.utime(ruta, (edad, edad))

    archivo(claude / "vm_bundles" / "imagen.qcow2", 201, reservado=True)   # sobre el mínimo de 200 MB
    archivo(claude / "Cache" / "data_1", 101, reservado=True)              # sobre el mínimo de 100 MB
    archivo(claude / "Code Cache" / "js", 50, reservado=True)               # BAJO el mínimo: sobrevive
    archivo(zen / "entries", 101, reservado=True)                           # sobre el mínimo de 100 MB
    archivo(claude / "logs" / "viejo.log", 5, dias=30)
    archivo(claude / "logs" / "de-hoy.log", 1)                  # menos de 7 días: sobrevive
    for version, dias in (("2.1.1", 40), ("2.1.2", 20), ("2.1.330", 0)):
        (claude / "claude-code" / version).mkdir(exist_ok=True)
        archivo(claude / "claude-code" / version / "bundle", 70, reservado=True)   # 210 MB entre las tres
        if dias:
            edad = os.path.getmtime(claude / "claude-code" / version) - dias * 86400
            os.utime(claude / "claude-code" / version, (edad, edad))
    archivo(casa / ".cache" / "viejo" / "modelo.bin", 80)
    os.utime(casa / ".cache" / "viejo", (os.path.getmtime(casa / ".cache" / "viejo") - 20 * 86400,) * 2)
    archivo(casa / ".cache" / "de hoy" / "x", 10)               # menos de 14 días: sobrevive
    archivo(casa / ".local" / "share" / "Trash" / "files" / "informe viejo.pdf", 30)
    (casa / ".local" / "share" / "Trash" / "info" / "informe viejo.pdf.trashinfo").write_text("[Trash Info]\n")
    os.utime(casa / ".local" / "share" / "Trash" / "info" / "informe viejo.pdf.trashinfo",
             (os.path.getmtime(casa / ".local" / "share" / "Trash" / "info" / "informe viejo.pdf.trashinfo") - 60 * 86400,) * 2)
    archivo(casa / ".local" / "share" / "Trash" / "files" / "reciente.pdf", 7)
    (casa / ".local" / "share" / "Trash" / "info" / "reciente.pdf.trashinfo").write_text("[Trash Info]\n")
    archivo(casa / "Pictures" / "album.tar", 500)               # excluida: ni se mira, así que dispersa
    (claude / "Partitions" / "sesion" / "cookies").write_text("sesion\n")     # excluida
    (casa / ".claude" / "projects" / "una.jsonl").write_text("historial\n")   # excluida

    env = {k: v for k, v in os.environ.items() if not k.startswith(("XDG_", "LOG_FILE"))}
    env.update({"HOME": str(casa), "TERM": "dumb", "NO_COLOR": "1", "LC_ALL": "C.UTF-8",
                "PYTHONDONTWRITEBYTECODE": "1"})
    main = str(REPO / "script_limpiar_caches" / "main.sh")

    antes = instantanea(casa)
    simulada = subprocess.run(["bash", main, "limpiar"], env=env, capture_output=True, text=True, timeout=120)
    assert simulada.returncode == 0, simulada.stderr
    assert not diferencias(antes, instantanea(casa)), "la simulación escribió en la casa falsa"

    aplicada = subprocess.run(["bash", main, "limpiar", "--aplicar", "--si"], env=env,
                              capture_output=True, text=True, timeout=180)
    assert aplicada.returncode == 0, aplicada.stderr
    quedan = {str(p.relative_to(casa)) for p in casa.rglob("*") if p.is_file()}
    assert quedan == {
        ".config/Claude/Code Cache/js",            # bajo el mínimo de tamaño
        ".config/Claude/logs/de-hoy.log",          # bajo el mínimo de edad
        ".config/Claude/claude-code/2.1.330/bundle",   # la versión más nueva se guarda
        ".cache/de hoy/x",                         # bajo el mínimo de edad
        ".local/share/Trash/files/reciente.pdf",   # bajo los días de gracia
        ".local/share/Trash/info/reciente.pdf.trashinfo",
        "Pictures/album.tar",                      # excluida en NUNCA
        ".config/Claude/Partitions/sesion/cookies",
        ".claude/projects/una.jsonl",
    }
    # la prueba reservó ~680 MB de bloques de verdad: se los lleva, que el disco del autor es el motivo
    # de esta suite y pytest conserva las carpetas de las tres últimas corridas
    shutil.rmtree(casa, ignore_errors=True)


# --------------------------------------------------------------------------- multimedia

# Las de audio, video, transcripción y fotos viven desde el 2026-10-31 en raphi (backends/ y su motor); su prueba de
# simulación, en raphi/tests/test_backends_medios.py.


# --------------------------------------------------------------------------- sincronización

def test_sync_usb_dry_run(entorno):
    """Dos carpetas temporales hacen de laptop y de USB; la clave es de prueba y llega por el entorno."""
    home, trabajo, env = entorno
    local, usb = trabajo / "local", trabajo / "usb"
    (local / "SGDP" / "2026").mkdir(parents=True)
    (local / "SGDP" / "2026" / "oficio.txt").write_text("local\n", encoding="utf-8")
    (usb / "SGDP").mkdir(parents=True)
    (usb / "SGDP" / "otro.txt").write_text("usb\n", encoding="utf-8")
    env = dict(env, SGDP_USB_CLAVE="clave-de-prueba", SGDP_USB_CLAVE_ESPERADA="clave-de-prueba")
    correr_sin_escribir([PY, str(REPO / "script_sync_usb" / "main.py"), "--local", str(local / "SGDP"),
                         "--usb", str(usb), "--dry-run"], home.parent, trabajo, env)
