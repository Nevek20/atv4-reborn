"""Acha o Godot de console pros scripts (rodar_tudo, rodar_testes,
montar_assets, kit_blender).

Ordem: a variável GODOT; se ela aponta pra um arquivo que não existe mais
(atualizou o Godot e o exe velho saiu da pasta, como no 4.7.2 -> 4.8), o
Godot de console MAIS NOVO da mesma pasta (ou de uma subpasta dela), com um
aviso de como fixar; sem GODOT, "godot" no PATH. None = não achou.
"""
import glob
import os
import re
import shutil


def _versao(caminho: str) -> tuple:
    m = re.search(r"Godot_v(\d+)\.(\d+)(?:\.(\d+))?", os.path.basename(caminho))
    return tuple(int(x or 0) for x in m.groups()) if m else (0, 0, 0)


def _candidatos(pasta: str) -> list:
    out = []
    for padrao in ("Godot_v*", os.path.join("*", "Godot_v*")):
        for c in glob.glob(os.path.join(pasta, padrao)):
            nome = os.path.basename(c).lower()
            if not os.path.isfile(c):
                continue
            if nome.endswith(".exe"):
                if "console" in nome:          # Windows: só o de console (o outro não escreve no cmd)
                    out.append(c)
            elif nome.endswith((".x86_64", ".arm64", ".universal")) or "." not in nome:
                out.append(c)                  # Linux / mac
    return out


def achar(avisar: bool = True):
    g = os.environ.get("GODOT", "")
    if g and (shutil.which(g) or os.path.isfile(g)):
        return g
    if g:
        pasta = os.path.dirname(g)
        cands = _candidatos(pasta) if pasta and os.path.isdir(pasta) else []
        if cands:
            novo = max(cands, key=_versao)
            if avisar:
                print("[i] GODOT aponta pra %s, que não existe mais; usando o mais novo da pasta:\n"
                      "    %s\n"
                      "    Pra fixar (cmd, vale nos próximos terminais): setx GODOT \"%s\"" % (g, novo, novo),
                      flush=True)
            os.environ["GODOT"] = novo          # os subprocessos (rodar_testes pelo rodar_tudo) usam o mesmo
            return novo
    if shutil.which("godot"):
        return "godot"
    return None
