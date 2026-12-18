"""
gerar_buggies.py
=================
Gera os assets dos 12 buggies (ou dos 12 trucks, --classe truck) como o
jogo carrega na corrida: carroceria, peças da suspensão, freios, rodas e
pintura de fábrica. Também copia a física e o arquivo de pontos pra
data/vehicles: buggy = 15144+N (o 1º é a própria base), truck = o arquivo de
Setup/VehicleParams/Truck/TRUCK_NN.xml (o do TRUCK_03 é vazio: só a base).

Nada de adivinhar bloco pela posição: o jogo abre cada arquivo pelo caminho
e data/arquivos.tsv (re/indice_archive.py) diz em que bloco do unpacked cada
caminho está. Pra cada carro:
    Chassis   = DefaultConfig Chassis (data/vehicles.xml), ex. CHASSIS_Buggy_10
    Roda      = DefaultConfig Wheel, ex. TYRE_GENERIC_MEDIUM
    Peças     = grupo "High" do ComponentMap do carro (unpacked/xml/14881)
    Arquivo   = /Vehicles/<Buggy|Truck>/Models_4K/Chassis/<Chassis>/<Model>.pingu
                /Vehicles/<Buggy|Truck>/Models_4K/Wheel/<Roda>/<FrontWheel|RearWheel>.pingu
Se o arquivo 4K não tem bloco próprio (ficou cru dentro de um raw, ex. as
hastes do Renegade), usa o mesmo caminho no Models_5K (mesma malha).

Cada pasta ganha um pecas.json: Position do component map -> .obj. O
car.gd / suspension_visual.gd leem esse arquivo.

Uso (na pasta do projeto):
    python tools/gerar_buggies.py <unpacked> <texturas>
    python tools/gerar_buggies.py <unpacked> <texturas> --so 2,3
    python tools/gerar_buggies.py <unpacked> <texturas> --tabela   (só lista)
    python tools/gerar_buggies.py <unpacked> <texturas> --classe truck
    python tools/gerar_buggies.py <unpacked> <texturas> --classe atv --so 10
ATV (nov/2026): o mapa ATVCompMap_Generic junta ao Chassis a carenagem
(Fairing/<FAIRING_...>/Fairing.pingu), o escapamento (Exhaust/<modelo do
catálogo>/EXHAUST.pingu, ex. Exhaust_Level3a -> Exhaust_ATV_06) e o nerf bar
(NerfBar/<NERFBAR_...>/NERFBAR.pingu), todos no ponto Body; os 8 escapes e
8 nerf bars do catálogo vão em escapes/ e nerfbars/ (oficina). Física =
Setup/VehicleParams/AtV/ATV_NN.xml por cima do ATV.xml (data/vehicles/
atv_base.xml).
<texturas> é a pasta que o gob_tex2png.py gerou. Sem ela, procura uma pasta
"texturas" do lado da unpacked. Se a pasta não existe ou não tem .png, para
antes de mexer em qualquer coisa (o pingu2obj escreveria os .mtl sem
textura e o carro inteiro ficaria branco).
"""

import argparse
import shutil
import json
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pingu2obj  # noqa: E402
import volante  # noqa: E402

AQUI = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.dirname(AQUI)

# ordem da lista do jogo (FEOrder) e nome que aparece no menu do jogo
NOMES = ["Mosquito", "Inferno", "Trident", "Sphinx", "Bulldog", "Phantom",
         "Kraken V8", "McKenzies", "Viper", "Renegade", "Hurricane", "Storm"]
# trucks: nome do menu do jogo (text/15205_en.txt, TRUCK_NN)
NOMES_TRUCK = ["Buccaneer", "Shockwave", "Shinto", "Jericho", "Punisher", "Panther",
               "Herbst Truggy", "Herbst TT", "Hammerhead", "Fireball", "Goliath", "Chimera"]
# carro bônus (resgatado): carroceria completa no jogo (4K, 5K, menu,
# COMPOSITOR, pintura Truck_04_*) que nenhum veículo usa. A CHASSIS_Truck_04 é
# uma Chevrolet Silverado cabine dupla pre-runner (texturas preRunnerTruck_*,
# gravatinha da Chevrolet na preRunnerTruck_front): a carroceria original do
# Jericho ("Pre Runner"), que no vehicles.xml ficou com a CHASSIS_Truck_11.
# Física, peças de fábrica, mapa e decalques = os do Jericho (TRUCK_04);
# câmera = TruckCamSet_04, a do Jericho pelo número (ele usa a 11).
BONUS = {
    "truck": [{"n": 13, "base": "TRUCK_04", "chassis": "CHASSIS_Truck_04", "cams": "TruckCamSet_04",
               "nome": "Lazarus", "assets": "truck_bonus", "dados": "truck_bonus"}],
    # motos antigas (NOSSO, dez/2026, o Matheus escolheu): CHASSIS_Bike_01 e
    # 02 (nomes em crc no archive), motos inteiras que nenhum veículo usa:
    # plásticos, banco e escape na própria malha (so_chassi: sem carenagem e
    # sem a peça de escape). Pintura = as prontas soltas do Generic
    # (MXBikeFairing: vermelha 2 e azul 8, servem nas 2). Peças de fábrica e
    # física base: a 125 2 tempos (BIKE_01) e a 250 4 tempos (BIKE_03) do jogo;
    # a física de verdade delas é NOSSA (main.gd, stinger.xml e cyclone.xml)
    "bike": [{"n": 11, "base": "BIKE_01", "chassis": "#73f00a07", "cams": "BikeCamSet_Generic",
              "nome": "Stinger 125", "assets": "bike_bonus_01", "dados": "bike_bonus_01", "so_chassi": True,
              "pintura": "Vehicles/Bike/Textures/Generic/MXBikeFairing_256index.bog"},
             {"n": 12, "base": "BIKE_03", "chassis": "#eaf95bbd", "cams": "BikeCamSet_Generic",
              "nome": "Cyclone 250", "assets": "bike_bonus_02", "dados": "bike_bonus_02", "so_chassi": True,
              "pintura": "Vehicles/Bike/Textures/Generic/MXBikeFairing_256index_blue.bog"}],
}
# ATVs: nome do menu do jogo (text/15205_en.txt, ATV_NN)
NOMES_ATV = ["Nomad 250", "Misfit 250", "Warthog 350", "Hawk 350", "Ikon 450", "Baron 450",
             "Wickeedo 500", "Wildcat 650", "Scorpion 650", "Samurai 650"]
