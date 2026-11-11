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
