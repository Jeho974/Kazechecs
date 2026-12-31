#!/usr/bin/env python3
"""Assemble les contenus écrits à la main en JSON lus par le module Swift `Contenus`."""
import importlib, json, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).parent))
D = pathlib.Path(__file__).resolve().parents[2] / "Paquets/KazCoeur/Sources/Contenus/Ressources"
D.mkdir(parents=True, exist_ok=True)


def ecrire(nom, v):
    (D / nom).write_text(json.dumps(v, ensure_ascii=False, indent=1) + "\n")
    print(nom, len(v))


lecons = []
for n in range(1, 7):
    try: lecons += importlib.import_module(f"niveau{n}").LECONS
    except ModuleNotFoundError as e:
        if e.name != f"niveau{n}": raise
# Compléments : après le choix des puzzles des autres leçons, puis rangés à la fin de leur niveau.
_plus = importlib.import_module("complements").LECONS
for l in _plus: l["complement"] = True
lecons = sorted(lecons + _plus, key=lambda l: l["niveau"])
from outils import ajouter_tests
ajouter_tests(lecons)
ids = [l["id"] for l in lecons]
assert len(ids) == len(set(ids)), "identifiants en double"
ecrire("lecons.json", lecons)
# Coups à retrouver, choisis par `trouver.py` avec Stockfish.
_trouver = json.loads((pathlib.Path(__file__).parent / "celebres_exercices.json").read_text())
for p in importlib.import_module("celebres").PARTIES: p["trouver"] = _trouver[p["id"]]
for m, c in [("finales", "FINALES"), ("ouvertures", "OUVERTURES"), ("celebres", "PARTIES"), ("glossaire", "TERMES")]:
    try: ecrire(m + ".json", getattr(importlib.import_module(m), c))
    except ModuleNotFoundError as e:
        if e.name != m: raise