# motos: nome do menu do jogo (text/15205_en.txt, BIKE_NN, sem o "(PRO)" como os ATVs)
NOMES_BIKE = ["Racoon 125", "Seismo 250", "Trailhog 250", "Vandal 300", "RAW 450", "Woodski 450",
              "Raider 450", "Phoenix 650", "Avenger 650", "Guv'nor 650"]
CLASSES = {
    "buggy": {"id": "BUGGY", "pasta": "Buggy", "nomes": NOMES,
              "assets": lambda n: "buggy_%02d" % n, "dados": "buggy_%02d"},
    "truck": {"id": "TRUCK", "pasta": "Truck", "nomes": NOMES_TRUCK,
              "assets": lambda n: "truck_%02d" % n, "dados": "truck_%02d"},
    "atv": {"id": "ATV", "pasta": "AtV", "nomes": NOMES_ATV, "qtd": 10,
            "assets": lambda n: "atv_%02d" % n, "dados": "atv_%02d"},
    "bike": {"id": "BIKE", "pasta": "Bike", "cat": "Bike", "nomes": NOMES_BIKE, "qtd": 10,
             "assets": lambda n: "bike_%02d" % n, "dados": "bike_%02d"},
}
# o volante vem grudado na carroceria no jogo; o tools/volante.py acha as
# tiras dele e o pingu2obj separa num .obj próprio (melhoria do remake: ele
# gira com a direção). No Renegade dá o mesmo que a marcação manual
# (43,46-47,144[16-28],145-150).
LOD = "Models_4K"


def ler_arquivos():
    """caminho em minúsculas -> (fonte, comprimido)"""
    out = {}
    for ln in open(os.path.join(PROJ, "data", "arquivos.tsv"), encoding="utf-8"):
        if ln.startswith("#"):
            continue
        cam, _, _, cu, fonte = ln.rstrip("\n").split("\t")
        out[cam.lower()] = (fonte, cu == "c")
    return out


def bloco(arqs, caminho):
    """número do bloco do unpacked/other, ou None se não tem bloco próprio"""
    f = arqs.get(caminho.lower())
    if not f:
        return None
    m = re.match(r"other/(\d+)_bloco\.bin$", f[0])
    return int(m.group(1)) if m and f[1] else None


def config_xml(prefixo="BUGGY"):
    """chassis, roda, mapa e câmeras de cada veículo, do data/vehicles.xml"""
    s = open(os.path.join(PROJ, "data", "vehicles.xml"), encoding="latin-1").read()
    out = {}
    for m in re.finditer(r'<Vehicle Name="(%s_\d\d)".*?</Vehicle>' % prefixo, s, re.S):
        blk = m.group(0)
        out[m.group(1)] = {
            "chassis": re.search(r'DefaultConfig[^>]*Chassis="([^"]+)"', blk).group(1),
            "roda": re.search(r'DefaultConfig[^>]*Wheel="([^"]+)"', blk).group(1),
            "mapa": re.search(r'ComponentMap="([^"]+)"', blk).group(1),
            "cams": re.search(r'Cameras="([^"]+)"', blk).group(1),
            "luzes": (re.search(r'LightRigCategory="(\w+)"', blk) or re.search("()", "")).group(1).upper(),
            # ATV: carenagem, escapamento e nerf bar (componente do catálogo)
            "fairing": (re.search(r'DefaultConfig[^>]*Fairing="([^"]+)"', blk) or re.search("()", "")).group(1),
            "exhaust": (re.search(r'DefaultConfig[^>]*Exhaust="([^"]+)"', blk) or re.search("()", "")).group(1),
            "nerfbar": (re.search(r'DefaultConfig[^>]*NerfBar="([^"]+)"', blk) or re.search("()", "")).group(1),
        }
    return out


