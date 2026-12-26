"""Monta a pasta assets/ inteira a partir dos arquivos do jogo (atv4-dados).

    python tools/montar_assets.py                       -> dados em ../atv4-dados
    python tools/montar_assets.py C:\\caminho\\atv4-dados
    python tools/montar_assets.py --so carros pista     -> só essas etapas (carros
        gera antes as texturas se a pasta <dados>/texturas não existir)
    python tools/montar_assets.py --so loops            -> só os motores (o clone
        pode ter só a pasta loops: git clone --filter=blob:none --sparse ... e
        git sparse-checkout set loops, ~170 MB em vez de ~3 GB)
    python tools/montar_assets.py --so editados         -> só as carrocerias editadas
    python tools/montar_assets.py --guardar-editados    -> o contrário: as editadas
        daqui (assets/carros/*/*_editado.*, kit_blender/*.blend) pro atv4-dados

Roda os tools na ordem certa: texturas (se a pasta <dados>/texturas não
existir, ~4 min), carros (buggy, truck, ATV), sons, efeitos, piloto, HUD,
menus, objetos das pistas, o terreno da CL01, os loops dos motores
(<dados>/loops/*.wav -> som/loops; o info.csv de cada motor fica no git) e as
carrocerias editadas no Blender (NOSSO, modelo_editado: <dados>/modelos_editados/
<pasta>/*_editado.obj e .mtl -> assets/carros/<pasta>, o .blend -> kit_blender;
a editada aqui que ainda não foi guardada no atv4-dados não é sobrescrita). No fim o Godot importa tudo
(precisa do GODOT, pula sem ele). Nenhum arquivo do git muda (os data/*.json
que os tools também gravam saem iguais); se mudar, o git status mostra.
Na nuvem: ~5 min com as texturas prontas. Os logs ficam em tests/.saida/assets_*.log.
"""
import argparse
import filecmp
import glob
import os
import shutil
import subprocess
import sys
import time

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SAIDA = os.path.join(RAIZ, "tests", ".saida")


def achar_stream(st: str, nome: str) -> str:
    """o arquivo de relevo da pista (RX01.000, CL01.001...) em <dados>/stream,
    solto ou em qualquer subpasta (a STREAMT da ISO copiada como está:
    stream/<tipo>/<pista>.00N), sem ligar pra maiúscula. "" = não tem"""
    alvo = nome.lower()
    for raiz, _, arqs in os.walk(st):
        for a in sorted(arqs):
            if a.lower() == alvo:
                return os.path.join(raiz, a)
    return ""


