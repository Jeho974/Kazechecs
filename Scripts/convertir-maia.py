#!/usr/bin/env python3
"""Convertit un point de contrôle officiel de Maia-3 en modèle Core ML.

Usage : convertir-maia.py <maia3-5m.pt> <sortie.mlpackage> [references.json]

Le réseau est réécrit ici sous une forme directement convertible, d'après CSSLab/maia3 (AGPL-3.0),
révision 1e13597c42d4858b7cfd7cfdae01e297263364b2. Avec un troisième argument, les probabilités PyTorch de
quelques positions sont écrites en JSON : les tests Swift y comparent le modèle Core ML.

Entrées : plateau (1, 64, 96) ; elo (1,) du joueur au trait ; eloAdverse (1,).
Sorties : coups (1, 4352) logits ; issue (1, 3) logits [perte, nulle, gain] pour le joueur au trait.
"""
import json
import math
import sys

import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F

CONFIGS = {  # dimension du modèle -> têtes, blocs, projection par case du biais géométrique
    256: dict(tetes=8, blocs=8, par_case=0),
    512: dict(tetes=16, blocs=8, par_case=32),
}


class RMS(nn.Module):
    def __init__(self, d):
        super().__init__()
        self.weight = nn.Parameter(torch.ones(d))

    def forward(self, x):
        return x * torch.rsqrt(x.pow(2).mean(-1, keepdim=True) + 1.1920929e-07) * self.weight


