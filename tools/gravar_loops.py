"""Grava loops de som dos motores do Engine Simulator.

    python tools/gravar_loops.py                  -> som/loops/<motor>/*.wav (os 12)
    python tools/gravar_loops.py 08 11 --passo 500

Os .wav não vão pro git do projeto: suba a pasta do motor em
atv4-dados/loops/<motor>/ (o info.csv fica no projeto). O
tools/montar_assets.py --so loops copia de volta pro som/loops.

Precisa do tools/engine_sim_dyno compilado (bash tools/engine_sim_dyno/preparar.sh,
Linux). Os .mr da versão nossa do engine-sim (ATVs a01 a a08) gravam com ela
(build-nosso/engine-sim-gravar: som novo e canos de escape de verdade, mesma
saída; o som sai antes dos compressores dela, num volume fixo, e sem estouro
no escape). Pra cada motor: lenta.wav e, a cada 500 rpm de 1000 (ATV: do passo
logo abaixo da lenta) até o corte,
on_RRRR.wav (acelerando, borboleta toda aberta) e off_RRRR.wav (soltando,
borboleta fechada com o motor arrastado no mesmo rpm). O dinamômetro segura o
rpm, então cada gravação é um rpm só.

Corte do loop: ~2 s com um número inteiro de ciclos do motor (720°, que é o
período do ronco), começando e terminando num zero subindo (amostra anterior
< 0 <= amostra). Entre os pares de zeros possíveis fica o que tem a forma de
onda mais parecida dos dois lados da emenda. O .wav leva um bloco smpl com o
loop (o Godot lê com Loop Mode = Detect From WAV).
Na versão nossa: entre as emendas limpas, a que volta no ritmo do motor (ele
alterna batida forte e fraca), e o ruido_pct só do grave (o chiado do gás no
escape não repete de propósito).

Volume: o app do engine-sim passa o som por um nivelador (alvo 30000 de pico,
ganho máximo 1,9). Aqui o mesmo ganho é aplicado, mas constante no loop todo
(no app ele bombeia). info.csv tem o nível cru em dB de cada loop pra quem
quiser recuperar a diferença real entre on e off.
"""
import argparse
import csv
import glob
import os
import re
import struct
import subprocess
import sys
import tempfile
from multiprocessing import Pool

import numpy as np

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GRAVAR = os.path.join(RAIZ, "tools", "engine_sim_dyno", "build", "gravar")
# .mr da versão nossa do engine-sim (ATVs a01 a a08: "engine-sim: versao nossa"
# no cabeçalho): grava com ela (som novo e canos de escape de verdade)
GRAVAR_NOSSO = os.path.join(RAIZ, "tools", "engine_sim_dyno", "build-nosso", "engine-sim-gravar")
FS = 44100
ALVO_PICO, GANHO_MAX = 30000.0, 1.9  # nivelador do engine-sim (synthesizer.h)


def zeros_subindo(x, a, b):
    a, b = max(1, a), min(len(x), b)
    i = np.nonzero((x[a - 1:b - 1] < 0) & (x[a:b] >= 0))[0] + a
    return i


def emendas(x, rpm, n):
    """Todas as (inicio, fim, ciclos, nota da emenda) possíveis com n ciclos."""
    T = 120.0 / rpm * FS                       # um ciclo de 720° em amostras
    L = n * T
    w = 96                                     # ~2 ms de cada lado da emenda
    ini0 = int(0.2 * FS)
    tol = max(T / 8, 40)
    # o começo pode cair em qualquer zero até 1.2 s (cabendo o loop na
    # gravação): só no 1º ciclo a lenta da Avenger (1 cilindro, rpm solto)
    # não achava par bom (emenda 0.814, salto 52.7 = um estalo a cada 2 s)
    ini1 = max(ini0 + int(T) + 1, min(int(1.2 * FS), len(x) - int(L + tol) - w - 1))
    todas = []
    for s in zeros_subindo(x, ini0, ini1):
        alvo = s + L
        for e in zeros_subindo(x, int(alvo - tol), int(alvo + tol) + 1):
            if e + w >= len(x) or s < w:
                continue
            # emenda: o que vem antes do fim tem que parecer o que vem antes do
            # começo, e o que vem depois do começo, o que viria depois do fim
            a = np.concatenate([x[e - w:e], x[s:s + w]])
            b = np.concatenate([x[s - w:s], x[e:e + w]])
            nota = float(np.dot(a, b) / (np.linalg.norm(a) * np.linalg.norm(b) + 1e-9))
            todas.append((int(s), int(e), n, nota))
    return todas


# acima disso é o chiado do gás no escape (versão nossa), que não repete de um
# ciclo pro outro de propósito
GRAVE_HZ = 1500.0


