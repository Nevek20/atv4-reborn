"""Ajusta um motor do gerar_motores.py no dinamômetro sem tela (tools/engine_sim_dyno).

    python tools/ajustar_motores.py a05 a06            -> k_fluxo pela potência, placa pela lenta
    python tools/ajustar_motores.py a01=3.6            -> vazão já achada, só a lenta
    python tools/ajustar_motores.py a02:1.8            -> 2 tempos: vazão fixa, energia pela potência
    python tools/ajustar_motores.py a05 --medir 2.85   -> só mede (curva inteira)
    PLACA=0.995 python tools/ajustar_motores.py ...    -> placa da medida de potência

Motor com versao="nossa" (os ATVs) mede na versão nossa do engine-sim
(build-nosso/engine-sim-dyno, com os canos de escape de verdade).

Imprime "RESULTADO ..." pra copiar pro AJUSTE do gerar_motores.py. Não grava
nada no projeto (o .mr de teste vai pro diretório temporário).

- Potência: placa da lenta quase fechada (0.998) só pra partida; acelerador
  todo aberto no dinamômetro. k_fluxo multiplica pelo (alvo / medido)^0.85.
- Lenta: a placa não é monotônica nos monocilíndricos (aberta demais o motor
  apaga também), então varre de 0.9995 a 0.985 de 0.0005 em 0.0005 e refina
  em volta da melhor.
- 2 tempos (par de 4 tempos a 360°): só pegam com vazão alta; a energia da
  mistura (kJ/g, normal 48.1) acerta a potência.
"""
import copy
import os
import re
import subprocess
import sys
import tempfile
from multiprocessing import Pool

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(RAIZ, "tools"))
import gerar_motores as G  # noqa: E402

DYNO = os.path.join(RAIZ, "tools", "engine_sim_dyno", "build", "dyno")
# motores com versao="nossa" (os ATVs): a versão nossa do engine-sim
DYNO_NOSSO = os.path.join(RAIZ, "tools", "engine_sim_dyno", "build-nosso", "engine-sim-dyno")
PLACA = float(os.environ.get("PLACA", "0.998"))
TMP = tempfile.mkdtemp(prefix="ajuste_")


def motor(pref):
    return [m for m in G.MOTORES if m["arq"].startswith(pref + "_")][0]


def dyno_de(m):
    return DYNO_NOSSO if m.get("versao") == "nossa" else DYNO


def medir(pref, k, placa, energia=None, lenta=False):
    m = copy.deepcopy(motor(pref))
    m["k_fluxo"] = k
    m["admissoes"] = [dict(a, lenta=placa) for a in m["admissoes"]]
    if energia:
        m["combustivel"] = dict(m["combustivel"], energia=energia)
    arq = os.path.join(TMP, "%s_%d.mr" % (pref, os.getpid()))
    with open(arq, "w", encoding="utf-8") as f:
        f.write(G.montar(m))
    r = subprocess.run([dyno_de(m), arq] + (["lenta"] if lenta else []),
                       capture_output=True, text=True, timeout=900).stdout
    le = re.search(r"lenta (\d+) rpm", r)
    pk = re.search(r"pico (-?\d+) hp @ (\d+)", r)
    return (int(le.group(1)) if le else -1, int(pk.group(1)) if pk else 0,
            int(pk.group(2)) if pk else 0, r)


def ajustar(pref, k_2t=None, k_fixo=None):
    m = motor(pref)
    k, en, hp = k_fixo or k_2t or 1.0, None, 0
    if k_2t:
        en = 48.1
        for _ in range(7):
            _, hp, rpm, _ = medir(pref, k, PLACA, energia=en)
            print("%s k=%.4f energia=%.2f -> %d hp @ %d (alvo %d)" % (pref, k, en, hp, rpm, m["cv"]), flush=True)
            if hp > 0 and abs(hp - m["cv"]) <= max(1, 0.03 * m["cv"]):
                break
            en *= (m["cv"] / hp) ** 0.6 if hp > 0 else 1.15
    elif not k_fixo:
        for _ in range(7):
            _, hp, rpm, _ = medir(pref, k, PLACA)
            print("%s k=%.4f -> %d hp @ %d (alvo %d)" % (pref, k, hp, rpm, m["cv"]), flush=True)
            if hp > 0 and abs(hp - m["cv"]) <= max(1, 0.03 * m["cv"]):
                break
            f = m["cv"] / hp if hp > 0 else 2.0
            k *= min(max(f, 0.4), 2.5) ** 0.85

    def nota(p):
        le = medir(pref, k, p, energia=en, lenta=True)[0]
        return (abs(le - m["lenta"]) if le > 300 else 1e9), le

    (n, le), placa = min(((nota(p), p) for p in [0.9995 - 0.0005 * i for i in range(30)]),
                         key=lambda x: x[0][0])
    for d in (0.00025, 0.000125, 0.00006):
        for p in (placa - d, placa + d):
            if p < 0.9999:
                n2, le2 = nota(p)
                if n2 < n:
                    n, le, placa = n2, le2, p
    print("RESULTADO %s k_fluxo=%.4f placa=%.6f energia=%s lenta=%d (alvo %d) hp=%d (alvo %d)" % (
        pref, k, placa, "%.2f" % en if en else "-", le, m["lenta"], hp, m["cv"]), flush=True)


def main():
    a = sys.argv[1:]
    if "--medir" in a:
        i = a.index("--medir")
        print(medir(a[0], float(a[i + 1]), PLACA)[3])
        return
    tarefas = []
    for x in a:
        if ":" in x:
            p, k = x.split(":")
            tarefas.append((p, float(k), None))
        elif "=" in x:
            p, k = x.split("=")
            tarefas.append((p, None, float(k)))
        else:
            tarefas.append((x, None, None))
    if not all(os.path.exists(dyno_de(motor(t[0]))) for t in tarefas):
        sys.exit("falta compilar: bash tools/engine_sim_dyno/preparar.sh")
    with Pool(4) as pool:
        pool.starmap(ajustar, tarefas)


if __name__ == "__main__":
    main()