def modelo_catalogo(classe_xml, componente):
    """mInGameModelName de um componente do catálogo (data/componentes.xml,
    na seção da classe: ATV, Buggy...); None se não tem"""
    s = open(os.path.join(PROJ, "data", "componentes.xml"), encoding="latin-1").read()
    i = s.find("<%s>" % classe_xml)
    j = s.find("</%s>" % classe_xml, i)
    if i < 0:
        return None
    m = re.search(r'mComponentName="%s"[^>]*mInGameModelName="([^"]+)"' % re.escape(componente), s[i:j])
    return m.group(1) if m else None


def mapa_high(unpacked, nome):
    """[(ComponentType, Model, Position, Mirror)] do grupo High do mapa"""
    s = open(os.path.join(unpacked, "xml", "14881_ATVCompMap_Generic.xml"), encoding="latin-1").read()
    s = re.sub(r"<!--.*?-->", "", s, flags=re.S)
    i = s.index('"%s"' % nome)
    j = s.index("</VehicleSet", i)
    g = re.search(r'<Group Name="High">(.*?)</Group>', s[i:j], re.S).group(1)
    out = []
    for c in re.finditer(r"<Component ([^>]*)/>", g):
        at = dict(re.findall(r'(\w+)="([^"]*)"', c.group(1)))
        out.append((at.get("ComponentType"), at.get("Model"), at.get("Position"), at.get("Mirror") == "1"))
    return out


def mapear(unpacked, classe="buggy"):
    arqs = ler_arquivos()
    k = CLASSES[classe]
    cfg = config_xml(k["id"])
    lista = [dict(cfg["%s_%02d" % (k["id"], n)], n=n, id="%s_%02d" % (k["id"], n), nome=k["nomes"][n - 1],
                  assets=k["assets"](n), dados=k["dados"] % n) for n in range(1, k.get("qtd", 12) + 1)]
    for b in BONUS.get(classe, []):
        lista.append(dict(cfg[b["base"]], n=b["n"], id=b["base"], nome=b["nome"], assets=b["assets"],
                          dados=b["dados"], chassis=b["chassis"], cams=b["cams"], bonus=True,
                          **{x: b[x] for x in ("so_chassi", "pintura") if x in b}))
    carros = []
    for c in lista:
        vid = c["id"]
        c.update(pecas={}, rodas={}, faltando=[])
        base = "Vehicles/%s/%s/Chassis/%s/" % (k["pasta"], LOD, c["chassis"])
        c["pontos"] = bloco(arqs, base + "Body.pts")
        for tipo, model, pos, _ in mapa_high(unpacked, c["mapa"]):
            if tipo == "Chassis":
                b = bloco(arqs, base + model + ".pingu")
                if b is None:
                    b = bloco(arqs, base.replace(LOD, "Models_5K") + model + ".pingu")
                if b is None:
                    c["faltando"].append(model)
                    continue
                # 2 modelos na mesma posição (Axle e Rear_Arm no RearAxle dos trucks)
                c["pecas"][pos if pos not in c["pecas"] else pos + "/" + model] = b
            elif tipo == "Wheel":
                b = bloco(arqs, "Vehicles/%s/%s/Wheel/%s/%s.pingu" % (k["pasta"], LOD, c["roda"], model))
                if b is None:
                    c["faltando"].append(model)
                    continue
                c["rodas"][model] = b
                c.setdefault("posicoes_roda", []).append(pos)
            elif tipo == "Bumper":
                # para-choque comprado (Models_4K/Bumper/<peça>/FrontBumper) vai
                # no ponto BUMPER do Body.pts; o RallyCompMap (Storm, Chimera) não tem
                c["parachoque"] = pos
            elif tipo == "Lighting":
                c["ponto_luzes"] = pos           # LIGHTRIG (barra de luz do teto)
            elif tipo == "HandGuard":
                c["ponto_protetor_mao"] = pos    # moto: Handlebar (gira com o guidão)
            elif tipo == "SkidPlate":
                c["ponto_protetor_carter"] = pos # moto: Body
            elif tipo in ("Fairing", "Exhaust", "Nerfbar"):
                if c.get("so_chassi"):
                    continue                     # moto antiga: tudo na malha do quadro
                # ATV: peça escolhida na DefaultConfig, modelo pelo catálogo
                comp = c.get({"Fairing": "fairing", "Exhaust": "exhaust", "Nerfbar": "nerfbar"}[tipo], "")
                mod = modelo_catalogo(k.get("cat", k["id"]), comp) or comp
                if not mod or mod == "NOT_INSTALLED":
                    continue
                pasta = {"Fairing": "Fairing", "Exhaust": "Exhaust", "Nerfbar": "NerfBar"}[tipo]
                b = bloco(arqs, "Vehicles/%s/%s/%s/%s/%s.pingu" % (k["pasta"], LOD, pasta, mod, model))
                if b is None:
                    c["faltando"].append("%s/%s" % (mod, model))
                    continue
                c["pecas"][pos + "/" + tipo] = b
        # física: o arquivo do jogo pelo caminho (vazio = só a base)
        c["fisica"] = arqs.get(("Setup/VehicleParams/%s/%s.xml" % (k["pasta"], vid)).lower(), (None,))[0]
        carros.append(c)
    return carros


