"""
rx01_corrida.py
===============
Dados da corrida do RX01 (Rallycross) -> data/pistas/rx01/corrida.json.

Fontes (Levels/RX_01/Event/Rallycross, data/arquivos.tsv):
  #b953876a (other/12288) "AIT 1.1 ExportedTrack": o traçado da IA. Cabeçalho
    0x14 = n de links (75); links de 0x70 bytes a partir de 0x3c (loader
    0x329f98): +0x00 ponto (a linha da volta gravada, até 12 m fora do
    centro), +0x0c direção, +0x18 normal, +0x24 LARGURA da pista (m, 25..34;
    não é velocidade: 0x32a6c8/0x32a708 = -/+ metade dela), +0x28 4 ligações
    pra um lado e +0x38 4 pro outro (-1 = nenhuma; +0x28 = "prox"), +0x48 tem
    bloco extra (68 de 75), +0x4c bloco (0x32a990): limite de velocidade em
    mph (-1 em todos = nenhum; vale 1..150 mph), +0x50 carga do PreLoad da
    IA (0x350460; 0 no RX01, 1.0 em 6 cristas da CL01), +0x5c centro, +0x68 / +0x6c
    largura à esquerda (negativa) / direita. Pra IA (o 0x3525f8 liga
    DAT_0055155c = 1) a pista vai dessas larguras do bloco e o zero
    (0x32a8d0) é o centro +0x5c; sem bloco, -+largura/2 em volta do ponto e
    o zero no meio (o próprio ponto). Depois, 24 bytes por link (todos
    iguais no RX01: 1, 1.0, -1, -1, -1, 0).
  #7c14cf48 (raw/12289+366) XML dos checkpoints: 1 CP (Type 2) na linha de
    chegada, AILink 50.
  #c0675b52 (raw/12289+1230) XML do circuito: mFirstLink 51,
    mCircuitLength 1810.4, mStartingOffset 1759.7, mFirstLapLength 54.8.
  RALLYCROSS.bin (other/12289): 8 cStartPosition (o grid) e 14
    cInstantRespotBox (reposição na hora: em cima das arquibancadas e cabanas).
  TrackSetup/RALLYCROSS.xml (raw/12290): Respotting (mSafePlayerDistance 8,
    mUprightTolerance 0.93, mWaterUprightTolerance 0.99, mWaterDepthTolerance
    0.01), Logic, Boundary, RollingStart.
  IntroCameras.XML (raw/12287) + CameraSpline.XML (xml/12287_Intro1): a
    câmera de introdução (caminho Intro1, 7 nós, alvo Introlookat1, 5 nós,
    as duas a 35 m/s).
  14840 (eventos): Rallycross Amateur buggy/truck Laps="5" NumRankings="8".
CL01 (nov/2026, --pista cl01): o evento Supercross (o dos saves, Env
Supercross), Levels/CL_01/Event/Supercross: AIT #da5dcf5e (69 links), XML
dos checkpoints #8f5006ce (2 CPs: o 0 tipo 4 no link 30 = o da volta,
mLapCheckpoint; o 1 tipo 1 no link 38 = o 1º depois da largada,
mFirstCheckpoint; cada um com a lista NextCP), circuito #561ddc8e
(mFirstLink 37, mCircuitLength 1076.5, mStartingOffset 24.7,
mFirstLapLength 1070.3, mSecondLapLength, mLapLinkToCPLength 18.5),
SUPERCROSS.bin (8 cStartPosition atrás do portão, 17 cInstantRespotBox e o
cHoleshotBox), TrackSetup/SUPERCROSS.xml, IntroCameras.XML +
CameraSpline.XML. 14840: AMATEUR_SX_ATV_NORMAL Laps="5" NumRankings="8".
Os arquivos vêm pelo caminho do archive (data/arquivos.tsv, achar() do
rx01_objetos: nome ou #crc), não por número de bloco.
Uso:
    python tools/rx01_corrida.py <unpacked> [--pista rx01|cl01]
"""
import json
import os
import re
import struct
import sys

PROJ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


# arquivos do evento de cada pista (caminho no archive; o nome que só existe
# como #crc vale o nome do hash, como o jogo acha)
LIMITE_BUSCA = 200000      # passos da busca de anel (grafos grandes: o 1º anel achado serve)


