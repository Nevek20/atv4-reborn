"""
montar_pista.py
===============
Monta uma pista inteira (ou várias) num comando só, pelo catálogo
(data/pistas/catalogo.json, tools/pistas_jogo.py):

  1. corrida (tools/rx01_corrida.py): rota da IA, checkpoints, grid, voltas
     -> data/pistas/<pista>/corrida.json. Só nas de corrida (tipo com AIT e
     circuito; freestyle, minigames... ficam pra fase dos modos);
  2. objetos (tools/rx01_objetos.py): instâncias, colisão, multidão, céu,
     Environment / Materials / Dust -> data/pistas/<pista>/ e os modelos em
     assets/pista/<pista>/ (--so-json: só os dados, sem modelos);
  3. terreno (tools/extrair_material.py): relevo, material e textura do chão
     do stream (STREAMT da ISO em <dados>/stream, solto ou em subpastas) ->
     assets/pista/terreno/<pista>_*. Sem o arquivo: pula (avisa).

Uso:
    python tools/montar_pista.py cl02 [<dados>]          (padrão ../atv4-dados)
    python tools/montar_pista.py --grupo rx [<dados>]    todas as rx (rx02..rx09 e a rx01)
    python tools/montar_pista.py --todas [<dados>]       o catálogo inteiro
    --so corrida objetos terreno    só essas etapas
    --so-json                       objetos sem modelos (rápido, sem assets)
    --lista                         só lista o catálogo e o que cada uma tem
Logs em tests/.saida/pista_<pista>_<etapa>.log; no fim, a tabela de ok/ERRO.
"""
import argparse
import json
import os
import subprocess
import sys
import time

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SAIDA = os.path.join(RAIZ, "tests", ".saida")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pistas_jogo  # noqa: E402
from montar_assets import achar_stream  # noqa: E402


# o terreno do RX01 está no git (gerado antes, com outra compressão do .jpg):
# não regravar
NO_GIT = {"rx01"}


def rodar(rotulo, cmd):
    os.makedirs(SAIDA, exist_ok=True)
    log = os.path.join(SAIDA, rotulo + ".log")
    t0 = time.time()
    with open(log, "w", encoding="utf-8") as f:
        p = subprocess.run([sys.executable] + cmd, cwd=RAIZ, stdout=f, stderr=subprocess.STDOUT)
    linhas = [ln.strip() for ln in open(log, encoding="utf-8", errors="replace") if ln.strip()]
    return p.returncode == 0, time.time() - t0, (linhas[-1] if linhas else "")[:110]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("pistas", nargs="*", help="chaves do catálogo (cl02, nat01_heavy...)")
    ap.add_argument("--dados", default=os.path.join(os.path.dirname(RAIZ), "atv4-dados"))
    ap.add_argument("--grupo", help="prefixo da chave: rx, cir, cl, sx, nat, p2p...")
    ap.add_argument("--todas", action="store_true")
    ap.add_argument("--so", nargs="*", default=["corrida", "objetos", "terreno"])
    ap.add_argument("--so-json", action="store_true")
    ap.add_argument("--lista", action="store_true")
    a = ap.parse_args()
    # o 1º argumento solto que for uma pasta é o <dados>
    if a.pistas and os.path.isdir(a.pistas[-1]):
        a.dados = a.pistas.pop()
    u = os.path.join(a.dados, "unpacked")
    st = os.path.join(a.dados, "stream")
    cat = pistas_jogo.catalogo(u)
    sel = list(a.pistas)
    if a.grupo:
        sel += [k for k in sorted(cat) if k.startswith(a.grupo.lower())]
    if a.todas:
        sel = sorted(cat)
    if a.lista or not sel:
        for k, c in sorted(cat.items()):
            stream = achar_stream(st, os.path.basename(c["stream"])) if c["stream"] else ""
            print("%-22s %-24s %-20s %-8s stream %-14s %s" % (
                k, c["nome"], c["tipo"], "corrida" if c["corrida"] else "modo",
                os.path.basename(c["stream"] or "-"), "tem" if stream else "FALTA"))
        if not sel:
            print("\nuso: python tools/montar_pista.py <pista> [<dados>] (ou --grupo / --todas)")
        return
    ruins = [k for k in sel if k not in cat]
    if ruins:
        sys.exit("fora do catálogo: %s" % ", ".join(ruins))
    res = []
    for k in sel:
        c = cat[k]
        if "corrida" in a.so:
            if c["corrida"]:
                res.append((k, "corrida") + rodar("pista_%s_corrida" % k, ["tools/rx01_corrida.py", u, "--pista", k]))
            else:
                res.append((k, "corrida", None, 0.0, "não é corrida (%s): fase dos modos" % c["tipo"]))
        if "objetos" in a.so:
            cmd = ["tools/rx01_objetos.py", u, "--pista", k] + (["--so-json"] if a.so_json else [])
            res.append((k, "objetos") + rodar("pista_%s_objetos" % k, cmd))
        if "terreno" in a.so:
            arq = achar_stream(st, os.path.basename(c["stream"])) if c["stream"] else ""
            if k in NO_GIT:
                res.append((k, "terreno", None, 0.0, "o terreno dela mora no git (assets/pista/terreno/%s_*)" % k))
            elif not arq:
                res.append((k, "terreno", None, 0.0, "sem %s em %s (STREAMT da ISO)" % (
                    os.path.basename(c["stream"] or "?"), st)))
            else:
                mats = os.path.join("data", "pistas", k, "materials.xml")
                cmd = ["tools/extrair_material.py", arq, "assets/pista/terreno", "--textura", "--nome", k]
                if os.path.exists(os.path.join(RAIZ, mats)):
                    cmd += ["--materiais", mats]
                res.append((k, "terreno") + rodar("pista_%s_terreno" % k, cmd))
    print()
    # pista sem rota da IA no jogo (NAT_TRAINING: AIT vazio): não é erro
    res = [(k, e, None if (ok is False and "AIT sem links" in ult) else ok, dt, ult) for k, e, ok, dt, ult in res]
    for k, etapa, ok, dt, ult in res:
        estado = "pulou" if ok is None else ("ok" if ok else "ERRO")
        print("  %-6s %-22s %-8s %5.0f s  %s" % (estado, k, etapa, dt, ult))
    erros = sum(1 for r in res if r[2] is False)
    print("\n%d etapas, %d com ERRO (logs em tests/.saida/pista_*.log)" % (len(res), erros))
    json.dump([list(r) for r in res], open(os.path.join(SAIDA, "pistas_resumo.json"), "w"), indent=1)
    sys.exit(1 if erros else 0)


if __name__ == "__main__":
    main()