def _ler_fonte(unpacked, fonte):
    """bytes de uma fonte do arquivos.tsv: "xml/N_root.xml" ou "raw/x.bin+off"
    (as cruas pequenas, como o TRUCK_03.xml vazio, vão até o fim do XML)"""
    arq, _, off = fonte.partition("+")
    d = open(os.path.join(unpacked, arq), "rb").read()[int(off or 0):]
    if arq.startswith("raw/"):
        d = d[:d.index(b"/>") + 2] + b"\n" if d.lstrip().startswith(b"<Root") and b"/>" in d[:64] else d
    return d


def copiar(dados, dst):
    """grava só se mudou (não mexe na data do arquivo à toa)"""
    if os.path.exists(dst) and open(dst, "rb").read() == dados:
        return
    open(dst, "wb").write(dados)


# pneus compráveis (catálogo de peças, xml 14882 -> data/componentes.xml):
# cada um é uma roda inteira por tamanho, na pasta TYRE_<modelo>_<tamanho>
# (o nome só existe como #crc no archive). De fábrica (DIRT_BUDGET) o jogo
# carrega a TYRE_GENERIC_<tamanho> (conferido na RAM: bulldog, inferno,
# phantom e storm; e a textura TYRE dela, sem cravos, no andando_em_linha_reta).
# A TYRE_DIRT_BUDGET (com cravos, a da tela de seleção) entra também: o carro
# de fábrica usa ela como melhoria NOSSA (pedido do Matheus, nov/2026).
def catalogo_pneus(unpacked, classe):
    """{componente: modelo da corrida} dos pneus da classe (Buggy, Truck,
    AtV: no XML a classe é "ATV", por isso sem diferenciar maiúscula)"""
    import xml.etree.ElementTree as ET
    raiz = ET.parse(os.path.join(unpacked, "xml", "14882_root.xml")).getroot()
    c = next((e for e in raiz if e.tag.lower() == classe.lower()), None)
    t = c.find("Tire") if c is not None else None
    return {e.get("mComponentName"): e.get("mInGameModelName") for e in (t if t is not None else [])}


def pneus_da_roda(arqs, unpacked, pasta, roda):
    """{componente: {FrontWheel: bloco, RearWheel: bloco}} no tamanho da roda"""
    import zlib
    tam = "RALLY" if roda.lower() == "wheel_rally" else roda.upper().replace("TYRE_GENERIC_", "")
    out = {}
    for comp, modelo in catalogo_pneus(unpacked, pasta).items():
        h = "%08x" % (zlib.crc32(("%s_%s" % (modelo, tam)).lower().encode()) ^ 0xFFFFFFFF)
        r = {}
        for lado in ("FrontWheel", "RearWheel"):
            # buggy / truck: TYRE_<modelo>_<tamanho>, pasta só com o #crc. ATV:
            # o modelo já é a pasta inteira (TYRE_DIRT_BUDGET_ATV, com nome no
            # archive; a roda de fábrica é a Wheel_Generic, um tamanho só)
            b = bloco(arqs, "Vehicles/%s/%s/Wheel/%s/%s.pingu" % (pasta, LOD, modelo, lado))
            if b is None:
                b = bloco(arqs, "Vehicles/%s/%s/Wheel/#%s/%s.pingu" % (pasta, LOD, h, lado))
            if b is not None:
                r[lado] = b
        if len(r) == 2:
            out[comp] = r
    return out


# aros compráveis (catálogo, Alloy): no jogo é só a textura do material ALLOY
# das rodas, trocada pela IG_<mInGameModelName> do aro. Buggy e truck: WHEEL_01..07
# -> IG_WHEEL_HEAVYCLASS_0N (a ALLOY de fábrica é igual pixel a pixel à 01). ATV:
# WHEEL_Douglas_Alloy_0N e os ITP (a ALLOY do modelo, 5 furos, nem carrega: na
# RAM da largada da CL01 estão a Douglas_Alloy_04 dos rivais de fábrica e a
# ITP_C-Series_Cast do Matheus, nov/2026). Copia as da classe pra rodas/.
def aros(unpacked, texturas, pasta, rodas_dir):
    """{componente: png em rodas_dir} dos aros da classe"""
    import glob
    import shutil
    import zlib
    import xml.etree.ElementTree as ET
    raiz = ET.parse(os.path.join(unpacked, "xml", "14882_root.xml")).getroot()
    c = next((e for e in raiz if e.tag.lower() == pasta.lower()), None)      # "ATV" x pasta "AtV"
    al = c.find("Alloy") if c is not None else None
    arqs = ler_arquivos()
    out = {}
    lista = [(e.get("mComponentName"), e.get("mInGameModelName")) for e in (al if al is not None else [])]
    # NOSSO: a IG_WHEEL_HEAVYCLASS_08 está pronta no archive (buggy e truck)
    # mas o catálogo não lista; entra como aro extra (o Matheus pediu). No ATV
    # não existe (o laço pula)
    lista.append(("WHEEL_08", "Wheel_Heavyclass_08"))
    for comp, modelo in lista:
        pasta_tex = "Vehicles/%s/Textures/Wheel" % pasta
        nome = "IG_%s.bog" % modelo
        f = arqs.get(("%s/%s" % (pasta_tex, nome)).lower())
        if not f:
            # nome só como #crc32(minúsculo) ^ 0xFFFFFFFF, sem o bit 0 (a flag
            # de comprimido do índice): IG_WHEEL_ITP_C-Series_Cast = #2b901fea
            h = (zlib.crc32(nome.lower().encode()) ^ 0xFFFFFFFF) & ~1
            for b in (h, h | 1):
                f = arqs.get(("%s/#%08x" % (pasta_tex, b)).lower())
                if f:
                    break
        if not f:
            continue
        base = os.path.splitext(os.path.basename(f[0]))[0]          # 22398_IG_WHEEL_HEAVYCLASS_01
        achou = glob.glob(os.path.join(texturas, "**", base + ".png"), recursive=True)
        if not achou:
            print("[!] aro %s: sem %s.png nas texturas" % (comp, base))
            continue
        os.makedirs(rodas_dir, exist_ok=True)
        shutil.copyfile(achou[0], os.path.join(rodas_dir, base + ".png"))
        out[comp] = base + ".png"
    return out