def etapas(dados: str) -> list:
    u = os.path.join(dados, "unpacked")
    t = os.path.join(dados, "texturas")
    st = os.path.join(dados, "stream")
    # CL01: o .001 é o do Env Supercross (o dos saves); o .000 tem o mesmo
    # relevo e material, só a luz assada na textura muda
    cl01 = achar_stream(st, "CL01.001") or achar_stream(st, "CL01.000")
    return [
        ("texturas", ["tools/gob_tex2png.py", os.path.join(u, "gob"), "--out", t], lambda: not os.path.isdir(t)),
        ("carros", ["tools/gerar_buggies.py", u, t, "--classe", "buggy"], None),
        ("carros", ["tools/gerar_buggies.py", u, t, "--classe", "truck"], None),
        ("carros", ["tools/gerar_buggies.py", u, t, "--classe", "atv"], None),
        ("carros", ["tools/gerar_buggies.py", u, t, "--classe", "bike"], None),
        ("carros", ["tools/gerar_lod.py", u, t, "--classe", "buggy"], None),
        ("carros", ["tools/gerar_lod.py", u, t, "--classe", "truck"], None),
        ("carros", ["tools/gerar_lod.py", u, t, "--classe", "atv"], None),
        ("carros", ["tools/gerar_lod.py", u, t, "--classe", "bike"], None),
        ("carros", ["tools/pinturas_resgatadas.py", t], None),
        ("sons", ["tools/sfx_jogo.py", u], None),
        ("efeitos", ["tools/fx_jogo.py", u], None),
        ("piloto", ["tools/piloto.py", u], None),
        ("hud", ["tools/hud_jogo.py", u], None),
        ("hud", ["tools/fex_jogo.py", u], None),
        ("pista", ["tools/rx01_objetos.py", u], None),
        ("pista", ["tools/rx01_objetos.py", u, "--pista", "cl01"], None),
        ("pista", ["tools/extrair_material.py", cl01, "assets/pista/terreno", "--textura",
                   "--materiais", "data/pistas/cl01/materials.xml"], None),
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
        # pelo conteúdo: motor regravado dá loop do mesmo tamanho (31 dos 278
        # dos ATVs) e só pelo tamanho o som velho ficava com o info.csv novo
        if os.path.exists(dst) and filecmp.cmp(w, dst, shallow=False):
            continue
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copyfile(w, dst)
        n += 1
    return n


EDITADOS_REG = os.path.join(RAIZ, "assets", "carros", ".editados.json")


def _hash(arq: str) -> str:
    import hashlib
    with open(arq, "rb") as f:
        return hashlib.sha1(f.read()).hexdigest()


def _destino_editado(arq: str) -> str:
    """<dados>/modelos_editados/<pasta>/x -> assets/carros/<pasta>/x (o .blend -> kit_blender/x)."""
    if arq.endswith(".blend"):
        return os.path.join(RAIZ, "kit_blender", os.path.basename(arq))
    return os.path.join(RAIZ, "assets", "carros", os.path.basename(os.path.dirname(arq)), os.path.basename(arq))


def copiar_editados(dados: str) -> tuple:
    """Carrocerias editadas (NOSSO): copia o que mudou no atv4-dados. O registro
    (assets/carros/.editados.json) guarda o hash do que veio de lá: se o arquivo
    daqui mudou depois disso (editado no Blender e ainda não guardado), não
    sobrescreve e avisa. Devolve (copiados, pulados)."""
    import json
    try:
        reg = json.load(open(EDITADOS_REG, encoding="utf-8"))
    except (OSError, ValueError):
        reg = {}
    n, pulados = 0, []
    for src in sorted(glob.glob(os.path.join(dados, "modelos_editados", "*", "*"))):
        if not (src.endswith("_editado.obj") or src.endswith("_editado.mtl") or src.endswith(".blend")):
            continue
        dst = _destino_editado(src)
        chave = os.path.relpath(dst, RAIZ).replace("\\", "/")
        h = _hash(src)
        if os.path.exists(dst):
            hd = _hash(dst)
            if hd == h:
                reg[chave] = h
                continue
            if reg.get(chave) != hd:
                pulados.append(chave)
                continue
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copyfile(src, dst)
        reg[chave] = h
        n += 1
    if glob.glob(os.path.join(RAIZ, "kit_blender", "*.blend")):
        # o Godot não olha o kit (o kit_blender.py também põe)
        open(os.path.join(RAIZ, "kit_blender", ".gdignore"), "a").close()
    os.makedirs(os.path.dirname(EDITADOS_REG), exist_ok=True)
    with open(EDITADOS_REG, "w", encoding="utf-8") as f:
        json.dump(reg, f, indent=1, sort_keys=True)
    return n, pulados


def guardar_editados(dados: str) -> None:
    """O contrário do copiar_editados: as carrocerias editadas daqui pro
    <dados>/modelos_editados (depois é só dar commit no atv4-dados). O .blend
    vai pra pasta do carro que já tem um .blend com o mesmo nome; o novo
    (carro que ainda não tem) vai pra pasta do único _editado.obj sem .blend."""
    import json
    try:
        reg = json.load(open(EDITADOS_REG, encoding="utf-8"))
    except (OSError, ValueError):
        reg = {}
    base = os.path.join(dados, "modelos_editados")
    feitos = []
    for obj in sorted(glob.glob(os.path.join(RAIZ, "assets", "carros", "*", "*_editado.obj"))):
        pasta = os.path.basename(os.path.dirname(obj))
        for src in (obj, obj[:-4] + ".mtl"):
            if os.path.exists(src):
                dst = os.path.join(base, pasta, os.path.basename(src))
                if not os.path.exists(dst) or _hash(dst) != _hash(src):
                    os.makedirs(os.path.dirname(dst), exist_ok=True)
                    shutil.copyfile(src, dst)
                    feitos.append(os.path.relpath(dst, dados))
                reg[os.path.relpath(src, RAIZ).replace("\\", "/")] = _hash(src)
    sem_blend = [d for d in glob.glob(os.path.join(base, "*", "")) if not glob.glob(os.path.join(d, "*.blend"))]
    for b in sorted(glob.glob(os.path.join(RAIZ, "kit_blender", "*.blend"))):
        achou = glob.glob(os.path.join(base, "*", os.path.basename(b)))
        if achou:
            dst = achou[0]
        elif len(sem_blend) == 1:
            dst = os.path.join(sem_blend[0], os.path.basename(b))
            sem_blend = []
        else:
            print("  [!] %s: não sei de qual carro é, copie à mão pra %s/<pasta>" % (os.path.basename(b), base))
            continue
        if not os.path.exists(dst) or _hash(dst) != _hash(b):
            shutil.copyfile(b, dst)
            feitos.append(os.path.relpath(dst, dados))
        reg[os.path.relpath(b, RAIZ).replace("\\", "/")] = _hash(b)
    with open(EDITADOS_REG, "w", encoding="utf-8") as f:
        json.dump(reg, f, indent=1, sort_keys=True)
    for x in feitos:
        print("  guardado  " + x)
    print("  %d arquivo(s) guardado(s) em %s%s" % (len(feitos), base, ": agora é o commit no atv4-dados" if feitos else ""))


# etapas que leem <dados>/texturas (o gob_tex2png gera)
PRECISA_TEXTURAS = {"carros"}


def _rotulo(cmd: list) -> str:
    """o tool e as opções com o valor (gerar_buggies.py --classe truck)"""
    out = [os.path.basename(cmd[0])]
    for i, c in enumerate(cmd[1:], 1):
        if c.startswith("--"):
            out.append(c)
            if i + 1 < len(cmd) and not cmd[i + 1].startswith("--") and os.sep not in cmd[i + 1] and "/" not in cmd[i + 1]:
                out.append(cmd[i + 1])
    return " ".join(out)


def _motivo(log: str, antes: int) -> str:
    """a linha que explica o erro, do pedaço do log desta rodada: a do
    [!] (sys.exit dos tools) ou a última (o fim do traceback)"""
    try:
        with open(log, encoding="utf-8", errors="replace") as f:
            f.seek(antes)
            linhas = [x.rstrip() for x in f.read().splitlines() if x.strip()]
    except OSError:
        return "(sem o log %s)" % log
    for x in linhas:
        if x.lstrip().startswith("[!]"):
            return x.strip()
    return linhas[-1].strip() if linhas else "(log vazio)"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dados", nargs="?", default=os.path.join(os.path.dirname(RAIZ), "atv4-dados"))
    ap.add_argument("--so", nargs="*", help="só estas etapas: texturas carros sons efeitos piloto hud pista loops editados")
    ap.add_argument("--guardar-editados", action="store_true",
                    help="copia as carrocerias editadas daqui pro <dados>/modelos_editados e sai")
    a = ap.parse_args()
    if a.guardar_editados:
        if not os.path.isdir(a.dados):
            sys.exit("[!] não achei %s (clone o atv4-dados ou passe o caminho)" % a.dados)
        guardar_editados(a.dados)
        return
    # só os loops / editados: basta a pasta deles (clone parcial: git sparse-checkout set loops)
    so_parcial = bool(a.so) and set(a.so) <= {"loops", "editados"}
    if not so_parcial and not os.path.isdir(os.path.join(a.dados, "unpacked")):
        sys.exit("[!] não achei %s/unpacked (clone o atv4-dados ou passe o caminho)" % a.dados)
    if so_parcial and not any(os.path.isdir(os.path.join(a.dados, d)) for d in ("loops", "modelos_editados")):
        sys.exit("[!] não achei %s/loops nem modelos_editados (clone o atv4-dados ou passe o caminho)" % a.dados)
    os.makedirs(SAIDA, exist_ok=True)
    ruins = []
    for nome, cmd, so_se in etapas(a.dados):
        # as texturas vêm junto com os carros quando faltam (com --so carros
        # o gerar_buggies saía na hora sem elas: o PC do Matheus, dez/2026)
        if a.so and nome not in a.so and not (nome == "texturas" and PRECISA_TEXTURAS & set(a.so)):
            continue
        if so_se is not None and not so_se():
            if not a.so or nome in a.so:
                print("  pulado  %-9s (já existe)" % nome)
            continue
        t0 = time.time()
        log = os.path.join(SAIDA, "assets_%s.log" % os.path.splitext(os.path.basename(cmd[0]))[0])
        antes = os.path.getsize(log) if os.path.exists(log) else 0
        with open(log, "a", encoding="utf-8") as f:
            p = subprocess.run([sys.executable] + cmd, cwd=RAIZ, stdout=f, stderr=subprocess.STDOUT)
        estado = "ok" if p.returncode == 0 else "ERRO"
        print("  %-6s  %-9s %5.0f s  %s" % (estado, nome, time.time() - t0, _rotulo(cmd)), flush=True)
        if p.returncode != 0:
            print("          " + _motivo(log, antes), flush=True)
            if log not in ruins:
                ruins.append(log)
    if not a.so or "loops" in a.so:
        if glob.glob(os.path.join(a.dados, "loops", "*", "*.wav")):
            print("  ok      loops     %5d copiados (som/loops)" % copiar_loops(a.dados), flush=True)
        else:
            print("  ERRO    loops     sem %s/loops (os .wav dos motores)" % a.dados)
            ruins.append("loops")
    if not a.so or "editados" in a.so:
        n, pulados = copiar_editados(a.dados)
        print("  ok      editados  %5d copiados (carrocerias do Blender)" % n, flush=True)
        for x in pulados:
            print("  [!] %s foi editado aqui e não está no atv4-dados: não sobrescrevi"
                  " (guarde com --guardar-editados ou apague pra pegar o de lá)" % x)
    import godot_caminho
    g = godot_caminho.achar()
    if g:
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
