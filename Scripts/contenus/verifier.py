#!/usr/bin/env python3
"""Contrôle chaque position et chaque solution des contenus avec Stockfish. La moindre erreur fait échouer la CI.

Usage : verifier.py <binaire stockfish> [--profondeur 18] [--seulement id,id]
"""
import argparse, concurrent.futures as cf, json, math, os, pathlib, sys, threading
import chess, chess.engine

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from outils import cases_attendues

RACINE = pathlib.Path(__file__).resolve().parents[2]
DOSSIER = RACINE / "Paquets/KazCoeur/Sources/Contenus/Ressources"
local = threading.local()
moteurs = []


def gain(s):
    """Probabilité de gain (0…100) du camp au trait, même formule que l'app."""
    if s.is_mate():
        return 100.0 if s.mate() > 0 else 0.0
    return 100 / (1 + math.exp(-0.00368208 * max(-1500, min(1500, s.score()))))


def analyser(b, n=1, prof=None, coups=None):
    if not hasattr(local, "m"):
        local.m = chess.engine.SimpleEngine.popen_uci(A.moteur)
        local.m.configure({"Threads": 1, "Hash": 64})
        moteurs.append(local.m)
    return local.m.analyse(b, chess.engine.Limit(depth=prof or A.profondeur, time=20), multipv=n, root_moves=coups, game=object())


def score_apres(b, m):
    """Gain, pour celui qui joue m, après m."""
    c = b.copy(); c.push(m)
    if c.is_checkmate(): return 100.0
    if c.is_stalemate() or c.is_insufficient_material(): return 50.0
    return gain(analyser(b, coups=[m])[0]["score"].relative)


def qcm(b, k):
    genre, _, arg = k.partition(":")
    if genre == "mat": return b.is_checkmate()
    if genre == "pasMat": return not b.is_checkmate()
    if genre == "pat": return b.is_stalemate()
    if genre == "coup": return chess.Move.from_uci(arg) in b.legal_moves
    if genre == "sansCoup": return chess.Move.from_uci(arg) not in b.legal_moves
    if b.is_insufficient_material(): g = 50.0
    else:
        s = analyser(b, prof=max(A.profondeur, 24))[0]["score"].white(); g = gain(s)
    if genre == "nulle": return 30 <= g <= 70
    if genre == "blancs": return g >= (float(arg) if arg else 85)
    if genre == "noirs": return g <= 100 - (float(arg) if arg else 85)
    if genre == "materiel":   # différence de points Blancs − Noirs
        v = {1: 1, 2: 3, 3: 3, 4: 5, 5: 9, 6: 0}
        return sum(v[p.piece_type] * (1 if p.color else -1) for p in b.piece_map().values()) == int(arg)
    raise ValueError(k)


def exercice(nom, e):
    r = []
    b = chess.Board(e["fen"]) if "fen" in e else None
    if b and not b.is_valid(): return [f"{nom} : position invalide"]
    t = e["type"]
    if t == "cases":
        if sorted(cases_attendues(e["fen"], e["controle"])) != sorted(e["cases"]): r.append(f"{nom} : cases {e['controle']}")
    elif t == "qcm":
        if not 0 <= e["bonne"] < len(e["choix"]): r.append(f"{nom} : réponse hors liste")
        if b and "controle" not in e: r.append(f"{nom} : position sans contrôle")
        if b and "controle" in e and not qcm(b, e["controle"]): r.append(f"{nom} : contrôle {e['controle']} faux")
    elif t == "jouer":
        g = gain(analyser(b, prof=max(A.profondeur, 24))[0]["score"].relative)
        if e["objectif"] == "nulle" and not 25 <= g <= 75: r.append(f"{nom} : nulle, mais gain {g:.0f} %")
        # Fou et cavalier, ou dame contre tour : gains théoriques établis, que l'évaluation statique sous-estime.
        if e["objectif"] != "nulle" and g < (60 if e.get("theorique") else 85): r.append(f"{nom} : {e['objectif']}, mais gain {g:.0f} %")
    elif t == "coup":
        acc = e.get("acceptes", []); strat = e.get("strategique"); puzzle = "source" in e
        for i, u in enumerate(e["solution"]):
            m = chess.Move.from_uci(u)
            if m not in b.legal_moves: return r + [f"{nom} : coup illégal {u}"]
            if i % 2 == 0:
                l = analyser(b, 3)
                best = gain(l[0]["score"].relative)
                permis = {u} | (set(acc) if i == 0 else set())
                for a in sorted(permis):
                    am = chess.Move.from_uci(a)
                    if am not in b.legal_moves: r.append(f"{nom} : coup accepté illégal {a}"); continue
                    apres = best if am == l[0]['pv'][0] else score_apres(b, am); perte = best - apres
                    # Un exercice stratégique reste juste si la position demeure totalement gagnante.
                    if perte > (8 if strat else 5) and not (strat and apres >= 82): r.append(f"{nom} : {b.san(am)} perd {perte:.0f} % (meilleur {b.san(l[0]['pv'][0])}) {b.fen()}")
                if not strat and not puzzle:
                    c = b.copy(); c.push(m)
                    for x in l:
                        v = x["pv"][0]
                        if v.uci() in permis: continue
                        if best - gain(x["score"].relative) < 5 and not (c.is_checkmate() and x["score"].relative != chess.engine.Mate(1)):
                            r.append(f"{nom} : autre bon coup {b.san(v)} ({x['score'].relative}) que {b.san(m)} ({l[0]['score'].relative}) {b.fen()}")
            b.push(m)
        if "mat" in e["consigne"].lower().replace(",", " ").replace(".", " ").split() and not strat and not b.is_checkmate():
            r.append(f"{nom} : la solution ne se termine pas par un mat")
    return r


