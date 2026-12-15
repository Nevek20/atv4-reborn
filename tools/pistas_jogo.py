"""
pistas_jogo.py
==============
Catálogo das pistas do jogo (fase dos mapas, dez/2026): pra cada pista e
evento, onde está cada arquivo no archive e no stream. Os outros tools
(rx01_corrida.py, rx01_objetos.py, montar_pista.py) leem daqui em vez de
uma tabela feita à mão.

Fontes:
  xml 14875 (Tracks): cada nível com os tipos de evento que roda (SUPERCROSS,
    NATIONAL_LIGHT, RALLYCROSS...), clima e chão.
  xml 14840 (Championships): nível, tipo, classes de veículo, voltas e
    corredores de cada campeonato (o 1º Amateur que tem o nível vale).
  text 15205_en: nome da pista (CIR_01 = Harlan Raceway).
  Levels/<nível>/Env/<env>/Default/stream.header: o arquivo do relevo
    (NATIVE|/StreamT/<pasta>/<NÍVEL>.00N), um por ambiente.
  exe 0x4b10a8: pasta do evento pelo tipo. 3 NATIONAL_LIGHT = BIKES, 4
    NATIONAL_HEAVY = TRUCKS, 5..8 HILLCLIMB_LIGHT_UP/DOWN, HEAVY_UP/DOWN =
    BIKES_UP, BIKES_DOWN, TRUCKS_UP, TRUCKS_DOWN, 9/10 HEAD2HEAD_LIGHT/HEAVY =
    HEAD2HEAD_BIKES/TRUCKS; o resto pelo próprio nome (0x4b12c0: tabela
    0x83dda0), achado sem ligar pra maiúscula (Rallycross, Supercross, P2p).
  Ambiente: a pasta Env com o nome do tipo (Supercross, NATIONAL_HEAVY,
    HILLCLIMB_HEAVY_DOWN...) e, sem ela, Default. Conferido na CL01 (RAM:
    Env Supercross no evento Supercross); o resto é a mesma regra.

Chave da pista: o nível sem "_" em minúsculas (rx01, cir05, p2paus01). Nível
com mais de um tipo: o 1º do 14875 fica com a chave pura e os outros ganham
o tipo sem o prefixo da família (nat01 = NATIONAL_LIGHT, nat01_heavy;
cl01 = SUPERCROSS, cl01_sponsor_light).

Achados:
  - SX_02 (Baron Stadium) não foi apagada: o archive guarda a pasta como
    Levels/KhIB.skn (stream /StreamT/SX/SX02.000). Achada pelo stream.
  - NAT_NEW (Circuito del Primo) é o NAT09 dos campeonatos; o NAT_09 do
    14875 é a pista antiga (fora dos campeonatos).

Uso:
    python tools/pistas_jogo.py <unpacked>          -> data/pistas/catalogo.json
    python tools/pistas_jogo.py <unpacked> --lista  só imprime
"""
import json
import os
import re
import sys

PROJ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rx01_objetos  # noqa: E402  (ler_indice, achar, bloco)

# exe 0x4b10a8: pasta do evento pelo tipo (o resto pelo nome do tipo)
PASTA_EVENTO = {
    "NATIONAL_LIGHT": "BIKES", "NATIONAL_HEAVY": "TRUCKS",
    "HILLCLIMB_LIGHT_UP": "BIKES_UP", "HILLCLIMB_LIGHT_DOWN": "BIKES_DOWN",
    "HILLCLIMB_HEAVY_UP": "TRUCKS_UP", "HILLCLIMB_HEAVY_DOWN": "TRUCKS_DOWN",
    "HEAD2HEAD_LIGHT": "HEAD2HEAD_BIKES", "HEAD2HEAD_HEAVY": "HEAD2HEAD_TRUCKS",
}
# corrida com volta (o corrida.gd de hoje): AIT + checkpoints + circuito
CORRIDA = {"SUPERCROSS", "RALLYCROSS", "CIRCUIT", "NATIONAL_LIGHT", "NATIONAL_HEAVY", "P2P",
           "HEAD2HEAD_LIGHT", "HEAD2HEAD_HEAVY"}
PREFIXOS = ("NATIONAL_", "HILLCLIMB_", "HEAD2HEAD_")

_cache = {}


def _xml(u, n):
    import glob
    f = glob.glob(os.path.join(u, "xml", "%05d_*.xml" % n))
    return open(f[0], encoding="latin1").read() if f else ""


def _pastas_niveis(ind):
    """nível -> pasta no archive, pelo stream.header (SX_02 = KhIB.skn)"""
    out = {}
    for c in ind:
        m = re.match(r"Levels/([^/]+)/", c)
        if m:
            out.setdefault(m.group(1).upper(), m.group(1))
    return out


