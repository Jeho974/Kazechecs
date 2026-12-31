#!/usr/bin/env python3
"""Écrit les positions de référence des tests de règles, calculées par python-chess (implémentation indépendante).

Usage : reference-regles.py <sortie.json>   (pip install chess==1.11.2)
"""
import json, random, sys
import chess

random.seed(974)
DEPARTS = [chess.STARTING_FEN, "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
           "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", "n1n5/PPPk4/8/8/8/8/4Kppp/5N1N b - - 0 1", "8/k1P5/8/1pP5/8/8/6K1/8 w - b6 0 1",
           "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", "8/8/4k3/8/2b5/3KN3/8/8 w - - 90 120"]
DEPARTS += ["7k/8/8/8/8/8/5q2/7K b - - 0 1", "8/8/8/8/8/1k6/2q5/K7 w - - 0 1", "k7/8/8/8/8/8/1Q6/K7 w - - 0 1", "4k3/pppppppp/8/8/8/8/PPPPPPPP/4K3 w - - 0 1", "6k1/5ppp/8/8/8/8/5PPP/R2R2K1 w - - 0 1"]
QUOTAS = {"mat": 80, "pat": 40, "ep": 120, "roque": 120, "promotion": 120, "materiel": 40, "echec": 120, "autre": 260}

def genre(b, l):
    if not l: return "mat" if b.is_check() else "pat"
    if any(b.is_en_passant(m) for m in l): return "ep"
    if any(b.is_castling(m) for m in l): return "roque"
    if any(m.promotion for m in l): return "promotion"
    if b.is_insufficient_material(): return "materiel"
    return "echec" if b.is_check() else "autre"

def perft(b, d):
    if d == 1: return b.legal_moves.count()
    n = 0
    for m in b.legal_moves:
        b.push(m); n += perft(b, d - 1); b.pop()
    return n

positions, vues, reste = [], set(), dict(QUOTAS)
while any(reste.values()):
    b = chess.Board(random.choice(DEPARTS))
    for _ in range(random.randint(1, 160)):
        l = sorted(b.legal_moves, key=lambda m: m.uci())
        g, f = genre(b, l), b.fen(en_passant="legal")
        if reste[g] and f not in vues and (g in ("mat", "pat", "ep") or random.random() < .15):
            vues.add(f); reste[g] -= 1
            positions.append({"fen": f, "coups": " ".join(m.uci() for m in l), "san": " ".join(b.san(m) for m in l), "echec": b.is_check(), "mat": b.is_checkmate(),
                              "pat": b.is_stalemate(), "materiel": b.is_insufficient_material(), "perft": perft(b, 3 if len(l) < 20 else 2)})
        if not l: break
        # Les coups rares sont favorisés : prises, roques, promotions, prises en passant.
        rares = [m for m in l if m.promotion or b.is_castling(m) or b.is_en_passant(m) or b.is_capture(m)]
        b.push(random.choice(rares if rares and random.random() < .35 else l))
# Parties entières : résultat et réclamations.
parties = []
for _ in range(60):
    b = chess.Board()
    while len(b.move_stack) < 400 and not b.is_game_over(claim_draw=False):
        b.push(random.choice(list(b.legal_moves)))
    parties.append({"coups": " ".join(m.uci() for m in b.move_stack), "fen": b.fen(en_passant="legal"), "resultat": b.result(claim_draw=False), "cinquante": b.halfmove_clock >= 100, "triple": b.is_repetition(3)})
json.dump({"source": f"python-chess {chess.__version__}", "positions": positions, "parties": parties}, open(sys.argv[1], "w"), ensure_ascii=False, separators=(",", ":"))
n = lambda k: sum(p[k] for p in positions)
print(len(positions), "positions,", sum(len(p["coups"].split()) for p in positions), "coups ;", {k: n(k) for k in ["echec", "mat", "pat", "materiel"]},
      "; e.p.", sum(p["fen"].split()[3] != "-" for p in positions), "; promotions", sum("=" in p["san"] for p in positions), "; roques", sum("O-O" in p["san"] for p in positions))