def _classe_cat(raiz, pasta):
    """seção da classe no catálogo (14882_root.xml): a tag é ATV e a pasta
    AtV (até dez/2026 o find(pasta) não achava e o ATV ficava sem peças)"""
    for c in raiz:
        if c.tag.lower() == pasta.lower():
            return c
    return None


def nomes_sem_pfn(bloco_):
    """lista de texturas de um modelo cujo .pfn não tem bloco próprio no
    archive (protetor de mão 01 e 02 da moto): o pingu2obj pegava a do bloco
    raw anterior (a carenagem da Guv'nor, que começa com "white", a pintura).
    Só com UMA textura na pasta do modelo (não dá pra saber a ordem de mais):
    [ela, GEN_Dirt_Mud] como o .pfn do 03 ("HANDGUARD\nGEN_Dirt_Mud").
    None = o pingu2obj acha sozinho"""
    linhas = [ln.rstrip("\n").split("\t") for ln in open(os.path.join(PROJ, "data", "arquivos.tsv"), encoding="utf-8")
              if not ln.startswith("#")]
    cam = next((c[0] for c in linhas if len(c) >= 5 and c[4] == "other/%d_bloco.bin" % bloco_), None)
    if cam is None:
        return None
    pasta = cam.rsplit("/", 1)[0] + "/"
    pfn = next((c for c in linhas if c[0].lower() == cam.lower()[:-len(".pingu")] + ".pfn"), None)
    if pfn is None or pfn[4]:
        return None
    bogs = [c[0][len(pasta):-len(".bog")] for c in linhas if c[0].startswith(pasta) and c[0].endswith(".bog")
            and "/" not in c[0][len(pasta):]]
    return [bogs[0], "GEN_Dirt_Mud"] if len(bogs) == 1 else None


def modelos_catalogo(arqs, unpacked, pasta, slot, sub, arquivo):
    """{componente: bloco} de um slot do catálogo da classe (sem o
    NOT_INSTALLED): /Vehicles/<classe>/Models_4K/<sub>/<mInGameModelName>/
    <arquivo>.pingu (o bloco() não liga pra maiúscula)"""
    import xml.etree.ElementTree as ET
    raiz = ET.parse(os.path.join(unpacked, "xml", "14882_root.xml")).getroot()
    c = _classe_cat(raiz, pasta)
    sl = c.find(slot) if c is not None else None
    out = {}
    for e in (sl if sl is not None else []):
        comp, modelo = e.get("mComponentName"), e.get("mInGameModelName")
        if comp == "NOT_INSTALLED":
            continue
        b = bloco(arqs, "Vehicles/%s/%s/%s/%s/%s.pingu" % (pasta, LOD, sub, modelo, arquivo))
        if b is not None:
            out[comp] = b
    return out


# para-choques compráveis (catálogo, Bumper: BUMPER_0N_HEAVYCLASS_LARGE, só
# visual, mIsPhysical="false"): /Vehicles/<classe>/Models_4K/Bumper/<modelo>/
# FrontBumper.pingu, já no frame do ponto BUMPER (matriz identidade no .pts).
# ATV: BUMPER_ATV_ACMOD/DGMOD_01..04 no ponto Body (cCompPlace_Body)
def parachoques(arqs, unpacked, pasta):
    return modelos_catalogo(arqs, unpacked, pasta, "Bumper", "Bumper", "FrontBumper")


# barras de luz compráveis (catálogo, Lighting: LIGHTRIG_0N_HEAVYCLASS_<LARGE|
# SMALL>, só visual): o tamanho vem do carro (vehicles.xml LightRigCategory),
# /Vehicles/<classe>/Models_4K/Lighting/<modelo>/LIGHTING.pingu no ponto
# LIGHTRIG. ATV: LIGHTRIG_ATV_01..03, sem tamanho, no ponto Body
def luzes(arqs, unpacked, pasta):
    return modelos_catalogo(arqs, unpacked, pasta, "Lighting", "Lighting", "LIGHTING")


# ATV: escapamento (o modelo segue a peça comprada: Exhaust_Level3a ->
# Exhaust_ATV_06) e nerf bar (NERFBAR_ATV_NEW_01..08, só visual), no Body
def escapes(arqs, unpacked, pasta):
    return modelos_catalogo(arqs, unpacked, pasta, "Exhaust", "Exhaust", "EXHAUST")


def nerfbars(arqs, unpacked, pasta):
    return modelos_catalogo(arqs, unpacked, pasta, "Nerfbar", "NerfBar", "NERFBAR")