def _streams(u, ind):
    """(pasta do nível, env) -> /StreamT/<pasta>/<arquivo>"""
    out = {}
    for c in ind:
        m = re.match(r"Levels/([^/]+)/Env/([^/]+)/Default/stream\.header$", c)
        if not m:
            continue
        try:
            d = rx01_objetos.bloco(u, ind, c)
        except OSError:
            continue                   # alguns viraram pasta no unpacked (FS_08, LFS_01...)
        s = re.findall(rb"NATIVE\|(/StreamT/[ -~]+?\.\d\d\d)", d)
        if s:
            out[(m.group(1), m.group(2).lower())] = s[0].decode("latin1")
    return out


def _subpastas(ind, base):
    """nomes das subpastas de base/ no archive (como estão)"""
    out = {}
    for c in ind:
        if c.startswith(base):
            p = c[len(base):].split("/")
            if len(p) > 1:
                out.setdefault(p[0].lower(), p[0])
    return out


def _stream_chute(lv, env, envs):
    """arquivo do relevo quando o stream.header não abre (FS_08, LFS_01,
    LNA_02, MIN_01/02...): a regra dos 101 lidos. Pasta = 2 primeiras letras
    do nível, nome = nível sem "_" (até 8 letras: MINBowli, NATTRAIN), .000 =
    Default e os outros ambientes em ordem alfabética (.001, .002...)"""
    outros = sorted(e for e in envs.values() if "." not in e and e.lower() != "default")
    k = 0 if env.lower() == "default" else 1 + [e.lower() for e in outros].index(env.lower())
    return "/StreamT/%s/%s.%03d" % (lv[:2], lv.replace("_", "")[:8], k)


def catalogo(u):
    if "cat" in _cache:
        return _cache["cat"]
    ind = rx01_objetos.ler_indice()
    nomes = {}
    for linha in open(os.path.join(u, "text", "15205_en.txt"), encoding="latin1"):
        p = linha.rstrip("\n").split("\t")
        if len(p) >= 2:
            nomes[p[0].upper()] = p[1]
    # 14875 Tracks: nível -> [(tipo, clima, chão)]
    x = _xml(u, 14875)
    i, j = x.find("<Tracks>"), x.find("</Tracks>")
    tipos = {}
    for m in re.finditer(r"\n      <(\w+)>(.*?)\n      </\1>", x[i:j], re.S):
        tipos[m.group(1).upper()] = [(t, (re.search(r'Weather="(\w+)"', a) or [None, None])[1],
                                      (re.search(r'Surface="(\w+)"', a) or [None, None])[1])
                                     for t, a in re.findall(r"<(\w+)([^>]*)/>", m.group(2))]
    # 14840 campeonatos: (nível, tipo) -> classes, voltas, corredores
    camp = {}
    x = _xml(u, 14840)
    for m in re.finditer(r'<(\w+) LongName="[^"]*" SkillLevel="(\w+)" Event="(\w+)"[^>]*?Vehicle="(\w+)" '
                         r'Laps="(\d+)" NumRankings="(\d+)">(.*?)</\1>', x, re.S):
        _, nivel_skill, tipo, veic, laps, nr, corpo = m.groups()
        for lv in re.findall(r'LevelName="(\w+)"', corpo):
            e = camp.setdefault((lv.upper(), tipo), {"veiculos": [], "voltas": None, "corredores": None,
                                                     "campeonatos": 0})
            if veic not in e["veiculos"]:
                e["veiculos"].append(veic)
            e["campeonatos"] += 1
            if e["voltas"] is None or nivel_skill == "SKILL_LEVEL_AMATEUR" and e.get("_skill") != "SKILL_LEVEL_AMATEUR":
                e["voltas"], e["corredores"], e["_skill"] = int(laps), int(nr), nivel_skill
    # níveis dos campeonatos que o 14875 não lista (NAT_NEW): os tipos do 14840
    for (lv, tipo) in camp:
        if lv not in tipos:
            tipos.setdefault(lv, [])
        if tipo not in [t[0] for t in tipos[lv]]:
            tipos[lv].append((tipo, None, None))
    pastas = _pastas_niveis(ind)
    streams = _streams(u, ind)
    # nível sem pasta: a do stream com o nome dele (SX_02 -> KhIB.skn)
    por_stream = {}
    for (pasta, env), s in streams.items():
        por_stream.setdefault(os.path.basename(s).split(".")[0].upper(), pasta)
    cat = {}
    for lv, lista in tipos.items():
        pasta = pastas.get(lv) or por_stream.get(lv.replace("_", ""))
        if pasta is None:
            continue                    # TC_01: sem nada no archive
        envs = _subpastas(ind, "Levels/%s/Env/" % pasta)
        evs = _subpastas(ind, "Levels/%s/Event/" % pasta)
        base = lv.replace("_", "").lower()
        for k, (tipo, clima, chao) in enumerate(lista):
            suf = tipo
            for p in PREFIXOS:
                if suf.startswith(p):
                    suf = suf[len(p):]
            chave = base if k == 0 else "%s_%s" % (base, suf.lower())
            ev = evs.get(PASTA_EVENTO.get(tipo, tipo).lower())
            env = envs.get(tipo.lower(), "Default")
            c = camp.get((lv, tipo), {})
            st = streams.get((pasta, env.lower()))
            if st is None:
                st = _stream_chute(lv, env, envs)
            cat[chave] = {
                "nivel": lv, "pasta": pasta, "nome": nomes.get(lv, lv), "tipo": tipo,
                "evento": ev, "env": env, "clima": clima, "chao": chao,
                "stream": st, "stream_lido": (pasta, env.lower()) in streams,
                "corrida": tipo in CORRIDA,
                "veiculos": c.get("veiculos", []), "voltas": c.get("voltas"),
                "corredores": c.get("corredores"), "campeonatos": c.get("campeonatos", 0),
            }
    _cache["cat"] = cat
    return cat


