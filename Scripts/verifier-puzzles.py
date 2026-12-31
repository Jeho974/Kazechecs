#!/usr/bin/env python3
"""Rejoue un échantillon stable de puzzles et contrôle chaque coup de la solution avec Stockfish.

Usage : verifier-puzzles.py <binaire stockfish> [nombre=1200]
"""
import concurrent.futures as cf, hashlib, math, os, pathlib, sqlite3, sys, threading
import chess, chess.engine

BASE = pathlib.Path(__file__).resolve().parents[1] / "App/Ressources/Donnees/Puzzles.sqlite"
local, moteurs = threading.local(), []


def gain(s):
    if s.is_mate(): return 100.0 if s.mate() > 0 else 0.0
    return 100 / (1 + math.exp(-0.00368208 * max(-1500, min(1500, s.score()))))


def analyser(b, noeuds, coups=None):
    if not hasattr(local, "m"):
        local.m = chess.engine.SimpleEngine.popen_uci(sys.argv[1]); local.m.configure({"Threads": 1, "Hash": 32}); moteurs.append(local.m)
    return local.m.analyse(b, chess.engine.Limit(nodes=noeuds), root_moves=coups, game=object())


def controler(l):
    id_, fen, coups = l
    b = chess.Board(fen)
    for i, u in enumerate(coups.split()):
        m = chess.Move.from_uci(u)
        if m not in b.legal_moves: return f"{id_} : coup illégal {u}"
        if i % 2 == 1:
            c = b.copy(); c.push(m)
            if not c.is_checkmate():
                # Un désaccord à faible effort est revu avec dix fois plus de nœuds avant d'être retenu.
                for n in (60_000, 1_500_000):
                    a = analyser(b, n)
                    perte = 0 if a["pv"][0] == m else gain(a["score"].relative) - gain(analyser(b, n, [m])["score"].relative)
                    if perte <= 10: break
                else: return f"{id_} : {b.san(m)} perd {perte:.0f} % ({b.fen()})"
        b.push(m)


def main():
    n = int(sys.argv[2]) if len(sys.argv) > 2 else 1200
    l = sqlite3.connect(BASE).execute("SELECT id, fen, coups FROM puzzles").fetchall()
    l.sort(key=lambda r: hashlib.sha256(r[0].encode()).digest())
    with cf.ThreadPoolExecutor(os.cpu_count()) as ex: err = [e for e in ex.map(controler, l[:n]) if e]
    for m in moteurs: m.quit()
    for e in err: print("✗", e)
    print(f"{n} puzzles contrôlés, {len(err)} désaccord(s)")
    sys.exit(bool(err))


main()