def ritmo(g, emenda, T):
    """Quanto (até 1) o ciclo de cada lado da emenda parece o que viria ali:
    baixo = batida forte e fraca trocadas na volta do loop. g = o som só no grave."""
    s, e = emenda[:2]
    T = int(min(T, s, len(g) - e - 1))
    a = np.concatenate([g[e - T:e], g[s:s + T]])
    b = np.concatenate([g[s - T:s], g[e:e + T]])
    return float(np.dot(a, b) / (np.linalg.norm(a) * np.linalg.norm(b) + 1e-9))


def cortar(x, rpm, dur=2.0, nossa=False):
    """Devolve (inicio, fim, ciclos, nota da emenda). Loop = x[inicio:fim]."""
    T = 120.0 / rpm * FS
    n = max(1, int(round(dur * FS / T)))
    todas = emendas(x, rpm, n)
    if not nossa:
        return max(todas, key=lambda m: m[3], default=None)
    # soltando e na lenta o ATV alterna batida forte e fraca: vale um ciclo a
    # mais (número par) e, entre as emendas limpas, a que volta no ritmo (a
    # lenta do YFZ450 tropeçava a cada 2 s)
    todas += emendas(x, rpm, n + 1)
    if not todas:
        return None
    X = np.fft.rfft(x)
    X[int(GRAVE_HZ * len(x) / FS):] = 0
    g = np.fft.irfft(X, len(x))
    limpa = max(m[3] for m in todas) - 0.03
    return max((m for m in todas if m[3] >= limpa), key=lambda m: m[3] + ritmo(g, m, T))