def rota(links, lig, primeiro, comp_jogo, aberta=False):
    """a rota da corrida pelo grafo do AIT: do mFirstLink, a cada link o
    seguinte é a ligação que fica à frente (direção +0x0c do link); numa
    bifurcação vale a que fecha o anel com o comprimento mais perto do
    mCircuitLength. RX01: um anel na ordem contrária dos índices; CL01: a reta
    da largada (37, 38) entra no anel no link 1 e no 31 o anel segue pro 32
    (o 33..36 volta pro portão). Devolve [anel a partir da entrada, links
    antes da entrada, comprimento do anel nos pontos]. Aberta (P2P, sem
    volta): o caminho da largada até onde não tem mais link à frente, na
    bifurcação o que ainda não passou; devolve [caminho, [], comprimento].
    A busca de todos os caminhos é exponencial (as P2P têm 720 a 990 links:
    estourou a memória): tem teto de passos e anda sem copiar o caminho"""
    import math

    def frente(k):
        p, d = links[k]["p"], links[k]["dir"]
        return [j for j in lig[k] if (links[j]["p"][0] - p[0]) * d[0] + (links[j]["p"][2] - p[2]) * d[2] > 0.0]

    def comp(anel):
        return sum(math.dist((links[anel[i]]["p"][0], links[anel[i]]["p"][2]),
                             (links[anel[(i + 1) % len(anel)]]["p"][0], links[anel[(i + 1) % len(anel)]]["p"][2]))
                   for i in range(len(anel)))

    if aberta:
        cam = [primeiro]
        visto = {primeiro}
        while True:
            prox = [j for j in frente(cam[-1]) if j not in visto]
            if not prox:
                break
            cam.append(prox[0])
            visto.add(prox[0])
        c = sum(math.dist((links[cam[i]]["p"][0], links[cam[i]]["p"][2]),
                          (links[cam[i + 1]]["p"][0], links[cam[i + 1]]["p"][2])) for i in range(len(cam) - 1))
        return cam, [], round(c, 3)

    passos = [0]
    saidas = []

    def andar(caminho, visto):
        """todos os caminhos até repetir um link: [caminho, onde fechou]"""
        for j in frente(caminho[-1]):
            passos[0] += 1
            if passos[0] > LIMITE_BUSCA and saidas:
                return
            if j in visto:
                saidas.append((list(caminho), caminho.index(j)))
            else:
                caminho.append(j)
                visto.add(j)
                andar(caminho, visto)
                caminho.pop()
                visto.discard(j)

    sys.setrecursionlimit(max(sys.getrecursionlimit(), 4 * len(links) + 100))
    andar([primeiro], {primeiro})
    melhor = None
    for caminho, i in saidas:
        anel = caminho[i:]
        if melhor is None or abs(comp(anel) - comp_jogo) < abs(comp(melhor[0]) - comp_jogo):
            melhor = (anel, caminho[:i])
    return melhor[0], melhor[1], round(comp(melhor[0]), 3)