def config(chave, u, ind=None):
    """os arquivos de uma pista pro rx01_corrida / rx01_objetos: os do evento
    (AIT, checkpoints, circuito, entidades, TrackSetup, instâncias do env), o
    Environment.xml do env, a multidão e o detalhe do chão. Falta = None"""
    ind = ind or rx01_objetos.ler_indice()
    c = dict(catalogo(u)[chave])
    nv = "Levels/%s" % c["pasta"]
    ev = "%s/Event/%s" % (nv, c["evento"]) if c["evento"] else None
    c.update({"ait": None, "cps": None, "circuito": None, "entidades": None, "setup": None, "instancias": None})
    if ev:
        for cam in ind:
            if not cam.startswith(ev + "/"):
                continue
            resto = cam[len(ev) + 1:]
            if "/" not in resto:
                if resto.upper() == c["evento"].upper() + ".BIN" or resto.upper() == c["tipo"] + ".BIN":
                    c["entidades"] = cam
                    continue
                if resto.startswith("#"):
                    try:
                        d = rx01_objetos.bloco(u, ind, cam)
                    except OSError:
                        continue
                    if d[:7] == b"AIT 1.1":
                        c["ait"] = cam
                    elif b"<CP " in d:
                        c["cps"] = cam
                    elif b"mCircuitLength" in d:
                        c["circuito"] = cam
            elif resto.upper().startswith("TRACKSETUP/"):
                c["setup"] = cam
        # instâncias: Event/<evento>/<env>/#..., sem o env a Default
        for env in (c["env"], "Default"):
            achou = [cam for cam in ind if cam.lower().startswith((ev + "/" + env + "/").lower())
                     and cam.count("/") == ev.count("/") + 2]
            if achou:
                c["instancias"] = achou[0]
                break
    c["ambiente"] = rx01_objetos.achar(ind, "%s/Env/%s/Environment.xml" % (nv, c["env"])) \
        or rx01_objetos.achar(ind, "%s/Env/Default/Environment.xml" % nv)
    c["detalhe"] = rx01_objetos.achar(ind, "%s/Env/%s/Default/DETAIL.bog" % (nv, c["env"])) \
        or rx01_objetos.achar(ind, "%s/Env/Default/Default/DETAIL.bog" % nv)
    # multidão: o .wahoo da pasta Models/Wahoos e o .wfn dos nomes (o 1º par)
    wah = sorted(cam for cam in ind if cam.startswith(nv + "/Models/Wahoos/") and cam.endswith(".wahoo"))
    c["multidao"] = None
    if wah:
        pasta_w = wah[0].rsplit("/", 1)[0]
        wfn = [cam for cam in ind if cam.startswith(pasta_w + "/#") and cam.count("/") == wah[0].count("/")]
        for cand in wfn:
            try:
                d = rx01_objetos.bloco(u, ind, cand)
            except OSError:
                continue
            if len(d) > 12 and d[:4] != b"OHAW":
                c["multidao"] = (wah[0], cand)
                break
    return c


def main():
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("unpacked")
    ap.add_argument("--lista", action="store_true")
    a = ap.parse_args()
    cat = catalogo(a.unpacked)
    for k, c in sorted(cat.items()):
        print("%-24s %-12s %-24s %-20s evento %-16s env %-20s %s %s" % (
            k, c["nivel"], c["nome"], c["tipo"], c["evento"], c["env"], c["stream"],
            ",".join(c["veiculos"])))
    if a.lista:
        return
    sai = os.path.join(PROJ, "data", "pistas", "catalogo.json")
    os.makedirs(os.path.dirname(sai), exist_ok=True)
    json.dump({"fonte": "tools/pistas_jogo.py (14875 Tracks, 14840, stream.header, exe 0x4b10a8)",
               "pistas": {k: {kk: vv for kk, vv in v.items() if not kk.startswith("_")} for k, v in sorted(cat.items())}},
              open(sai, "w", encoding="utf-8"), indent=1, ensure_ascii=False)
    print("%d pistas -> %s" % (len(cat), sai))


if __name__ == "__main__":
    main()