def ruido_pct(loop, ciclos, nossa=False):
    """ruído = % da energia fora dos múltiplos da frequência do ciclo (720°): o
    que não se repete de um ciclo pro outro (motor irregular). Na lenta o rpm
    não fica preso e varia, então lá a conta não vale (~90%).
    ±1 faixa da FFT: num som muito "tonal", como o V8 com coletor 180°, o pico
    cai entre duas faixas e sem a folga dava ~100% num loop limpo.
    Versão nossa: só o grave, e com número par de ciclos vale também o padrão
    de 2 ciclos (forte e fraco), que emenda certo."""
    X = np.abs(np.fft.rfft(loop)) ** 2
    passos = [ciclos]
    if nossa:
        X = X[:int(GRAVE_HZ * len(loop) / FS)]
        if ciclos % 2 == 0:
            passos.append(ciclos // 2)
    melhor = 100.0
    for passo in passos:
        perto = np.zeros(len(X), bool)
        for d in (-1, 0, 1):
            j = np.arange(0, len(X), passo) + d
            perto[j[(j >= 0) & (j < len(X))]] = True
        melhor = min(melhor, 100 * (1 - X[perto].sum() / X.sum()))
    return melhor


def wav16(nome, a):
    dados = a.astype("<i2").tobytes()
    n = len(a)
    # smpl: 1 loop para frente de 0 até a última amostra
    smpl = struct.pack("<9I", 0, 0, int(1e9 / FS), 60, 0, 0, 0, 1, 0)
    smpl += struct.pack("<6I", 0, 0, 0, n - 1, 0, 0)
    fmt = struct.pack("<HHIIHH", 1, 1, FS, FS * 2, 2, 16)
    corpo = (b"WAVE" + b"fmt " + struct.pack("<I", len(fmt)) + fmt
             + b"data" + struct.pack("<I", len(dados)) + dados
             + b"smpl" + struct.pack("<I", len(smpl)) + smpl)
    with open(nome, "wb") as f:
        f.write(b"RIFF" + struct.pack("<I", len(corpo)) + corpo)


def rpm_inicial(mr, passo):
    """1º rpm gravado: o múltiplo do passo logo abaixo da lenta do .mr ("marcha
    lenta ~N rpm" no cabeçalho), nunca abaixo de 1000. Buggies e trucks (lenta
    650-1000) seguem em 1000; os ATVs (lenta 1300-1700) começam em 1000-1500
    (abaixo da lenta um monocilíndrico com carga apaga)."""
    with open(mr, encoding="utf-8") as f:
        m = re.search(r"marcha lenta ~(\d+) rpm", f.read(2000))
    if not m:
        return 1000
    return max(1000, int(m.group(1)) // passo * passo)


def gravador(mr):
    with open(mr, encoding="utf-8") as f:
        return GRAVAR_NOSSO if "engine-sim: versao nossa" in f.read(2000) else GRAVAR


def processar(mr, saida, passo):
    with tempfile.TemporaryDirectory(prefix="loops_") as tmp:  # f32 crus
        return gravar_motor(mr, saida, passo, tmp)


def gravar_motor(mr, saida, passo, tmp):
    nome = os.path.splitext(os.path.basename(mr))[0]
    nossa = gravador(mr) == GRAVAR_NOSSO
    r = subprocess.run([gravador(mr), mr, tmp, str(passo), str(rpm_inicial(mr, passo))],
                       capture_output=True, text=True)
    if r.returncode != 0:
        return nome, "ERRO: " + r.stdout[-500:]
    medido = {}
    for linha in r.stdout.split("\n"):
        p = linha.split()
        if len(p) == 4 and p[0] in ("lenta", "on", "off"):
            medido["lenta" if p[0] == "lenta" else "%s_%04d" % (p[0], int(p[1]))] = float(p[2])
    pasta = os.path.join(saida, nome)
    os.makedirs(pasta, exist_ok=True)
    linhas = []
    for f in sorted(glob.glob(os.path.join(tmp, "*.f32"))):
        chave = os.path.splitext(os.path.basename(f))[0]
        x = np.fromfile(f, np.float32).astype(np.float64)
        rpm = medido[chave]
        corte = cortar(x, rpm, nossa=nossa) if rpm >= 300 else None
        if corte is None:  # apagou, ou o som não tem onde emendar
            velho = os.path.join(pasta, chave + ".wav")
            if os.path.exists(velho):  # o loop da gravação passada não vale mais
                os.remove(velho)
            linhas.append(dict(arquivo=chave + ".wav (APAGOU)", rpm_medido=round(rpm), segundos=0, ciclos=0,
                               ganho=0, nivel_cru_db=0, emenda_corr=0, emenda_salto=0, ruido_pct=0))
            continue
        s, e, ciclos, nota = corte
        loop = x[s:e]
        pico = np.abs(loop).max()
        ganho = min(GANHO_MAX, ALVO_PICO / pico)
        y = np.clip(np.round(loop * ganho), -32768, 32767)
        wav16(os.path.join(pasta, chave + ".wav"), y)
        # salto na emenda comparado com o passo típico entre amostras
        salto = abs(y[0] - y[-1]) / (np.median(np.abs(np.diff(y))) + 1e-9)
        ruido = ruido_pct(loop, ciclos, nossa)
        linhas.append(dict(arquivo=chave + ".wav", rpm_medido=round(rpm), segundos=round(len(y) / FS, 3),
                           ciclos=ciclos, ganho=round(ganho, 6), nivel_cru_db=round(20 * np.log10(pico), 1),
                           emenda_corr=round(nota, 3), emenda_salto=round(salto, 2),
                           ruido_pct=round(ruido, 1)))
    with open(os.path.join(pasta, "info.csv"), "w", newline="") as fo:
        w = csv.DictWriter(fo, fieldnames=list(linhas[0]))
        w.writeheader()
        w.writerows(linhas)
    # o Godot deixa o csv como está (sem isso importa como tradução e às vezes cai)
    with open(os.path.join(pasta, "info.csv.import"), "w", newline="\n") as fo:
        fo.write('[remap]\n\nimporter="keep"\n')
    bons = [l for l in linhas if l["ciclos"]]
    if not bons:
        return nome, "ERRO: o motor não ficou ligado em nenhum rpm"
    piores = min(l["emenda_corr"] for l in bons)
    msg = "%d loops, pior emenda corr %.3f" % (len(bons), piores)
    if len(bons) < len(linhas):
        msg += ", APAGOU: " + " ".join(l["arquivo"] for l in linhas if not l["ciclos"])
    # soltando tem que ficar abaixo do acelerando (escape sem abafador no .mr
    # deixava os dois iguais)
    nivel = {l["arquivo"][:-4]: l["nivel_cru_db"] for l in bons}
    alto = [k for k in nivel if k.startswith("off_") and nivel[k] > nivel.get("on_" + k[4:], 1e9)]
    if alto:
        msg += ", soltando mais alto que acelerando: " + " ".join(alto)
    return nome, msg


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("motores", nargs="*", help="prefixo do arquivo (ex. 08); vazio = todos")
    ap.add_argument("--passo", type=int, default=500)
    ap.add_argument("--saida", default=os.path.join(RAIZ, "som", "loops"))
    ap.add_argument("-j", type=int, default=4)
    a = ap.parse_args()
    mrs = sorted(glob.glob(os.path.join(RAIZ, "som", "engine_sim", "*.mr")))
    if a.motores:
        mrs = [m for m in mrs if any(os.path.basename(m).startswith(p) for p in a.motores)]
    if not all(os.path.exists(gravador(m)) for m in mrs):
        sys.exit("falta compilar: bash tools/engine_sim_dyno/preparar.sh")
    with Pool(a.j) as pool:
        for nome, msg in pool.starmap(processar, [(m, a.saida, a.passo) for m in mrs]):
            print(nome, msg, flush=True)


if __name__ == "__main__":
    main()