class Bloc(nn.Module):
    def __init__(self, d, tetes, gen, inter, par_case):
        super().__init__()
        self.d, self.h, self.gen = d, tetes, gen
        self.qkv = nn.Linear(d, 3 * d, bias=False)
        self.sortie = nn.Linear(d, d, bias=False)
        self.sm1 = nn.Linear(d, par_case) if par_case else None
        self.sm2 = nn.Linear(64 * par_case if par_case else d, inter)
        self.ln1 = nn.LayerNorm(inter)
        self.sm3 = nn.Linear(inter, tetes * gen)
        self.ln2 = nn.LayerNorm(tetes * gen)
        self.linear1, self.linear2 = nn.Linear(d, 2 * d), nn.Linear(2 * d, d)
        self.norm1, self.norm2 = RMS(d), RMS(d)

    def forward(self, x, poids):
        y = self.sm1(x).reshape(1, -1) if self.sm1 is not None else x.mean(1)
        y = self.ln1(F.gelu(self.sm2(y)))
        y = self.ln2(F.gelu(self.sm3(y))).reshape(self.h, self.gen)
        biais = torch.matmul(y, poids).reshape(1, self.h, 64, 64)
        q, k, v = self.qkv(x).reshape(1, 64, 3, self.h, self.d // self.h).permute(2, 0, 3, 1, 4).unbind(0)
        a = torch.matmul(q, k.transpose(-1, -2)) * (1 / math.sqrt(self.d // self.h)) + biais
        s = torch.matmul(torch.softmax(a, -1), v).permute(0, 2, 1, 3).reshape(1, 64, self.d)
        x = self.norm1(x + self.sortie(s))
        return self.norm2(x + self.linear2(F.gelu(self.linear1(x))))


class Maia(nn.Module):
    def __init__(self, etat):
        super().__init__()
        e = {k.replace("smolgen", "gab"): v for k, v in etat.items()}
        d = e["token_projection.weight"].shape[0]
        c = CONFIGS[d]
        gen = e["gab_shared_weight"].shape[1]
        inter = e["transformer.layers.0.self_attn.ln1.weight"].shape[0]
        self.d = d
        self.register_buffer("poids", e["gab_shared_weight"].T.clone())
        self.register_buffer("bas", e["elo_embedding_low.weight"].clone())
        self.register_buffer("haut", e["elo_embedding_high.weight"].clone())
        self.projection = nn.Linear(96 + 256, d)
        self.blocs = nn.ModuleList(Bloc(d, c["tetes"], gen, inter, c["par_case"]) for _ in range(c["blocs"]))
        self.norme, self.derniere = nn.LayerNorm(d), nn.LayerNorm(d)
        self.issue1, self.issue2 = nn.Linear(d, d), nn.Linear(d, 3)
        self.depart, self.arrivee = nn.Linear(d, d, bias=False), nn.Linear(d, d, bias=False)
        self.promotion = nn.Linear(d, 4, bias=False)
        s = {"projection.weight": "token_projection.weight", "projection.bias": "token_projection.bias",
             "norme.weight": "transformer.norm.weight", "norme.bias": "transformer.norm.bias",
             "derniere.weight": "last_ln.weight", "derniere.bias": "last_ln.bias",
             "issue1.weight": "fc_value_hid.weight", "issue1.bias": "fc_value_hid.bias",
             "issue2.weight": "fc_value.weight", "issue2.bias": "fc_value.bias",
             "depart.weight": "proj_sq_from.weight", "arrivee.weight": "proj_sq_to.weight",
             "promotion.weight": "promo_bias_proj.weight"}
        for i in range(c["blocs"]):
            t = f"transformer.layers.{i}."
            s[f"blocs.{i}.qkv.weight"] = t + "self_attn.mha.in_proj_weight"
            s[f"blocs.{i}.sortie.weight"] = t + "self_attn.mha.out_proj.weight"
            for n in (["sm1"] if c["par_case"] else []) + ["sm2", "ln1", "sm3", "ln2"]:
                for p in ("weight", "bias"):
                    s[f"blocs.{i}.{n}.{p}"] = f"{t}self_attn.{n}.{p}"
            for n in ("linear1", "linear2"):
                for p in ("weight", "bias"):
                    s[f"blocs.{i}.{n}.{p}"] = f"{t}{n}.{p}"
            for n in ("norm1", "norm2"):
                s[f"blocs.{i}.{n}.weight"] = f"{t}{n}.weight"
        mien = self.state_dict()
        for k, v in s.items():
            assert mien[k].shape == e[v].shape, (k, mien[k].shape, e[v].shape)
            mien[k] = e[v].float()
        self.load_state_dict(mien)
        inutiles = {k for k in e if k not in s.values() and "gab_weight" not in k and not k.startswith(("elo_", "fc_ponder", "gab_shared"))}
        assert not inutiles, inutiles

    def elo(self, e):
        p = (torch.clamp(e, 0, 5000) / 5000).reshape(1, 1)
        return (p * self.bas + (1 - p) * self.haut).reshape(1, 1, 128).expand(1, 64, 128)

    def forward(self, plateau, elo, eloAdverse):
        x = self.projection(torch.cat([plateau, self.elo(elo), self.elo(eloAdverse)], -1))
        for b in self.blocs:
            x = b(x, self.poids)
        x = self.norme(x)
        a = self.arrivee(x)
        base = torch.matmul(self.depart(x), a.transpose(1, 2)) * (1 / math.sqrt(self.d))
        promo = self.promotion(a[:, 56:64]) * math.sqrt(self.d)                      # (1, 8 arrivées, 4)
        promo = base[:, 48:56, 56:64].unsqueeze(-1) + promo.unsqueeze(1)             # (1, 8, 8, 4)
        coups = torch.cat([base.reshape(1, 4096), promo.reshape(1, 256)], 1)
        y = self.derniere(x.mean(1))
        return coups, self.issue2(F.relu(self.issue1(y)))


# Positions de référence : suite de coups depuis une FEN, avec les deux niveaux.
CAS = [
    (None, "", 1500, 1500), (None, "e2e4 e7e5 g1f3", 1100, 1100), (None, "e2e4 e7e5 g1f3", 1900, 1900),
    (None, "d2d4 g8f6 c2c4 e7e6 b1c3 f8b4 e2e3 e8g8 f1d3 d7d5", 1700, 1300),
    ("r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4", "", 700, 700),
    ("8/P6k/8/8/8/8/p6K/8 b - - 0 1", "", 1500, 1500), ("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", "e1d2 e8e7", 2300, 2300),
    ("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R b KQkq - 0 1", "", 2000, 1200),
]


def encoder(fen, coups):
    import chess
    b = chess.Board(fen) if fen else chess.Board()

    def plan(b):
        t = np.zeros((64, 12), np.float32)
        m = b.mirror() if b.turn == chess.BLACK else b
        for c, p in m.piece_map().items():
            t[c, p.piece_type - 1 + (0 if p.color else 6)] = 1
        return t

    h = [plan(b)]
    for c in coups.split():
        b.push_uci(c)
        h.append(plan(b))
    h = h[-8:]
    return b, np.concatenate([h[0]] * (8 - len(h)) + h, 1)[None]


def indice(b, m):
    import chess
    f = (lambda c: c ^ 56) if b.turn == chess.BLACK else (lambda c: c)
    d, a = f(m.from_square), f(m.to_square)
    if m.promotion:
        return 4096 + (d % 8) * 32 + (a % 8) * 4 + {5: 0, 4: 1, 3: 2, 2: 3}[m.promotion]
    return d * 64 + a


def references(modele):
    r = []
    for fen, coups, e1, e2 in CAS:
        b, x = encoder(fen, coups)
        with torch.no_grad():
            l, v = modele(torch.from_numpy(x), torch.tensor([float(e1)]), torch.tensor([float(e2)]))
        legaux = list(b.legal_moves)
        p = torch.softmax(torch.stack([l[0, indice(b, m)] for m in legaux]), 0)
        r.append(dict(fen=fen, coups=coups, elo=e1, eloAdverse=e2, plateau=np.flatnonzero(x).tolist(),
                      probabilites={m.uci(): round(float(q), 5) for m, q in zip(legaux, p)},
                      issue=[round(float(q), 5) for q in torch.softmax(v[0], 0)]))
    return r


def main():
    etat = torch.load(sys.argv[1], map_location="cpu", weights_only=True)
    modele = Maia(etat.get("model_state_dict", etat)).eval()
    if len(sys.argv) > 3:
        with open(sys.argv[3], "w") as f:
            json.dump(references(modele), f)
            f.write("\n")
    import coremltools as ct
    ex = (torch.zeros(1, 64, 96), torch.tensor([1500.0]), torch.tensor([1500.0]))
    with torch.no_grad():
        trace = torch.jit.trace(modele, ex)
    m = ct.convert(trace, convert_to="mlprogram", minimum_deployment_target=ct.target.iOS18,
                   compute_precision=ct.precision.FLOAT16,
                   inputs=[ct.TensorType(name="plateau", shape=(1, 64, 96), dtype=np.float32), ct.TensorType(name="elo", shape=(1,), dtype=np.float32),
                           ct.TensorType(name="eloAdverse", shape=(1,), dtype=np.float32)],
                   outputs=[ct.TensorType(name="coups", dtype=np.float32), ct.TensorType(name="issue", dtype=np.float32)])
    m.author = "CSSLab, Université de Toronto (Maia-3) ; conversion KazÉchecs"
    m.license = "AGPL-3.0"
    m.short_description = "Prédit le coup d'un joueur humain selon son niveau Elo."
    m.save(sys.argv[2])


if __name__ == "__main__":
    main()
