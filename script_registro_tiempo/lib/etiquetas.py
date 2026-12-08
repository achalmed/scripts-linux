"""script_registro_tiempo/lib/etiquetas.py — una sola regla de etiquetas en Super Productivity.

El proyecto dice QUÉ (el curso, el cliente, el tema); la etiqueta dice QUÉ CLASE DE TRABAJO es, de una lista corta
(`etiquetas.tipos` en registro-tiempo.yml). Cada tarea principal lleva exactamente un tipo; las subtareas no llevan
ninguno (heredan el de su madre, también en el tiempo por etiqueta de la nota semanal). Las etiquetas propias de SP
(«Hoy», las de la matriz de Eisenhower y la del tablero) se conservan siempre.

Qué tipo recibe una tarea principal, en este orden:
1. el tipo que ya tiene (si tiene varios, el de su proyecto si está entre ellos; si no, el primero de la lista);
2. la equivalencia de una etiqueta vieja (`equivalencias`), para las que dicen algo que el proyecto no;
3. una parte de su título (`por_titulo`), para los proyectos que mezclan clases de trabajo, como la rutina;
4. el tipo de su proyecto (`por_proyecto`; un proyecto con `null` no impone ninguno, como la bandeja);
5. `resto` (los cursos).
Lo que el autor etiquete a mano con un tipo se respeta; solo se ordena lo que sobra o falta.
"""
from __future__ import annotations

from collections import Counter
from dataclasses import dataclass

SISTEMA = ("TODAY", "EM_URGENT", "EM_IMPORTANT", "KANBAN_IN_PROGRESS")   # ids fijos de SP: no se tocan


@dataclass
class Cambio:
    tarea: dict
    tag_ids: list[str]
    tipo: str | None          # el tipo que queda (None en subtareas y en proyectos sin tipo)


def ids_por_titulo(tags: list[dict]) -> dict[str, str]:
    """{título en minúsculas: id}; con dos del mismo nombre, la que más tareas tiene."""
    salida: dict[str, dict] = {}
    for t in tags:
        clave = t["title"].lower()
        if clave not in salida or len(t.get("taskIds") or []) > len(salida[clave].get("taskIds") or []):
            salida[clave] = t
    return {k: v["id"] for k, v in salida.items()}


def tipo_de(tarea: dict, proyecto: str, cfg: dict, titulo_de: dict[str, str]) -> str | None:
    tipos = [t.lower() for t in cfg.get("tipos", {})]
    por_proyecto = {k.lower(): (v.lower() if v else None) for k, v in (cfg.get("por_proyecto") or {}).items()}
    del_proyecto = por_proyecto.get(proyecto.lower(), (cfg.get("resto") or "").lower() or None)
    propios = [titulo_de.get(i, "").lower() for i in tarea.get("tagIds") or [] if i not in SISTEMA]
    ya = [t for t in tipos if t in propios]
    if ya:
        return del_proyecto if del_proyecto in ya else ya[0]
    equivalencias = {k.lower(): v.lower() for k, v in (cfg.get("equivalencias") or {}).items() if v}
    for e in propios:
        if e in equivalencias:
            return equivalencias[e]
    titulo = (tarea.get("title") or "").lower()
    for parte, tipo in (cfg.get("por_titulo") or {}).items():
        if tipo and parte.lower() in titulo:
            return tipo.lower()
    return del_proyecto


def planear(tareas: list[dict], proyectos: dict[str, str], tags: list[dict], cfg: dict) -> list[Cambio]:
    """Los cambios de etiquetas que dejan todo con la regla; `proyectos` es {id: título}."""
    titulo_de = {t["id"]: t["title"] for t in tags}
    id_de = ids_por_titulo(tags)
    cambios: list[Cambio] = []
    for t in tareas:
        actuales = list(t.get("tagIds") or [])
        sistema = [i for i in actuales if i in SISTEMA]
        if t.get("parentId"):
            tipo, nuevos = None, sistema
        else:
            tipo = tipo_de(t, proyectos.get(t.get("projectId"), ""), cfg, titulo_de)
            nuevos = ([id_de[tipo]] if tipo in id_de else []) + sistema
        if sorted(nuevos) != sorted(actuales):
            cambios.append(Cambio(tarea=t, tag_ids=nuevos, tipo=tipo))
    return cambios


def resumen(tareas: list[dict], cambios: list[Cambio], tags: list[dict], cfg: dict) -> dict:
    """Cuántas tareas quedan con cada tipo, qué tipos faltan en SP y qué etiquetas quedan sin uso (para borrarlas)."""
    nuevos = {c.tarea["id"]: c.tag_ids for c in cambios}
    titulo_de = {t["id"]: t["title"] for t in tags}
    usados: Counter = Counter()
    for t in tareas:
        for i in nuevos.get(t["id"], t.get("tagIds") or []):
            usados[i] += 1
    tipos = {t.lower() for t in cfg.get("tipos", {})}
    id_de = ids_por_titulo(tags)
    return {
        "por_tipo": {titulo_de[i]: n for i, n in usados.most_common() if i not in SISTEMA},
        "faltan": sorted(t for t in tipos if t not in id_de),
        "sobran": sorted((t for t in tags if t["id"] not in SISTEMA
                          and not (t["title"].lower() in tipos and id_de.get(t["title"].lower()) == t["id"])),
                         key=lambda t: t["title"].lower()),
    }
