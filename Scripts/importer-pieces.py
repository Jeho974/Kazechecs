#!/usr/bin/env python3
"""Range des jeux de pièces SVG libres dans un catalogue de ressources Xcode.

Usage : importer-pieces.py <dossier contenant chessnut/ merida/ rhosgfx/> <Pieces.xcassets>
"""
import json, pathlib, re, sys

source, cible = map(pathlib.Path, sys.argv[1:3])
info = {"info": {"author": "xcode", "version": 1}}
types = {"K": "roi", "Q": "dame", "R": "tour", "B": "fou", "N": "cavalier", "P": "pion"}
(cible).mkdir(parents=True, exist_ok=True)
(cible / "Contents.json").write_text(json.dumps(info, indent=2) + "\n")
for jeu in ("chessnut", "merida", "rhosgfx"):
    for c, couleur in (("w", "blanc"), ("b", "noir")):
        for l, nom in types.items():
            svg = (source / jeu / f"{c}{l}.svg").read_text()
            svg = re.sub(r'\sstyle="color-scheme:light only"', "", svg)
            d = cible / f"{jeu}-{nom}-{couleur}.imageset"
            d.mkdir(exist_ok=True)
            (d / "piece.svg").write_text(svg)
            (d / "Contents.json").write_text(json.dumps({
                "images": [{"filename": "piece.svg", "idiom": "universal"}], **info,
                "properties": {"preserves-vector-representation": True}}, indent=2) + "\n")