def main():
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("unpacked")
    ap.add_argument("--pista", default="rx01", help="chave do data/pistas/catalogo.json (tools/pistas_jogo.py)")
    a = ap.parse_args()
    u = a.unpacked
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import rx01_objetos
    import pistas_jogo
    ind = rx01_objetos.ler_indice()
    # os arquivos do evento pelo catálogo (AIT, checkpoints, circuito,
    # entidades, TrackSetup), como o jogo acha (exe 0x4b10a8)
    cfg = pistas_jogo.config(a.pista, u, ind)
    evento = "Levels/%s/Event/%s" % (cfg["pasta"], cfg["evento"])

    def arq(chave):
        """um arquivo do evento: pela chave do catálogo (ait, cps...) ou pelo
        nome dentro da pasta do evento (IntroCameras.XML)"""
        cam = cfg.get(chave) if chave in cfg else rx01_objetos.achar(ind, evento + "/" + chave)
        assert cam, "%s: sem %s em %s (data/arquivos.tsv)" % (a.pista, chave, evento)
        return rx01_objetos.bloco(u, ind, cam)

    d = arq("ait")
    assert d[:7] == b"AIT 1.1"
    n = struct.unpack_from("<i", d, 0x14)[0] if len(d) >= 0x18 else 0
    if n <= 0:
        # AIT vazio (só o cabeçalho: NAT_TRAINING): pista sem rota de IA
        sys.exit("%s: AIT sem links (%s): pista sem rota da IA" % (a.pista, cfg["ait"]))
    links = []
    for k in range(n):
        o = 0x3c + k * 0x70
        links.append({
            "p": [round(x, 3) for x in struct.unpack_from("<3f", d, o)],
            "dir": [round(x, 4) for x in struct.unpack_from("<3f", d, o + 12)],
            "centro": [round(x, 3) for x in struct.unpack_from("<3f", d, o + 0x5c)],
            "largura": [round(x, 2) for x in struct.unpack_from("<2f", d, o + 0x68)],
            "prox": struct.unpack_from("<i", d, o + 0x28)[0],
            "largura_total": round(struct.unpack_from("<f", d, o + 0x24)[0], 2),
            "n": [round(x, 4) for x in struct.unpack_from("<3f", d, o + 0x18)],
            "bloco": struct.unpack_from("<i", d, o + 0x48)[0] != 0,
        })
        # carga do PreLoad pra IA (bloco extra +4 = +0x50; 0x32a990 copia,
        # 0x350460 lê no link do FIM do trecho): 1.0 nas 6 cristas da CL01,
        # 0 em todos do RX01. Só sai no JSON quando tem (> 0)
        if links[-1]["bloco"] and struct.unpack_from("<f", d, o + 0x50)[0] >= 0.0001:
            links[-1]["preload"] = round(struct.unpack_from("<f", d, o + 0x50)[0], 4)
    # ligações de cada link: +0x28 e +0x38, 4 de cada (-1 = nenhuma)
    lig = []
    for k in range(n):
        o = 0x3c + k * 0x70
        # ligação fora da lista (NAT_05 tem): ignora
        lig.append([x for x in struct.unpack_from("<4i", d, o + 0x28) + struct.unpack_from("<4i", d, o + 0x38) if 0 <= x < n])
    cpx = arq("cps").decode("latin1")
    circ = arq("circuito").decode("latin1")
    pega = lambda s, k: float(re.search(k + r'="([-\d.]+)"', s).group(1))
    talvez = lambda s, k, pad: float(re.search(k + r'="([-\d.]+)"', s).group(1)) if re.search(k + r'="([-\d.]+)"', s) else pad
    # checkpoints (cada <CP>: tipo, caixa, AILink {link, fração} e os NextCP).
    # Tipo 2..4 conta volta (0x4d50d0), o 1 é intermediário
    cps = []
    for atr, corpo in re.findall(r"<CP ([^>]*)>(.*?)</CP>", cpx, re.S):
        cps.append({
            "tipo": int(re.search(r'Type="(\d+)"', atr).group(1)),
            "pos": [pega(corpo, "X"), pega(corpo, "Y"), pega(corpo, "Z")],
            "row0": [float(x) for x in re.search(r'<Row0 X="([-\d.]+)" Y="([-\d.]+)" Z="([-\d.]+)"', corpo).groups()],
            "tamanho": [float(x) for x in re.search(r'<Size X="([-\d.]+)" Y="([-\d.]+)" Z="([-\d.]+)"', corpo).groups()],
            "link": int(pega(corpo, "mLinkIndex")), "fracao": pega(corpo, "mHitFraction"),
            "prox": [[int(c), int(l)] for c, l in re.findall(r'<NextCP mpCheckpoint="(-?\d+)" mLinkIndex="(-?\d+)"', corpo)],
        })
    i_volta = int(talvez(circ, "mLapCheckpoint", 0))
    # voltas e corredores do campeonato (14840; o 1º Amateur com o nível)
    voltas, corredores = cfg["voltas"] or 5, cfg["corredores"] or 8
    out = {
        "fonte": "%s (tools/rx01_corrida.py)" % evento,
        "voltas": voltas, "corredores": corredores,
        "evento": cfg["tipo"],          # tipo do evento (catchup da IA: CatchupDatabase)
        "links": links,
        # o da volta (mLapCheckpoint): o que o resto do código usava sozinho
        "checkpoint": {k: v for k, v in cps[i_volta].items() if k in ("pos", "row0", "tamanho", "link", "fracao")},
        "checkpoints": cps,
        "checkpoint_volta": i_volta,
        "primeiro_checkpoint": int(talvez(circ, "mFirstCheckpoint", i_volta)),
        "primeiro_link": int(pega(circ, "mFirstLink")),
        "comprimento": pega(circ, "mCircuitLength"),
        "largada_offset": pega(circ, "mStartingOffset"),
        "primeira_volta": pega(circ, "mFirstLapLength"),
    }
    if not 0 <= out["primeiro_link"] < n:
        # dado do jogo fora da lista (NAT_05 Bikes: mFirstLink 135 com 135
        # links): começa no link do checkpoint da volta. Como o jogo trata
        # isso não foi visto
        print("mFirstLink %d fora dos %d links: uso o do checkpoint da volta (%d)" % (
            out["primeiro_link"], n, cps[i_volta]["link"]))
        out["primeiro_link_jogo"] = out["primeiro_link"]
        out["primeiro_link"] = int(cps[i_volta]["link"])
    out["aberta"] = cfg["tipo"] == "P2P"          # P2P: largada -> chegada, sem volta
    out["rota"], out["largada_links"], out["rota_comp"] = rota(links, lig, out["primeiro_link"], out["comprimento"],
                                                               out["aberta"])
    if re.search(r"mSecondLapLength=", circ):
        out["segunda_volta"] = pega(circ, "mSecondLapLength")
        out["link_volta_ate_cp"] = pega(circ, "mLapLinkToCPLength")
    # grid: os cStartPosition do .bin do evento, pela posição (campo 43b8a9bf)
    ents = rx01_objetos.entidades(arq("entidades"))
    grid = [e for e in ents if e["classe"] == "cStartPosition"]
    grid.sort(key=lambda e: e["campos"]["43b8a9bf"])
    out["grid"] = [{"pos": [round(x, 3) for x in e["pos"]], "dir": [round(x, 4) for x in e["dir"]]} for e in grid]
    # reposição: as cInstantRespotBox (caixa centrada em pos, Z = dir na
    # horizontal, tamanho inteiro: em cima das arquibancadas e das cabanas) e
    # as seções Respotting/Logic do TrackSetup
    out["reposicao"] = {
        "caixas": [{"pos": [round(x, 3) for x in e["pos"]], "dir": [round(x, 4) for x in e["dir"]],
                    "tamanho": [round(x, 3) for x in e["tamanho"]]}
                   for e in ents if e["classe"] == "cInstantRespotBox"],
    }
    hs = [e for e in ents if e["classe"] == "cHoleshotBox"]
    if hs:              # Holeshot (só ATV e moto; o RX01 não tem): etapa 3c
        out["holeshot"] = {"pos": [round(x, 3) for x in hs[0]["pos"]], "dir": [round(x, 4) for x in hs[0]["dir"]],
                           "tamanho": [round(x, 3) for x in hs[0]["tamanho"]]}
    ts = arq("setup")
    ts = ts[:ts.find(b"</Root>")].decode("latin1")
    for sec in ("Respotting", "Logic", "Boundary", "RollingStart"):
        m = re.search(r"<%s ([^/>]*)/>" % sec, ts)
        if m:
            out["reposicao" if sec == "Respotting" else sec.lower()] = dict(
                out.get("reposicao", {}) if sec == "Respotting" else {},
                **{k: float(v) for k, v in re.findall(r'(\w+)="([-\d.]+)"', m.group(1))})
    # câmera de introdução: IntroCameras.XML diz os 2 caminhos e as
    # velocidades; CameraSpline.XML tem os nós
    ic = arq("IntroCameras.XML").decode("utf-8", errors="replace")
    sp = arq("CameraSpline.XML").decode("utf-8", errors="replace")
    grupos = {}
    for nome, corpo in re.findall(r'<cGroupEntity Name="(\w+)">(.*?)</cGroupEntity>', sp, re.S):
        grupos[nome] = [[float(x) for x in m] for m in re.findall(r'X="([-\d.]+)" Y="([-\d.]+)" Z="([-\d.]+)"', corpo)]
    sp_nome = re.search(r' SplineName="(\w+)"', ic)
    alvo_nome = re.search(r'LookAtSplineName="(\w+)"', ic)
    if sp_nome and alvo_nome and sp_nome.group(1) in grupos and alvo_nome.group(1) in grupos:
        out["intro"] = {
            "caminho": grupos[sp_nome.group(1)], "alvo": grupos[alvo_nome.group(1)],
            "vel": pega(ic, "SpeedOnSpline"), "vel_alvo": pega(ic, "SpeedOnLookAtSpline"),
        }
    else:
        print("sem câmera de introdução (IntroCameras.XML vazio ou sem os caminhos)")
    sai = os.path.join(rx01_objetos.pasta_dados(a.pista), "corrida.json")
    json.dump(out, open(sai, "w"), indent=1)
    print(n, "links,", len(cps), "checkpoints,", out["comprimento"], "m,", voltas, "voltas ->", sai)


if __name__ == "__main__":
    main()