# moto: protetor de mão (HandGuard, no Handlebar: gira com o guidão) e de
# cárter (SkidPlate, no Body), da loja do jogo (catálogo, 750 cada), só
# visuais. Os modelos já vêm no frame do modelo (como o HANDLEBARS)
def protetores_mao(arqs, unpacked, pasta):
    return modelos_catalogo(arqs, unpacked, pasta, "HandGuard", "HandGuard", "HANDGUARD")


def protetores_carter(arqs, unpacked, pasta):
    return modelos_catalogo(arqs, unpacked, pasta, "SkidPlate", "SkidPlate", "SKIDPLATE")


# ATV (NOSSO, oficina "Chassi"): os chassis do catálogo CHASSIS_ATV_01..08
# (os 10 ATVs só usam o 01, 2 tempos, e o 02, 4 tempos; 03 a 08 ficaram sem
# dono). As peças do quadro pelo mapa (como o mapear) e o Body.pts cru. Os
# CHASSIS_AI_* e o Mid já têm escape e nerf bar na malha: ficam de fora
def chassis_atv(arqs, unpacked, pasta, mapa):
    """{chassis: {"pecas": {posição: bloco}, "pontos": bloco}}"""
    import xml.etree.ElementTree as ET
    raiz = ET.parse(os.path.join(unpacked, "xml", "14882_root.xml")).getroot()
    c = _classe_cat(raiz, pasta)
    sl = c.find("Chassis") if c is not None else None
    out = {}
    for e in (sl if sl is not None else []):
        ch = e.get("mInGameModelName")
        if not re.match(r"CHASSIS_ATV_\d\d$", ch):
            continue
        base = "Vehicles/%s/%s/Chassis/%s/" % (pasta, LOD, ch)
        pts = bloco(arqs, base + "Body.pts")
        pecas = {}
        for tipo, model, pos, _ in mapa_high(unpacked, mapa):
            if tipo != "Chassis":
                continue
            b = bloco(arqs, base + model + ".pingu")
            if b is not None:
                pecas[pos if pos not in pecas else pos + "/" + model] = b
        if pts is not None and "Body" in pecas:
            out[ch] = {"pecas": pecas, "pontos": pts}
    return out


