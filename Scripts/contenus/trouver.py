#!/usr/bin/env python3
"""Choisit, avec Stockfish, les coups à retrouver dans les parties célèbres : le coup joué par le vainqueur est le meilleur, et nettement devant le deuxième.

Usage : trouver.py <stockfish> → écrit celebres_exercices.json, lu par compiler.py.
"""
import concurrent.futures as cf, json, pathlib, sys
import chess, chess.engine
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from celebres import PARTIES


def gain(s): return s.wdl(model="sf16").expectation() * 100
def partie(p):
    m = chess.engine.SimpleEngine.popen_uci(sys.argv[1]); m.configure({"Threads": 1, "Hash": 128})
    b, r = chess.Board(), []
    v = {"1-0": chess.WHITE, "0-1": chess.BLACK}.get(p["resultat"])
    for i, u in enumerate(p["coups"]):
        c = chess.Move.from_uci(u)
        if b.turn == v and i >= 12 and b.legal_moves.count() > 5:
            l = m.analyse(b, chess.engine.Limit(depth=20), multipv=2)
            a, d = (gain(x["score"].pov(v)) for x in l)
            mats = [x["score"].pov(v).mate() for x in l]
            # Deux mats : les deux réponses gagnent, l'exercice serait injuste. Reprise évidente : sans intérêt.
            reprise = i and b.is_capture(c) and chess.Move.from_uci(p["coups"][i - 1]).to_square == c.to_square
            if l[0]["pv"][0] == c and a - d >= 15 and a >= 50 and not (mats[1] and mats[1] > 0) and not reprise: r.append((a - d, i + 1))
        b.push(c)
    m.quit()
    return p["id"], sorted(x[1] for x in sorted(r, reverse=True)[:6])


with cf.ThreadPoolExecutor() as ex: d = dict(ex.map(partie, PARTIES))
(pathlib.Path(__file__).parent / "celebres_exercices.json").write_text(json.dumps(d, indent=1, sort_keys=True) + "\n")
print(d, sum(map(len, d.values())))
