"""Monta a pasta assets/ inteira a partir dos arquivos do jogo (atv4-dados).

    python tools/montar_assets.py                       -> dados em ../atv4-dados
    python tools/montar_assets.py C:\\caminho\\atv4-dados
    python tools/montar_assets.py --so carros pista     -> só essas etapas
    python tools/montar_assets.py --so loops            -> só os motores (o clone
        pode ter só a pasta loops: git clone --filter=blob:none --sparse ... e
        git sparse-checkout set loops, ~170 MB em vez de ~3 GB)

Roda os tools na ordem certa: texturas (se a pasta <dados>/texturas não
existir, ~4 min), carros (buggy, truck, ATV), sons, efeitos, piloto, HUD,
menus, objetos das pistas, o terreno da CL01 e os loops dos motores
(<dados>/loops/*.wav -> som/loops; o info.csv de cada motor fica no git). No fim o Godot importa tudo
(precisa do GODOT, pula sem ele). Nenhum arquivo do git muda (os data/*.json
que os tools também gravam saem iguais); se mudar, o git status mostra.
Na nuvem: ~5 min com as texturas prontas. Os logs ficam em tests/.saida/assets_*.log.
"""
import argparse
import glob
import os
import shutil
import subprocess
import sys
import time

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SAIDA = os.path.join(RAIZ, "tests", ".saida")


def etapas(dados: str) -> list:
    u = os.path.join(dados, "unpacked")
    t = os.path.join(dados, "texturas")
    st = os.path.join(dados, "stream")
    # CL01: o .001 é o do Env Supercross (o dos saves); o .000 tem o mesmo
    # relevo e material, só a luz assada na textura muda
    cl01 = os.path.join(st, "CL01.001")
    if not os.path.exists(cl01):
        cl01 = os.path.join(st, "CL01.000")
    return [
        ("texturas", ["tools/gob_tex2png.py", os.path.join(u, "gob"), "--out", t], lambda: not os.path.isdir(t)),
        ("carros", ["tools/gerar_buggies.py", u, t, "--classe", "buggy"], None),
        ("carros", ["tools/gerar_buggies.py", u, t, "--classe", "truck"], None),
        ("carros", ["tools/gerar_buggies.py", u, t, "--classe", "atv"], None),
        ("carros", ["tools/pinturas_resgatadas.py", t], None),
        ("sons", ["tools/sfx_jogo.py", u], None),
        ("efeitos", ["tools/fx_jogo.py", u], None),
        ("piloto", ["tools/piloto.py", u], None),
        ("hud", ["tools/hud_jogo.py", u], None),
        ("hud", ["tools/fex_jogo.py", u], None),
        ("pista", ["tools/rx01_objetos.py", u], None),
        ("pista", ["tools/rx01_objetos.py", u, "--pista", "cl01"], None),
        ("pista", ["tools/extrair_material.py", cl01, "assets/pista/terreno", "--textura",
                   "--materiais", "data/materials_cl01.xml"], None),
    ]


def copiar_loops(dados: str) -> int:
    """<dados>/loops/<motor>/*.wav -> som/loops/<motor>/ (só os que mudaram).
    Pasta sem info.csv no som/loops = motor que trocou de nome (o git tirou o
    info.csv e deixou os .wav): apaga."""
    n = 0
    for d in sorted(glob.glob(os.path.join(RAIZ, "som", "loops", "*", ""))):
        if not os.path.exists(os.path.join(d, "info.csv")):
            print("  apagado loops     %s (motor que trocou de nome)" % os.path.basename(os.path.dirname(d)), flush=True)
            shutil.rmtree(d)
    for w in sorted(glob.glob(os.path.join(dados, "loops", "*", "*.wav"))):
        dst = os.path.join(RAIZ, "som", "loops", os.path.basename(os.path.dirname(w)), os.path.basename(w))
        if os.path.exists(dst) and os.path.getsize(dst) == os.path.getsize(w):
            continue
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copyfile(w, dst)
        n += 1
    return n


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dados", nargs="?", default=os.path.join(os.path.dirname(RAIZ), "atv4-dados"))
    ap.add_argument("--so", nargs="*", help="só estas etapas: texturas carros sons efeitos piloto hud pista loops")
    a = ap.parse_args()
    # só os loops: basta a pasta loops (clone parcial: git sparse-checkout set loops)
    so_loops = a.so == ["loops"]
    if not so_loops and not os.path.isdir(os.path.join(a.dados, "unpacked")):
        sys.exit("[!] não achei %s/unpacked (clone o atv4-dados ou passe o caminho)" % a.dados)
    if so_loops and not os.path.isdir(os.path.join(a.dados, "loops")):
        sys.exit("[!] não achei %s/loops (clone o atv4-dados ou passe o caminho)" % a.dados)
    os.makedirs(SAIDA, exist_ok=True)
    ruins = []
    for nome, cmd, so_se in etapas(a.dados):
        if a.so and nome not in a.so:
            continue
        if so_se is not None and not so_se():
            print("  pulado  %-9s (já existe)" % nome)
            continue
        t0 = time.time()
        log = os.path.join(SAIDA, "assets_%s.log" % os.path.splitext(os.path.basename(cmd[0]))[0])
        with open(log, "a", encoding="utf-8") as f:
            p = subprocess.run([sys.executable] + cmd, cwd=RAIZ, stdout=f, stderr=subprocess.STDOUT)
        estado = "ok" if p.returncode == 0 else "ERRO"
        print("  %-6s  %-9s %5.0f s  %s" % (estado, nome, time.time() - t0, " ".join([os.path.basename(cmd[0])] + [c for c in cmd[1:] if c.startswith("--")])), flush=True)
        if p.returncode != 0:
            ruins.append(log)
    if not a.so or "loops" in a.so:
        if glob.glob(os.path.join(a.dados, "loops", "*", "*.wav")):
            print("  ok      loops     %5d copiados (som/loops)" % copiar_loops(a.dados), flush=True)
        else:
            print("  ERRO    loops     sem %s/loops (os .wav dos motores)" % a.dados)
            ruins.append("loops")
    g = os.environ.get("GODOT", "godot")
    if shutil.which(g) or os.path.isfile(g):
        # se cair, mais uma vez (até dez/2026 caía importando os info.csv como
        # tradução; agora eles têm o info.csv.import "keep" no git)
        for _ in range(2):
            p = subprocess.run([g, "--headless", "--path", RAIZ, "--import"], cwd=RAIZ,
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            if p.returncode == 0:
                break
        print("  %-6s  import    (Godot)" % ("ok" if p.returncode == 0 else "ERRO"))
    else:
        print("  pulado  import    (sem GODOT: abra o editor ou rode --headless --import)")
    if ruins:
        sys.exit("[!] etapas com erro, veja: " + " ".join(ruins))


if __name__ == "__main__":
    main()