def pingu(unpacked, tex, bloco_, out, split=(), nomes=None):
    cmd = [sys.executable, os.path.join(AQUI, "pingu2obj.py"),
           os.path.join(unpacked, "other", "%d_bloco.bin" % bloco_),
           "--out", out, "--tex", tex, "--copy-tex"]
    for s in split:
        cmd += ["--split", s]
    if nomes:
        cmd += ["--nomes", ",".join(nomes)]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        print(r.stdout, r.stderr)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("unpacked")
    ap.add_argument("texturas", nargs="?")
    ap.add_argument("--assets", default=os.path.join(PROJ, "assets", "carros"))
    ap.add_argument("--so", help="só esses carros (ex: 2,3; 13 = o bônus dos trucks)")
    ap.add_argument("--tabela", action="store_true", help="só mostra os blocos")
    ap.add_argument("--classe", default="buggy", choices=sorted(CLASSES))
    a = ap.parse_args()
    if not a.texturas:
        a.texturas = os.path.join(os.path.dirname(os.path.abspath(a.unpacked)), "texturas")
    pngs = [f for f in os.listdir(a.texturas) if f.endswith(".png")] if os.path.isdir(a.texturas) else []
    if len(pngs) < 100 and not a.tabela:
        sys.exit(f"[!] pasta de texturas não achada ou quase vazia ({len(pngs)} .png): {a.texturas}\n"
                 "    é a que o gob_tex2png.py gera (uns 6 min):\n"
                 "    python tools/gob_tex2png.py <unpacked>/gob --out <pasta>/texturas\n"
                 "    nada foi mexido nos assets.")
    print(f"[+] texturas: {a.texturas} ({len(pngs)} .png)")

    k = CLASSES[a.classe]
    carros = mapear(a.unpacked, a.classe)
    so = {int(x) for x in a.so.split(",")} if a.so else None
    for c in carros:
        print("%2d %-10s %-17s %-15s corpo %s pontos %s rodas %s peças %d%s" % (
            c["n"], c["nome"], c["chassis"], c["mapa"], c["pecas"].get("Body"), c["pontos"],
            "/".join(str(c["rodas"].get(k)) for k in ("FrontWheel", "RearWheel")),
            len(c["pecas"]) - 1, ("  faltando: " + ", ".join(c["faltando"])) if c["faltando"] else ""))
    if a.tabela:
        return

    rodas_dir = os.path.join(a.assets, "rodas")
    feitas = set()
    lista_aros = aros(a.unpacked, a.texturas, CLASSES[a.classe]["pasta"], rodas_dir)
    # para-choques da classe: uma pasta só pra todos os carros (como as rodas)
    pc_dir = os.path.join(a.assets, "parachoques")
    lista_pc = parachoques(ler_arquivos(), a.unpacked, CLASSES[a.classe]["pasta"])
    if lista_pc:
        os.makedirs(pc_dir, exist_ok=True)
        for b in lista_pc.values():
            pingu(a.unpacked, a.texturas, b, pc_dir)
    lz_dir = os.path.join(a.assets, "luzes")
    lista_lz = luzes(ler_arquivos(), a.unpacked, CLASSES[a.classe]["pasta"])
    if lista_lz:
        os.makedirs(lz_dir, exist_ok=True)
        for b in lista_lz.values():
            pingu(a.unpacked, a.texturas, b, lz_dir)
    # ATV: escapamentos e nerf bars do catálogo (pastas da frota, como as rodas)
    lista_esc = escapes(ler_arquivos(), a.unpacked, CLASSES[a.classe]["pasta"])
    lista_nb = nerfbars(ler_arquivos(), a.unpacked, CLASSES[a.classe]["pasta"])
    # moto: protetores de mão e de cárter do catálogo
    lista_pm = protetores_mao(ler_arquivos(), a.unpacked, CLASSES[a.classe]["pasta"])
    lista_pca = protetores_carter(ler_arquivos(), a.unpacked, CLASSES[a.classe]["pasta"])
    for d, lista in (("escapes", lista_esc), ("nerfbars", lista_nb), ("protetores_mao", lista_pm),
                     ("protetores_carter", lista_pca)):
        if lista:
            os.makedirs(os.path.join(a.assets, d), exist_ok=True)
            for b in lista.values():
                pingu(a.unpacked, a.texturas, b, os.path.join(a.assets, d), nomes=nomes_sem_pfn(b))
    # ATV: os 8 chassis (oficina "Chassi", NOSSO) numa pasta da frota
    lista_ch = chassis_atv(ler_arquivos(), a.unpacked, CLASSES[a.classe]["pasta"], carros[0]["mapa"]) \
        if a.classe == "atv" else {}
    ch_dir = os.path.join(a.assets, "chassis_atv")
    if lista_ch:
        os.makedirs(ch_dir, exist_ok=True)
        for ch in lista_ch.values():
            for b in ch["pecas"].values():
                pingu(a.unpacked, a.texturas, b, ch_dir)
            with open(os.path.join(a.unpacked, "other", "%d_bloco.bin" % ch["pontos"]), "rb") as f, \
                    open(os.path.join(ch_dir, "%d_pontos.bin" % ch["pontos"]), "wb") as g:
                g.write(f.read())
    falhas_pintura = []
    dados = os.path.join(PROJ, "data", "vehicles")
    for c in carros:
        if so and c["n"] not in so:
            continue
        n = c["n"]
        out = os.path.join(a.assets, c["assets"])
        os.makedirs(out, exist_ok=True)
        vol = None
        corpo = os.path.join(a.unpacked, "other", "%d_bloco.bin" % c["pecas"]["Body"])
        pts = volante.pontos(os.path.join(a.unpacked, "other", "%d_bloco.bin" % c["pontos"]))
        if "ARSE" in pts:
            strips = pingu2obj.parse(open(corpo, "rb").read())
            vol = volante.achar(strips, pts["ARSE"])
        for pos, b in c["pecas"].items():
            split = ()
            if pos == "Body" and vol:
                split = (volante.split_spec(strips, vol["pedacos"]),)
            pingu(a.unpacked, a.texturas, b, out, split)
        for b in c["rodas"].values():
            if b not in feitas:
                pingu(a.unpacked, a.texturas, b, rodas_dir)
                feitas.add(b)
        # pneus compráveis no tamanho da roda deste carro (oficina, Upgrade)
        pneus = pneus_da_roda(ler_arquivos(), a.unpacked, CLASSES[a.classe]["pasta"], c["roda"])
        for r in pneus.values():
            for b in r.values():
                if b not in feitas:
                    pingu(a.unpacked, a.texturas, b, rodas_dir)
                    feitas.add(b)
        if c.get("pintura"):
            # moto antiga: a pintura pronta do jogo (sem camadas), pelo arquivos.tsv
            png = None
            for ln in open(os.path.join(PROJ, "data", "arquivos.tsv"), encoding="utf-8"):
                col = ln.rstrip("\n").split("\t")
                if col[0] == c["pintura"] and len(col) >= 5:
                    png = os.path.join(a.texturas, os.path.splitext(os.path.basename(col[4]))[0] + ".png")
            if png and os.path.isfile(png):
                shutil.copyfile(png, os.path.join(out, "pintura.png"))
            else:
                falhas_pintura.append(c["nome"])
            r = subprocess.CompletedProcess([], 0)
        else:
            r = subprocess.run([sys.executable, os.path.join(AQUI, "gerar_pintura.py"),
                                a.unpacked, c["id"], out, "--chassis", c["chassis"]])
        if r.returncode != 0:
            # sem pintura.png o carro fica todo branco (textura "white"); até
            # nov/2026 a falha passava calada (Fireball sem pintura)
            falhas_pintura.append(c["nome"])
            print("[!] %s: gerar_pintura falhou, o carro vai ficar BRANCO" % c["nome"])
        pos_rodas = c.get("posicoes_roda", [])
        info = {
            "carro": c["nome"], "id": c["id"], "chassis": c["chassis"], "mapa": c["mapa"], "cams": c["cams"],
            "roda": c["roda"], "lod": LOD,
            "pecas": {pos: "%d_bloco.obj" % b for pos, b in c["pecas"].items()},
            "rodas": {k: "../rodas/%d_bloco.obj" % b for k, b in c["rodas"].items()},
            "pneus": {p: {k: "../rodas/%d_bloco.obj" % b for k, b in r.items()} for p, r in pneus.items()},
            "aros": {k: "../rodas/" + v for k, v in lista_aros.items()},
            "parachoques": {k: "../parachoques/%d_bloco.obj" % b for k, b in lista_pc.items()} if c.get("parachoque") else {},
            "ponto_parachoque": c.get("parachoque", ""),
            # barras de luz do tamanho do carro (LightRigCategory)
            # (as do ATV não têm tamanho: todas)
            "luzes": {k: "../luzes/%d_bloco.obj" % b for k, b in lista_lz.items()
                      if not k.endswith(("_LARGE", "_SMALL")) or (c.get("luzes") and k.endswith("_" + c["luzes"]))}
                     if c.get("ponto_luzes") else {},
            "ponto_luzes": c.get("ponto_luzes", ""),
            # ATV: o modelo do escape segue a peça Exhaust, o nerf bar a Nerfbar
            "escapes": {k: "../escapes/%d_bloco.obj" % b for k, b in lista_esc.items()}
                       if "Body/Exhaust" in c["pecas"] else {},
            "nerfbars": {k: "../nerfbars/%d_bloco.obj" % b for k, b in lista_nb.items()}
                        if "Body/Nerfbar" in c["pecas"] else {},
            # moto: protetores de mão (no guidão) e de cárter (no corpo)
            "protetores_mao": {k: "../protetores_mao/%d_bloco.obj" % b for k, b in lista_pm.items()}
                              if c.get("ponto_protetor_mao") else {},
            "ponto_protetor_mao": c.get("ponto_protetor_mao", ""),
            "protetores_carter": {k: "../protetores_carter/%d_bloco.obj" % b for k, b in lista_pca.items()}
                                 if c.get("ponto_protetor_carter") else {},
            "ponto_protetor_carter": c.get("ponto_protetor_carter", ""),
            # ATV (NOSSO): peças do quadro e pontos de cada chassi do catálogo
            "chassis_atv": {ch: {"pecas": {pos: "../chassis_atv/%d_bloco.obj" % b for pos, b in v["pecas"].items()},
                             "pontos": "../chassis_atv/%d_pontos.bin" % v["pontos"]}
                        for ch, v in lista_ch.items()},
            # RallyCompMap põe a roda em FrontLeftWheel (sem balança no meio).
            # Pela da frente: o ATV tem FrontLeftFrameWheel (balança, 0x220f08)
            # e RearLeftWheel (a de trás já é a do rally sem canto)
            "rally": any(p.startswith("Front") and p.endswith("Wheel") and "Frame" not in p for p in pos_rodas),
            "estepe": [p for p in pos_rodas if p.startswith("SpareWheel")],
            "cor_vertice": pingu2obj.COR_VERSAO,
        }
        if vol:
            info["volante"] = {"centro": [round(v, 4) for v in vol["centro"]],
                               "eixo": [round(v, 4) for v in vol["eixo"]],
                               "raio": round(vol["raio"], 4)}
        json.dump(info, open(os.path.join(out, "pecas.json"), "w"), indent=1)
        # física e pontos (dados pequenos, ficam no git). O XML vai com fim de
        # linha LF, igual ao git, senão no Windows aparece como modificado
        if a.classe == "buggy":
            xml = open(os.path.join(a.unpacked, "xml", "%d_root.xml" % (15144 + n)), "rb").read()
        else:
            xml = _ler_fonte(a.unpacked, c["fisica"])
        copiar(xml.replace(b"\r\n", b"\n"), os.path.join(dados, c["dados"] + ".xml"))
        pts = open(os.path.join(a.unpacked, "other", "%d_bloco.bin" % c["pontos"]), "rb").read()
        copiar(pts, os.path.join(dados, c["dados"] + "_points.bin"))
        print("[+] %s em %s" % (c["nome"], out))
    # a base da classe (o jogo carrega ela e o do veículo por cima): ATV.xml, BIKE.xml
    base = {"atv": ("setup/vehicleparams/atv/atv.xml", "atv_base.xml"),
            "bike": ("setup/vehicleparams/bike/bike.xml", "bike_base.xml")}.get(a.classe)
    if base:
        f = ler_arquivos().get(base[0])
        if f:
            copiar(_ler_fonte(a.unpacked, f[0]).replace(b"\r\n", b"\n"), os.path.join(dados, base[1]))
    # catálogo de peças do jogo (pneus, aros...): o Godot lista os pneus por ele
    copiar(open(os.path.join(a.unpacked, "xml", "14882_root.xml"), "rb").read().replace(b"\r\n", b"\n"),
           os.path.join(PROJ, "data", "componentes.xml"))
    # redes das janelas e treliça do Trident: alfa do jogo de volta (o
    # gob_tex2png salva sem alfa)
    subprocess.run([sys.executable, os.path.join(AQUI, "alfa_texturas.py"), a.unpacked])
    if falhas_pintura:
        print("[!] SEM PINTURA (vão ficar brancos): " + ", ".join(falhas_pintura))
    print("Abra o projeto no Godot uma vez pra ele importar os .obj novos.")


if __name__ == "__main__":
    main()
