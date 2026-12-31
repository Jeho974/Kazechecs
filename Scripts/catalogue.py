#!/usr/bin/env python3
"""Écrit les pluriels français dans le catalogue de chaînes (les autres clés sont ajoutées par la synchronisation Xcode en CI).

Usage : catalogue.py <Localizable.xcstrings>
"""
import json, pathlib, sys

# Clé du code (au pluriel) → forme au singulier. En français, 0 et 1 prennent le singulier.
PLURIELS = {
    "%lld positions à revoir maintenant.": "%lld position à revoir maintenant.", "%lld puzzles à revoir": "%lld puzzle à revoir", "%lld habitudes repérées": "%lld habitude repérée",
    "Calculé à partir de %lld parties analysées et de tes derniers puzzles.": "Calculé à partir de %lld partie analysée et de tes derniers puzzles.",
    "Sur tes %lld dernières parties analysées.": "Sur ta dernière partie analysée.",
    "%lld fois, dans %lld parties sur %lld": None, "Revient dans %lld parties sur %lld": None,
    "%lld minutes": "%lld minute", "%lld positions à revoir": "%lld position à revoir", "%lld réussis": "%lld réussi", "%lld lignes": "%lld ligne", "%lld cœurs": "%lld cœur",
    "%lld puzzles par jour": "%lld puzzle par jour", "%lld lignes à revoir": "%lld ligne à revoir", "%lld lignes retenues": "%lld ligne retenue", "%lld lignes révisées.": "%lld ligne révisée.",
    "%lld sauts": "%lld saut", "Ligne terminée, avec %lld erreurs.": "Ligne terminée, avec %lld erreur.", "Revoir %lld puzzles": "Revoir %lld puzzle", "Rejouer %lld erreurs de tes parties": "Rejouer %lld erreur de tes parties",
    "Réviser %lld lignes d'ouverture": "Réviser %lld ligne d'ouverture", "%lld puzzles à ton niveau": "%lld puzzle à ton niveau", "%lld jours d'affilée. À demain !": "%lld jour d'affilée. À demain !",
    "%lld parties ajoutées à ta bibliothèque.": "%lld partie ajoutée à ta bibliothèque.", "%lld parties illisibles ignorées.": "%lld partie illisible ignorée.", "%lld parties déjà présentes.": "%lld partie déjà présente.",
    "Cette fois, l'adversaire gagne : il a un mat forcé en %lld coups.": "Cette fois, l'adversaire gagne : il a un mat forcé en %lld coup.",
    "%lld exercices sur %lld réussis du premier coup.": None, "%lld réussis, %lld manqués.": None, "%lld gagnées, %lld nulles, %lld perdues": None, "%lld cases trouvées sur %lld": None,
}
# Phrases à plusieurs nombres : substitutions indépendantes.
MULTIPLES = {
    "%lld fois, dans %lld parties sur %lld": ("%1$lld fois, dans %#@b@ sur %3$lld", [("b", 2, "%arg partie", "%arg parties")]),
    "Revient dans %lld parties sur %lld": ("Revient dans %#@a@ sur %2$lld", [("a", 1, "%arg partie", "%arg parties")]),
    "%lld exercices sur %lld réussis du premier coup.": ("%#@a@ sur %2$lld du premier coup.", [("a", 1, "%arg exercice réussi", "%arg exercices réussis")]),
    "%lld réussis, %lld manqués.": ("%#@a@, %#@b@.", [("a", 1, "%arg réussi", "%arg réussis"), ("b", 2, "%arg manqué", "%arg manqués")]),
    "%lld gagnées, %lld nulles, %lld perdues": ("%#@a@, %#@b@, %#@c@", [("a", 1, "%arg gagnée", "%arg gagnées"), ("b", 2, "%arg nulle", "%arg nulles"), ("c", 3, "%arg perdue", "%arg perdues")]),
    "%lld cases trouvées sur %lld": ("%#@a@ sur %2$lld", [("a", 1, "%arg case trouvée", "%arg cases trouvées")]),
}
u = lambda s: {"stringUnit": {"state": "translated", "value": s}}
p = pathlib.Path(sys.argv[1])
c = json.loads(p.read_text()) if p.exists() else {"sourceLanguage": "fr", "strings": {}, "version": "1.0"}
for k, un in PLURIELS.items():
    if un: l = {"variations": {"plural": {"one": u(un), "other": u(k)}}}
    else:
        f, subs = MULTIPLES[k]
        l = {**u(f), "substitutions": {n: {"argNum": i, "formatSpecifier": "lld", "variations": {"plural": {"one": u(a), "other": u(b)}}} for n, i, a, b in subs}}
    c["strings"].setdefault(k, {})["localizations"] = {"fr": l}
p.write_text(json.dumps(c, ensure_ascii=False, indent=2, sort_keys=True) + "\n")
