"""
rodar_tudo.py
=============
Roda TODOS os testes sem tela do projeto e mostra ok / FALHA / ERRO de cada
um. É a rede de segurança: rode antes e depois de qualquer arrumação ou
mudança grande e compare.

  - Testes de conferência: tests/teste_*.gd que terminam imprimindo
    "teste_x: ok" ou "teste_x: FALHA" (achados sozinhos pelo texto do arquivo).
  - Speedrun do Sphinx (rodar_testes.py --conferir): sempre, com ok/FALHA.
  - Relatórios (--relatorios): os que só imprimem números (capota, de lado,
    entrada, extra) e o tests/rodar_testes.py inteiro (os 3 carros). Aqui só
    conta se rodaram sem erro.
  - ERRO = erro de script do Godot (Parse Error, SCRIPT ERROR com "Invalid"),
    saída sem a linha final, travou ou estourou o tempo. No 1º erro de
    script o teste é parado em ESPERA_ERRO s (já é ERRO; antes ficava 900 s
    preso quando o erro cortava o _process antes do quit()).
  - Travou = o Godot ficou TRAVADO s sem gastar CPU (deadlock: o
    teste_derrapagem parou assim 1 vez na suíte, dez/2026). Só no Linux (no
    Windows o Godot de console é um lançador e quem trabalha é o filho). Com
    o gdb instalado, a pilha de cada thread vai pro fim do log.
  - SEM ASSETS = ERRO ou FALHA com aviso de asset faltando no log (pasta
    assets/ incompleta, ex. na nuvem). Conta como problema: no PC, com os
    assets, um caminho errado no código também cai aqui.

Precisa do Godot de console no PATH ou na variável GODOT, ex. (cmd):
    set GODOT=C:\\Godot\\Godot_v4.8-stable_win64_console.exe
Uso (na pasta do projeto):
    python tests/rodar_tudo.py                  :: os de conferência, em paralelo
    python tests/rodar_tudo.py --relatorios     :: + os relatórios e o rodar_testes
    python tests/rodar_tudo.py volante pedras   :: só os que têm esses nomes (speedrun = o do Sphinx)
                                                (VARIANTES: o mesmo teste com outro veículo, teste_x@rótulo)
    python tests/rodar_tudo.py -j 2             :: 2 de cada vez (padrão: núcleos / 2)
Os logs ficam em tests/.saida/<teste>.log (fora do git).
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tools"))
import godot_caminho  # noqa: E402  (acha o Godot: GODOT, o mais novo da pasta dele, ou o PATH)

PROJ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TESTS = os.path.join(PROJ, "tests")
SAIDA = os.path.join(TESTS, ".saida")
OFICINA_TESTES = os.path.join(SAIDA, "oficina_testes.json").replace("\\", "/")
TEMPO = 900                       # s por teste
ESPERA_ERRO = 3                   # s depois do 1º erro de script até parar o teste
TRAVADO = 60                      # s sem gastar CPU = travou (só no Linux)

# relatórios: imprimem números pra comparar, sem ok/FALHA
RELATORIOS = ["teste_capota.gd", "teste_de_lado.gd", "teste_entrada.tscn"]
# variáveis que o teste precisa (o padrão de cada um já serve; aqui só os que
# o CLAUDE.md roda com um valor)
AMBIENTE = {"teste_batida.gd": {"VEL": "20"}, "teste_lascas.gd": {"VEL": "20"},
            "teste_entrada.tscn": {"VEL": "110"}, "teste_modo_fiel.gd": {"MODO_FIEL": "1"},
            "teste_braco_guidao.gd": {"MANOBRAS": "todas"}}
# os que rodam com passo fixo (o CLAUDE.md passa --fixed-fps 50)
FIXO_50 = {"teste_moto_bonus.gd", "teste_treme.gd", "teste_ladeira.gd", "teste_ia.gd", "teste_corrida_cl01.gd", "teste_manobras.gd",
           "teste_portao.gd", "teste_queda.gd", "teste_ragdoll.gd", "teste_ragdoll_protege.gd", "teste_ragdoll_batida.gd",
           "teste_ragdoll_chao.gd", "teste_ragdoll_carro.gd",
           "teste_queda_livre.gd", "teste_preload.gd", "teste_dor.gd",
           "teste_levantar.gd", "teste_ia_manobra.gd", "teste_ia_preload.gd", "teste_marcas.gd", "teste_moto_queda.gd", "teste_moto_manobras.gd"}
ARGS = {"teste_treme.gd": ["--", "0"], "teste_ladeira.gd": ["--", "0"]}
# o mesmo teste outra vez com outros argumentos (rótulo, argumentos, variáveis
# a mais): aparece como teste_x@rótulo, com log próprio
VARIANTES = {"teste_braco_guidao.gd": [("moto", ["--", "BIKE_05"], {})]}

RUIDO_RE = re.compile(r"^\s*at: |^ERROR: \d+ resources|^WARNING: \d+ ObjectDB|ObjectDB instances|^Godot Engine")
ERRO_RE = re.compile(r"Parse Error|Compile Error|Failed to load script|SCRIPT ERROR: (Invalid|Attempt|Out of bounds|Nonexistent)")
# avisos de asset faltando (push_warning do projeto e o loader do Godot)
SEM_ASSETS_RE = re.compile(r"[Rr]ode o? ?(tools/)?\w+\.py|docs/assets\.md|"
                           r"(Failed loading resource|Cannot open file|No loader found for resource|"
                           r"Resource file not found|File not found)[^\n]*res://assets/")


def godot() -> str:
    g = godot_caminho.achar()
    if not g:
        sys.exit("[!] não achei o Godot (%s). Ponha no PATH ou:\n"
                 "  set GODOT=C:\\caminho\\Godot_v4.x-stable_win64_console.exe" % os.environ.get("GODOT", "godot"))
    return g


def conferencias() -> list:
    out = []
    for f in sorted(os.listdir(TESTS)):
        if f.startswith("teste_") and f.endswith(".gd") and f not in RELATORIOS:
            texto = open(os.path.join(TESTS, f), encoding="utf-8").read()
            if re.search(r'"%s:? ' % f[:-3], texto) or re.search(r'"%s:' % f[:-3], texto):
                out.append(f)
    return out


def rodar(g: str, arq: str, relatorio: bool, variante=None) -> dict:
    nome = arq.rsplit(".", 1)[0]
    rotulo = nome + ("@" + variante[0] if variante else "")
    cmd = [g, "--headless", "--path", PROJ]
    if arq in FIXO_50:
        cmd += ["--fixed-fps", "50"]
    if arq.endswith(".tscn"):
        cmd.append("res://tests/" + arq)
    else:
        cmd += ["-s", "res://tests/" + arq]
    cmd += variante[1] if variante else ARGS.get(arq, [])
    amb = dict(os.environ)
    amb["MODELO_EDITADO"] = "0"     # a carroceria editada no Blender fica de fora (os testes medem o jogo)
    # a oficina do PC (peças, pintura e piloto salvos) fica de fora: os testes
    # medem o carro de fábrica (o Renegade com pneu e aro comprados falhava)
    amb["OFICINA_ARQ"] = OFICINA_TESTES
    amb.update(AMBIENTE.get(arq, {}))
    if variante:
        amb.update(variante[2])
    t0 = time.time()
    saida, fim = executar(cmd, amb)
    dt = time.time() - t0
    with open(os.path.join(SAIDA, rotulo + ".log"), "w", encoding="utf-8") as f:
        f.write(saida)
    linhas = [l for l in saida.splitlines() if l.strip() and not RUIDO_RE.search(l)]
    final = ""
    for l in reversed(linhas):
        if re.match(r"\s*%s:? " % re.escape(nome), l) or l.startswith(nome + ":"):
            final = l.strip()
            break
    falta = SEM_ASSETS_RE.search(saida)
    if fim == "travou":
        estado = "ERRO"
        resumo = "travou (%d s sem gastar CPU; pilha no fim do log)" % TRAVADO
    elif fim == "estourou":
        estado = "ERRO"
        resumo = "estourou %d s" % TEMPO
    elif ERRO_RE.search(saida):
        estado = "ERRO"
        resumo = next((l.strip() for l in linhas if ERRO_RE.search(l)), "erro de script")
    elif relatorio:
        estado = "rodou"
        uteis = [l for l in linhas if not re.match(r"\s*(ERROR|WARNING|SCRIPT ERROR):|\s*GDScript backtrace|\s*\[\d+\] ", l)]
        resumo = uteis[-1].strip() if uteis else ""
    elif not final:
        estado = "ERRO"
        resumo = "sem a linha final (%s: ok/FALHA)" % nome
    elif re.match(r"\s*%s:? ok\b" % re.escape(nome), final):
        estado = "ok"
        resumo = final
    else:
        # "FALHA", "1 falhas" ou qualquer coisa que não seja "ok"
        estado = "FALHA"
        resumo = final
    if falta and estado in ("ERRO", "FALHA"):
        linha = saida[saida.rfind("\n", 0, falta.start()) + 1:].split("\n", 1)[0].strip()
        estado = "SEM ASSETS"
        if not SEM_ASSETS_RE.search(resumo):      # o resumo já diz o que falta? fica só ele
            resumo = "%s | %s" % (linha[:70], resumo)
    return {"nome": rotulo, "estado": estado, "tempo": dt, "resumo": resumo}


def cpu_s(pid: int):
    """tempo de CPU do processo em s (todas as threads), None fora do Linux"""
    try:
        with open("/proc/%d/stat" % pid) as f:
            c = f.read().rsplit(")", 1)[1].split()
        return (int(c[11]) + int(c[12])) / os.sysconf("SC_CLK_TCK")
    except (OSError, ValueError, IndexError, AttributeError):
        return None


def pilha(pid: int) -> str:
    """a pilha de cada thread do processo travado (gdb), pro log"""
    if not shutil.which("gdb"):
        return "\n[rodar_tudo] travou; sem gdb pra pegar a pilha\n"
    try:
        r = subprocess.run(["gdb", "-p", str(pid), "-batch", "-ex", "thread apply all bt"],
                           capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=120)
        return "\n[rodar_tudo] travou; pilha das threads (gdb):\n" + r.stdout + r.stderr
    except (OSError, subprocess.TimeoutExpired) as e:
        return "\n[rodar_tudo] travou; o gdb falhou: %s\n" % e


def executar(cmd: list, amb: dict) -> tuple:
    """roda o Godot lendo a saída aos poucos: devolve (saída, fim), fim = None,
    "travou" ou "estourou". Para o processo ESPERA_ERRO s depois do 1º erro
    de script, TRAVADO s sem gastar CPU ou no TEMPO."""
    p = subprocess.Popen(cmd, cwd=PROJ, env=amb, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                         text=True, encoding="utf-8", errors="replace")
    linhas = []
    marca = {"erro": None}

    def ler():
        for l in p.stdout:
            linhas.append(l)
            if marca["erro"] is None and ERRO_RE.search(l):
                marca["erro"] = time.time()

    th = threading.Thread(target=ler, daemon=True)
    th.start()
    t0 = time.time()
    fim = None
    extra = ""
    cpu_ant, t_cpu = cpu_s(p.pid), t0      # última vez que a CPU andou
    while p.poll() is None:
        agora = time.time()
        if marca["erro"] is not None and agora - marca["erro"] > ESPERA_ERRO:
            p.kill()
            break
        if agora - t0 > TEMPO:
            p.kill()
            fim = "estourou"
            break
        cpu = cpu_s(p.pid)
        if cpu is not None and cpu_ant is not None:
            if cpu - cpu_ant > 0.05:
                cpu_ant, t_cpu = cpu, agora
            elif agora - t_cpu > TRAVADO:
                extra = pilha(p.pid)
                p.kill()
                fim = "travou"
                break
        time.sleep(0.2)
    p.wait()
    th.join(5)
    return "".join(linhas) + extra, fim


def rodar_testes_py(conferir: bool = False) -> dict:
    """o rodar_testes.py: com conferir, só o speedrun do Sphinx com ok/FALHA
    (sempre roda); sem, os 3 carros só como relatório (--relatorios)"""
    t0 = time.time()
    p = subprocess.run([sys.executable, os.path.join(TESTS, "rodar_testes.py")] + (["--conferir"] if conferir else []), cwd=PROJ,
                       capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=TEMPO)
    saida = p.stdout + p.stderr
    with open(os.path.join(SAIDA, "rodar_testes.log"), "w", encoding="utf-8") as f:
        f.write(saida)
    linhas = [l for l in saida.splitlines() if l.strip()]
    resumo = linhas[-1].strip() if linhas else ""
    if conferir:
        estado = "ok" if p.returncode == 0 else ("FALHA" if resumo.startswith("rodar_testes: FALHA") else "ERRO")
        return {"nome": "speedrun (rodar_testes)", "estado": estado, "tempo": time.time() - t0, "resumo": resumo}
    ok = p.returncode == 0 and not ERRO_RE.search(saida)
    return {"nome": "rodar_testes.py", "estado": "rodou" if ok else "ERRO",
            "tempo": time.time() - t0, "resumo": resumo}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("filtro", nargs="*", help="só os testes com esses pedaços de nome")
    ap.add_argument("--relatorios", action="store_true", help="roda também os relatórios e o rodar_testes.py")
    ap.add_argument("-j", type=int, default=max(1, (os.cpu_count() or 2) // 2), help="quantos de cada vez")
    a = ap.parse_args()
    g = godot()
    os.makedirs(SAIDA, exist_ok=True)
    if os.path.exists(OFICINA_TESTES):
        os.remove(OFICINA_TESTES)          # começa sem nada comprado
    lista = []
    for f in conferencias():
        lista.append((f, False, None))
        lista += [(f, False, v) for v in VARIANTES.get(f, [])]
    if a.relatorios:
        lista += [(f, True, None) for f in RELATORIOS]
    if a.filtro:
        lista = [x for x in lista if any(k in x[0] for k in a.filtro)]
    print("[+] %d testes, %d de cada vez (logs em tests/.saida)" % (len(lista), a.j))
    t0 = time.time()
    res = []
    with ThreadPoolExecutor(a.j) as ex:
        for r in ex.map(lambda x: rodar(g, x[0], x[1], x[2]), lista):
            res.append(r)
            print("  %-10s %-24s %5.0f s  %s" % (r["estado"], r["nome"], r["tempo"], r["resumo"][:110]), flush=True)
    if not a.filtro or any(k in "speedrun rodar_testes" for k in a.filtro):
        r = rodar_testes_py(conferir=True)
        res.append(r)
        print("  %-10s %-24s %5.0f s  %s" % (r["estado"], r["nome"], r["tempo"], r["resumo"][:110]), flush=True)
    if a.relatorios and not a.filtro:
        r = rodar_testes_py()
        res.append(r)
        print("  %-10s %-24s %5.0f s  %s" % (r["estado"], r["nome"], r["tempo"], r["resumo"][:110]), flush=True)
    ruins = [r for r in res if r["estado"] in ("FALHA", "ERRO", "SEM ASSETS")]
    print("\n[%s] %d ok/rodou, %d com problema, %.0f s no total" % (
        "OK" if not ruins else "PROBLEMA", len(res) - len(ruins), len(ruins), time.time() - t0))
    for r in ruins:
        print("  %s %s: %s" % (r["estado"], r["nome"], r["resumo"]))
    if any(r["estado"] == "SEM ASSETS" for r in ruins):
        print("  (SEM ASSETS: falta coisa na pasta assets/; gere no PC, docs/comandos.md)")
    sys.exit(1 if ruins else 0)


if __name__ == "__main__":
    main()