def demonstration(nom, d):
    r, b = [], chess.Board(d["fen"])
    for i, e in enumerate(d["etapes"]):
        m = chess.Move.from_uci(e["coup"])
        if m not in b.legal_moves: return r + [f"{nom} : démonstration, coup illégal {e['coup']}"]
        perte = gain(analyser(b, prof=16)[0]["score"].relative) - score_apres(b, m)
        if e.get("faute"):
            if perte < 6: r.append(f"{nom} : démo {i} {b.san(m)} annoncé comme faute, perte {perte:.0f} %")
        elif perte > 12: r.append(f"{nom} : démo {i} {b.san(m)} perd {perte:.0f} % {b.fen()}")
        b.push(m)
    return r


def finale(f): return exercice("finale " + f["id"], dict(type="jouer", **{k: f[k] for k in ("fen", "objectif", "theorique") if k in f})) + \
    (demonstration("finale " + f["id"], f["demonstration"]) if f.get("demonstration") else [])


def ouverture(o):
    r = []
    for l in o["lignes"]:
        b = chess.Board()
        for i, u in enumerate(l["coups"]):
            m = chess.Move.from_uci(u)
            if m not in b.legal_moves: r.append(f"ouverture {o['id']} : {l['nom']} illégal {u}"); break
            b.push(m)
        else:
            g = (0.0 if b.turn else 100.0) if b.is_checkmate() else gain(analyser(b, prof=20)[0]["score"].white())
            if not (28 <= g <= 72) and not l.get("piege"): r.append(f"ouverture {o['id']} / {l['nom']} : {g:.0f} % pour les Blancs")
            if l.get("piege") and not ((g >= 65) if l["piege"] == "blancs" else (g <= 35)): r.append(f"ouverture {o['id']} / {l['nom']} : piège non confirmé, {g:.0f} %")
    return r


def celebre(p):
    """La position finale doit confirmer le résultat annoncé."""
    b = chess.Board()
    for u in p["coups"]:
        m = chess.Move.from_uci(u)
        if m not in b.legal_moves: return [f"partie {p['id']} : coup illégal {u}"]
        b.push(m)
    g = (0.0 if b.turn else 100.0) if b.is_checkmate() else gain(analyser(b, prof=18)[0]["score"].white())
    return [] if (g >= 80 if p["resultat"] == "1-0" else g <= 20) else [f"partie {p['id']} : {p['resultat']} mais {g:.0f} % pour les Blancs"]


def main():
    p = argparse.ArgumentParser(); p.add_argument("moteur"); p.add_argument("--profondeur", type=int, default=16); p.add_argument("--seulement", default="")
    global A; A = p.parse_args()
    seul = set(filter(None, A.seulement.split(",")))
    lire = lambda n: json.loads((DOSSIER / n).read_text()) if (DOSSIER / n).exists() else []
    t = []
    for l in lire("lecons.json"):
        if seul and l["id"] not in seul: continue
        t.append((demonstration, l["id"], l["demonstration"]))
        t += [(exercice, f"{l['id']}#{i+1}", e) for i, e in enumerate(l["exercices"])]
        t += [(exercice, f"{l['id']}#test{i+1}", e) for i, e in enumerate(l.get("test", []))]
    if not seul or "finales" in seul: t += [(finale, f) for f in lire("finales.json")]
    if not seul or "ouvertures" in seul: t += [(ouverture, o) for o in lire("ouvertures.json")]
    if not seul or "celebres" in seul: t += [(celebre, p) for p in lire("celebres.json")]
    err = []
    with cf.ThreadPoolExecutor(os.cpu_count()) as ex:
        for f in cf.as_completed([ex.submit(a[0], *a[1:]) for a in t]): err += f.result()
    for m in moteurs: m.quit()
    for e in sorted(err): print("✗", e)
    print(f"{len(t)} éléments contrôlés, {len(err)} erreur(s)")
    sys.exit(bool(err))


if __name__ == "__main__": main()
