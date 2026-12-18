#!/usr/bin/env python3
"""
gerar_lod.py
============
Modelos de LOD dos veículos (dez/2026; docs/engenharia_reversa.md, "LOD dos
veículos"). O jogo tem 4 por peça: Models_4K (o que o gerar_buggies gera),
Models_2K, Models_1K e Models_500, no mesmo caminho
(/Vehicles/<classe>/Models_<lod>/<sub>/<modelo>/<peça>.pingu, 0x1f6ea0). Peça
que não existe no LOD (ou é o .pingu vazio de 208 bytes) não é desenhada
nele: aqui NÃO cai no Models_5K como o 4K.

Sai em assets/carros/<carro>/lod_<lod>/ (o .obj com as texturas) e no
pecas.json do carro, chave "lods": {"2K": {"pecas": {pos: obj}, "rodas":
{FrontWheel: obj}}, ...}. O Godot (carro/visual/lod.gd) troca a malha das
peças do rival pela regra do VehicleLOD.xml.

Uso:
    python tools/gerar_lod.py <unpacked> [<texturas>] [--classe buggy] [--so 10]
"""
import argparse
import json
import os
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
import gerar_buggies as g  # noqa: E402

LODS = ("Models_2K", "Models_1K", "Models_500")


def mapear_lod(unpacked, classe, lod):
    """o mapear do gerar_buggies no LOD pedido, sem cair no Models_5K"""
    bloco0 = g.bloco

    def bloco_sem_5k(arqs, caminho):
        return None if "/Models_5K/" in caminho else bloco0(arqs, caminho)
    g.LOD, g.bloco = lod, bloco_sem_5k
    try:
        return g.mapear(unpacked, classe)
    finally:
        g.LOD, g.bloco = "Models_4K", bloco0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("unpacked")
    ap.add_argument("texturas", nargs="?")
    ap.add_argument("--assets", default=os.path.join(g.PROJ, "assets", "carros"))
    ap.add_argument("--classe", default="buggy", choices=sorted(g.CLASSES))
    ap.add_argument("--so", help="só esses carros (ex: 2,3)")
    a = ap.parse_args()
    if not a.texturas:
        a.texturas = os.path.join(os.path.dirname(os.path.abspath(a.unpacked)), "texturas")
    so = {int(x) for x in a.so.split(",")} if a.so else None
    por_lod = {lod: {c["id"] + str(c["n"]): c for c in mapear_lod(a.unpacked, a.classe, lod)} for lod in LODS}
    rodas_dir = os.path.join(a.assets, "rodas")
    feitas = set()
    for c in g.mapear(a.unpacked, a.classe):
        if so and c["n"] not in so:
            continue
        out = os.path.join(a.assets, c["assets"])
        arq = os.path.join(out, "pecas.json")
        if not os.path.isfile(arq):
            print("[!] %s sem pecas.json (rode o gerar_buggies antes)" % c["nome"])
            continue
        info = json.load(open(arq))
        lods = {}
        for lod in LODS:
            cl = por_lod[lod].get(c["id"] + str(c["n"]))
            if not cl or "Body" not in cl["pecas"]:
                continue
            nome = lod.replace("Models_", "")
            d = os.path.join(out, "lod_" + nome)
            os.makedirs(d, exist_ok=True)
            for b in cl["pecas"].values():
                g.pingu(a.unpacked, a.texturas, b, d)
            for b in cl["rodas"].values():
                if b not in feitas:
                    g.pingu(a.unpacked, a.texturas, b, rodas_dir)
                    feitas.add(b)
            lods[nome] = {"pecas": {pos: "lod_%s/%d_bloco.obj" % (nome, b) for pos, b in cl["pecas"].items()},
                          "rodas": {k: "../rodas/%d_bloco.obj" % b for k, b in cl["rodas"].items()}}
        info["lods"] = lods
        json.dump(info, open(arq, "w"), indent=1)
        print("[+] %s: %s" % (c["nome"], ", ".join("%s %d peças" % (k, len(v["pecas"])) for k, v in lods.items())))


if __name__ == "__main__":
    main()
