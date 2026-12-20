"""
fex_jogo.py
===========
Telas do menu do jogo (.fex do UI_PS2) pro Godot. A tela de
resultados da corrida (cSRResultsPage: LAYER_RESULTS do PostRace.fex), a
pausa (LAYER_PAUSE_MENU do NewPause.fex) e a Race again (LAYER_FINISHED_RACE
do PostRace.fex), com o que elas puxam: LAYER_FAKE_HISTORY (título),
LAYER_SELECTOR (a fileira de opções) e LAYER_IG_BUTTON_BAR (barra de baixo)
do Common.fex e LAYER_PAUSE_BACKGROUND (fundo) do NewPause.fex.

Formato .fex (binário, little endian): 00 00 03 00 e um bloco raiz. Bloco =
f0 0d ab cd, tamanho (bytes depois dele), tipo (hash) e depois, até o fim,
blocos filhos ou pares (chave, valor). Hash = CRC32 sem o xor final do nome
("mRect", "X"...; os nomes estão no exe). Valor: 4 bytes (int ou float), ou
string (tamanho + bytes + 0 + 0xcd até múltiplo de 4; com tamanho múltiplo
de 4 não tem o 0), ou um bloco. 0xbadcadde marca fim de lista.

Blocos (nov/2026, conferidos com a RAM do placar_final.p2s):
  Ingame.fpj: Font0 FE_FontSmall, Font1 FE_FontMedium, Font2 FE_FontLarge.
  PostRace.fex = other/16698, Common.fex = other/16690 (os nomes do
  archive são hash), NewPause.fex = other/16696.

Front-end (dez/2026; mapa no engenharia_reversa, "Front-end"): Frontend.fpj
  lista Single, Common, Main, NetLogin, Memcard, Online, Garage, SplitScr e
  Options .fex; no archive: Common = other/16589, Garage 16590, Main 16591,
  MsgBox 16592, NetLogin 16594, Online 16595, Options 16596, Single 16597,
  SplitScr 16598. LAYER_FIXED do Common é a moldura de toda tela (fundo,
  título, seletor, caixa de info, dicas, barra); a camada de cada tela entra
  no ID_PER_SCREEN_CONTENT.

Saída:
    data/fex_resultados.json   camadas (árvore: quadros, sprites, textos)
    data/fex_frontend.json     camadas do front-end (Common, Main, Single)
    data/tire_surface_weather.xml  superfícies, tempo e nota dos pneus por pista (pré-corrida)
    assets/ui/<textura>.png + assets/ui/ui.json (caixas .bed, fonte grande,
    textos da tabela do jogo em en e pt)

Uso (na pasta do projeto):
    python tools/fex_jogo.py <unpacked>
"""

import json
import os
import struct
import sys
import zlib

AQUI = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.dirname(AQUI)
sys.path.insert(0, AQUI)
import hud_jogo  # noqa: E402
from gob_tex2png import convert  # noqa: E402

MAG = 0xCDAB0DF0
FIM = 0xBADCADDE
# nomes das chaves e classes usados nesses .fex (do exe)
NOMES = ['A', 'B', 'BoxName', 'Children', 'FileVersion', 'G', 'H', 'R', 'RX', 'RY', 'Rct', 'Root', 'Rot',
         'Shad', 'TexName', 'U0', 'U1', 'V0', 'V1', 'W', 'X', 'Y', '_DYN_CREATE_', '_DYN_HIERARCHY_',
         '_OBJECT_NAME_', 'cATVTextButton', 'cDOMenuSelector', 'cDOMovingSprite', 'cDOSelectorButton',
         'cDOSelectorSetting', 'cDOSprite', 'cDOString', 'cDOTransitionFrame', 'cDisplayLayer',
         'cDisplayObject', 'cDisplayReferenceLayer', 'mAlpha', 'mAspect', 'mChildList', 'mColour', 'mColour1',
         'mColour2', 'mColourBL', 'mColourBR', 'mColourTL', 'mColourTR', 'mDocument', 'mEndColour1',
         'mEndColour2', 'mEndXPos', 'mEndYPos', 'mFlags', 'mFont', 'mHotspotX', 'mHotspotY', 'mID',
         'mIncludeCopy', 'mJustify', 'mLayer', 'mLayerID', 'mLayers', 'mMoving', 'mpDSSprite', 'mpStringName',
         'mRect', 'mRotation', 'mScale', 'mScrollStyle', 'mSpacingMode', 'mStringNameInTable', 'mVelocityX',
         'mVelocityY', 'mVisible', 'mZedOffset', 'mType']
H = {zlib.crc32(n.encode()) ^ 0xFFFFFFFF: n for n in NOMES}

DOCS = {"PostRace": "other/16698_bloco.bin", "Common": "other/16690_bloco.bin",
        "NewPause": "other/16696_bloco.bin"}
CAMADAS = [("Common", "LAYER_FAKE_HISTORY"), ("NewPause", "LAYER_PAUSE_BACKGROUND"),
           ("PostRace", "LAYER_RESULTS"), ("Common", "LAYER_IG_BUTTON_BAR"),
           ("NewPause", "LAYER_PAUSE_MENU"), ("PostRace", "LAYER_FINISHED_RACE"), ("Common", "LAYER_SELECTOR"),
           ("NewPause", "LAYER_CONFIRM")]
TEXTURAS = {
    "4_bit_generics": ("UI_PS2/FrontEnd/Textures/fex_new/#657f9b86", "UI_PS2/FrontEnd/Textures/fex_new/#069922b6"),
    "FE_extras": ("UI_PS2/FrontEnd/Textures/fex_new/FE_extras.bog", "UI_PS2/FrontEnd/Textures/fex_new/FE_extras.bed"),
    "pause_bits": ("UI_PS2/InGame/Textures/pause_bits.bog", "UI_PS2/InGame/Textures/pause_bits.bed"),
    "new_buttons_4bit_en_GB": ("UI_PS2/FrontEnd/Textures/fex_new/new_buttons_4bit_en_GB.bog",
                               "UI_PS2/FrontEnd/Textures/fex_new/new_buttons_4bit_en_GB.bed"),
    "FONT_LARGE": ("Fonts/FE_FontLarge.bog", "Fonts/FE_FontLarge.bed"),
}
DOCS_FE = {"Common": "other/16589_bloco.bin", "Garage": "other/16590_bloco.bin",
           "Main": "other/16591_bloco.bin", "Single": "other/16597_bloco.bin",
           "Options": "other/16596_bloco.bin"}
CAMADAS_FE = [("Common", n) for n in ("LAYER_FIXED", "LAYER_BACKGROUND", "LAYER_MOVING_SPRITE_BGROUND",
                                      "LAYER_MOVING_SPRITE_FGROUND", "LAYER_HISTORY", "LAYER_SELECTOR",
                                      "LAYER_INFO_BOX", "LAYER_TIPS", "LAYER_BUTTON_DPAD", "LAYER_NET_ICON")] + \
    [("Main", "LAYER_PRESS_START"), ("Main", "LAYER_MAIN_MENU"), ("Single", "LAYER_SINGLE_PLAYER"),
     ("Single", "LAYER_SINGLE_EVENTS"), ("Single", "LAYER_PRE_RACE"), ("Options", "LAYER_OPTIONS"),
     # Garagem (o exe carrega "Frontend\\Garage.fex" em 0x1190e0): a de entrada
     # (cGarageMainState), a do veículo (cVehicleMainState, com as 3 barras), a
     # do piloto (cRiderMainState) e a de trocar de veículo (cChangeVehicleState,
     # com custo, créditos e o cadeado)
     ("Garage", "LAYER_GARAGE_MAIN"), ("Garage", "LAYER_VEHICLE_MAIN"),
     ("Garage", "LAYER_RIDER_MAIN"), ("Garage", "LAYER_CHANGE_VEHICLE"),
     # as telas de dentro: Upgrade, Tune & Setup, Paint Shop e Logos (veículo e piloto)
     ("Garage", "LAYER_UPGRADE_VEHICLE"), ("Garage", "LAYER_TUNE_VEHICLE"),
     ("Garage", "LAYER_PAINT_VEHICLE"), ("Garage", "LAYER_LOGOS_VEHICLE"),
     ("Garage", "LAYER_PAINT_RIDER"), ("Garage", "LAYER_LOGOS_RIDER")]
# nomes dos ID_/LAYER_/REF_ que o .fex só traz em hash (do exe)
FE_TEXTURAS = {
    "BG_TEMP2": ("UI_PS2/FrontEnd/Textures/fex_new/BG_TEMP2.bog", None),
    # cadeado do Trocar de Veículo (ID_STATUS_SPRITE_SMALL / ID_LOCK_SPRITE: caixa "locked")
    "shop_locks": ("UI_PS2/FrontEnd/Textures/fex_new/shop_locks.bog",
                   "UI_PS2/FrontEnd/Textures/fex_new/shop_locks.bed"),
    "atv4_SplashScr": ("UI_PS2/FrontEnd/Textures/fex_new/atv4_SplashScr.bog", None),
    "new_selector": ("UI_PS2/FrontEnd/Textures/fex_new/new_selector.bog", None),
    "tire_icons": ("UI_PS2/FrontEnd/Textures/fex_new/tire_icons.bog", "UI_PS2/FrontEnd/Textures/fex_new/tire_icons.bed"),
    "weather_tyre": ("UI_PS2/FrontEnd/Textures/fex_new/weather_tyre.bog",
                     "UI_PS2/FrontEnd/Textures/fex_new/weather_tyre.bed"),
}
# superfície, tempo e nota dos pneus por pista (cDOTrackInfo / cDOTireBehaviour): vai pro data/
TIRE_SURFACE_WEATHER = "Setup/TireSurfaceWeather.xml"
# cenas 3D do menu (pré-corrida, garagem: câmera, luz e onde o render fica;
# leitor 0x3da080, câmera 0x3dad70) -> data/garage.xml
GARAGE = "Setup/GARAGE.xml"
# fotos das pistas (0x2e3d80 monta /UI_PS2/NonFenderTextures/Tracks/<nível>_A e
# _B): a panorâmica que rola no fundo da Single Events e da pré-corrida
# (cDOTrackSelect) -> assets/ui/pistas/<nível>_A.jpg e _B.jpg
FOTO_PISTA = "UI_PS2/NonFenderTextures/Tracks/%s_%s.bog"
# fotos das peças (0x3d3470: /UI_PS2/NonFenderTextures/Upgrade/<mFEModel>): o
# pneu da pré-corrida (ID_TIRE_SPRITE) -> assets/ui/pecas/<mFEModel>.png
FOTO_PECA = "UI_PS2/NonFenderTextures/Upgrade/%s.bog"
# textos do front-end: itens dos menus (tabelas do exe 0x551ea0...), títulos e dicas
FE_TEXTOS = ["Press_START_Button", "MAIN_MENU", "TIPS_MAIN_MENU", "SINGLE_PLAYER", "MULTIPLAYER", "GARAGE",
             "TRACK_EDITOR", "OPTIONS", "STORY_MODE", "RINGS_OF_FIRE_EDITOR", "CLASSIC_MODE", "SINGLE_EVENTS",
             "TRAINING", "RECORDS", "TIPS_SINGLE_PLAYER", "TIPS_TRAINING", "TIPS_RECORDS", "TIPS_MULTIPLAYER",
             "TIPS_EDITIORS", "RACE_MODE", "TRACK_SELECT", "VEHICLE_TYPE", "LAPS", "TIME", "DIRECTION",
             "RACE_OPTIONS", "STAGE_MAP", "START_RACE", "VEHICLE", "TIRES", "AI_TYPE", "AI_DIFFICULTY",
             "GARAGE_DESC", "Weather", "Track_Surface", "Track_Name", "SELECT", "BACK", "Loading", "PRE_RACE",
             "Buggy", "Truck", "ATV", "Bike",
             # pré-corrida (o vídeo do speedrun): ficha, superfícies e pneus
             "START_GAME", "CORNERING", "POWER_UNITS", "WEIGHT_UNITS", "Tire_Rating", "Surface", "SURFACE_DIRT",
             "SURFACE_GRASS", "SURFACE_ICE", "SURFACE_MUD", "SURFACE_SAND", "SURFACE_SNOW", "SURFACE_TARMAC",
             "SURFACE_WOOD", "Dirt_Budget", "Dirt_Premium", "Mud_Budget", "Mud_Premium", "Sand_Budget",
             "Sand_Premium", "Snow_Budget", "Snow_Premium", "General_Purpose_Budget", "General_Purpose_Premium",
             # Single Events (save states do Matheus): tipos de evento, modo, quadro da pista
             "RACE", "SUPERCROSS", "RALLYCROSS", "NATIONAL", "FREESTYLE", "CIRCUIT", "P2P", "SPONSOR", "HEAD2HEAD",
             "HILLCLIMB", "TREASURE", "SCOREHEADER_LAPS", "Best_Stunt_Score", "Weather", "Track_Surface",
             "WEATHER_SNOWING", "WEATHER_SUN", "WEATHER_OVERCAST", "WEATHER_CLOUDY", "WEATHER_STORMY",
             "WEATHER_INDOORS", "WEATHER_SUNSET", "WEATHER_SUNRISE", "WEATHER_NIGHT", "WEATHER_RAIN",
             # Garagem (cGarageMainState, cVehicleMainState, cRiderMainState, cChangeVehicleState)
             "RIDER", "CHANGE_VEHICLE", "UPGRADE", "TUNE_AND_SETUP", "PAINT_SHOP", "LOGOS", "CHANGE_RIDER",
             "GEAR", "COST", "CREDITS", "Vehicle_locked", "INSUFFICIENT_FUNDS",
             # status da peça vista na Upgrade (0x3e9ba0: os 5 casos do 0x3e9940)
             "FITTED", "Item_fitted", "OWNED", "Locked", "Insufficient_funds",
             "Marked_to_buy", "Available_for_purchase", "PURCHASE", "Cancel_Purchase", "CONFIRM",
             # telas de dentro: Upgrade (0x552144), Tune (0x55223c), Paint Shop
             # (0x5522b4), Piloto (0x55231c), Logos do piloto (0x55239c)
             "ENGINE_EXHAUSTS", "SUSPENSION_BRAKES", "GEARS_CLUTCH", "BODY", "WHEELS_TIRES",
             "ENGINE_INTERNALS", "ENGINE_MANAGEMENT", "HEADERS", "EXHAUSTS", "INTAKE_KITS", "SUSPENSION",
             "BRAKES", "BALANCE_CONTROL", "GEARBOX", "CLUTCH", "BUMPER", "LIGHTING", "SKID_PLATE", "NERF_BAR",
             "HAND_GUARD", "WEIGHT", "ALLOYS", "SHOCKS", "GEAR_RATIOS", "GEAR_1", "GEAR_2", "GEAR_3",
             "GEAR_4", "GEAR_5", "FINAL_DRIVE", "FRONT_BIAS", "REAR_BIAS", "SETTING", "MODE",
             "TUNING_INFO_SUSPENSION", "TUNING_INFO_GEARBOX", "TUNING_INFO_GEAR_RATIOS_HEAVY",
             "TUNING_INFO_GEAR_RATIOS_LIGHT", "TUNING_INFO_NEED_STAGE_1", "TUNING_INFO_NEED_STAGE_2",
             "TUNING_INFO_BRAKE_BALANCE", "BASE", "PRIMARY", "SECONDARY", "TEXT", "USE_VEHICLE_COLORS",
             "USE_RIDER_COLORS", "USE_DEFAULT_COLORS", "USE_VEHICLE_COLORS_", "USE_RIDER_COLORS_",
             "USE_DEFAULT_COLORS_", "SELECTED_COLOR", "No_Logo", "GENDER", "HAIR", "SKIN", "NUMBER",
             "NATIONALITY", "LOCATION", "MALE", "FEMALE", "FRONT", "REAR", "REGION_1", "REGION_2",
             "LOGO_1", "LOGO_2", "LOGO_3", "RIDER_LOGOS", "Soft", "Medium", "Hard", "Auto", "Manual",
             # Logos do veículo (0x3ee700): a área (0x3ee660), "1st", "2nd"... e o FreeCam
             "Front", "Rear", "Nose", "Side", "Hood", "Roof", "Wing", "Windscreen", "Spoiler", "Headset",
             "Back", "Pillar", "FrontMudguard", "RearMudguard", "RearWing", "BACK_OF_VEHICLE", "FreeCam",
             "POS_1ST", "POS_2ND", "POS_3RD", "POS_4TH", "POS_5TH", "POS_6TH", "POS_7TH", "POS_8TH",
             # Piloto (0x3efaf0 / 0x3f0030): as peças, os modelos, o cabelo e a pele
             "Gear", "Helmet", "Goggles", "Gloves", "Boots", "Name"] + \
    ["%s_%02d" % (p, i) for p in ("GEAR", "HELMET", "GOGGLES", "GLOVES", "BOOTS") for i in range(1, 13)] + \
    ["HAIR_COLOUR_" + c for c in ("AUBURN", "BLACK", "BLONDE", "BLUE", "BRUNETTE", "DARKBLONDE", "DARKBROWN",
                                  "DARKRED", "GREEN", "LIGHTBLONDE", "LIGHTBROWN", "LIGHTRED", "PINK")] + \
    ["SKIN_COLOUR_%d" % i for i in range(1, 7)] + [
             "fitted", "AUTO", "MANUAL", "SOFT", "MEDIUM", "HARD"]


def textos_pistas():
    """nome de cada pista pelo nível (RX_01 = Ironstone National Park), do catálogo"""
    arq = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "pistas", "catalogo.json")
    if not os.path.exists(arq):
        return set()
    return {v["nivel"] for v in json.load(open(arq, encoding="utf-8"))["pistas"].values() if v.get("nivel")}
CHAVES_TEXTO = ["RACE_RESULTS", "POSITION", "NAME", "TOTAL_TIME", "BEST_LAP", "STUNT_SCORE", "CONTINUE",
                # pausa (0x462190) e Race again (0x4cd270); barra (0x457b00: SELECT e BACK)
                "PAUSE_MENU", "Resume", "Respot", "RESTART", "QUIT", "Game_options", "Photographer",
                "Race_again", "EXIT", "SELECT", "BACK",
                # confirmação (0x4add68 -> 0x4b0308: título e pergunta por opção)
                "SURE_QUESTION_MARK", "SURE_RESTART", "SURE_QUIT", "YES", "NO"]


def ler_fex(d):
    u = lambda o: struct.unpack_from("<I", d, o)[0]

    def nome(x):
        return H.get(x, "#%08x" % x)

    def bloco(o):
        fim = o + 8 + u(o + 4)
        no = {"tipo": nome(u(o + 8)), "props": [], "filhos": []}
        p = o + 12
        while p < fim:
            if u(p) == MAG:
                c, p = bloco(p)
                no["filhos"].append(c)
                continue
            k = u(p)
            p += 4
            if k == FIM or p >= fim:
                continue
            v = u(p)
            if v == MAG:
                c, p = bloco(p)
                no["props"].append((nome(k), c))
                continue
            if 0 < v < 400 and p + 4 + v <= fim and (v % 4 == 0 or d[p + 4 + v] == 0) \
                    and all(32 <= c < 127 for c in d[p + 4:p + 4 + v]):
                no["props"].append((nome(k), d[p + 4:p + 4 + v].decode("latin-1")))
                p += 4 + (v + 3) // 4 * 4
                continue
            if v in H and v > 0xFFFF:
                val = H[v]
            elif v < 0x100000 or v > 0xFFF00000:
                val = struct.unpack_from("<i", d, p)[0]
            else:
                val = round(struct.unpack_from("<f", d, p)[0], 6)
            p += 4
            no["props"].append((nome(k), val))
        return no, fim
    return bloco(4)[0]


def _cor(no):
    p = dict(no["props"])
    return [p.get("R", 0), p.get("G", 0), p.get("B", 0), p.get("A", 0)]


def _rect(no):
    p = dict(no["props"])
    return [p.get("X", 0), p.get("Y", 0), p.get("W", 0), p.get("H", 0)]


CORES = ("mColour", "mColour1", "mColour2", "mEndColour1", "mEndColour2",
         "mColourTL", "mColourTR", "mColourBL", "mColourBR")


def simplificar(no):
    """bloco do .fex -> nó do layout (nome, classe, rect, cores, props, filhos)"""
    p = {}
    for k, v in no["props"]:
        if not isinstance(v, dict):
            p.setdefault(k, v)
    out = {"nome": p.get("mID", no["tipo"])}
    for k in ("mVisible", "mAlpha", "mRotation", "mHotspotX", "mHotspotY", "BoxName", "TexName", "mFont",
              "mFlags", "mJustify", "mSpacingMode", "mScale", "mAspect", "mpStringName", "mStringNameInTable",
              "mVelocityX", "mVelocityY", "mMoving", "mScrollStyle", "mEndXPos", "mEndYPos", "mIncludeCopy"):
        if k in p:
            out[k] = p[k]
    filhos = []
    for c in no["filhos"]:
        t = c["tipo"]
        if t == "mRect":
            out["rect"] = _rect(c)
        elif t in CORES:
            out[t] = _cor(c)
        elif t == "mpDSSprite":
            q = dict(c["props"])
            out["uv"] = [q.get("U0", 0), q.get("V0", 0), q.get("U1", 1), q.get("V1", 1)]
        elif t == "mLayerID":
            q = dict(c["props"])
            out["ref"] = [q.get("mDocument", ""), q.get("mLayer", "")]
        elif t in ("mChildList", "Children"):
            filhos += _lista(c)
        else:
            filhos.append(simplificar(c))
    if filhos:
        out["filhos"] = filhos
    # tipo pelo conteúdo (a classe vem em hash no _DYN_CREATE_): cDOSprite
    # (mpDSSprite com U0..V1: V0 = baixo, V1 = cima da caixa do .bed),
    # cDOMovingSprite (+ velocidade), cDOString, cDisplayReferenceLayer, quadro
    if "uv" in out:
        out["tipo"] = "sprite_movel" if "mVelocityX" in out else "sprite"
    elif "mpStringName" in out:
        out["tipo"] = "texto"
    elif "ref" in out:
        out["tipo"] = "ref"
    else:
        out["tipo"] = "quadro"
    return out


def _lista(c):
    out = []
    for cc in c["filhos"]:
        if cc["tipo"] in ("mChildList", "Children"):
            out += _lista(cc)
        else:
            out.append(simplificar(cc))
    return out


def camada(raiz, nome):
    for ls in raiz["filhos"]:
        if ls["tipo"] == "mLayers":
            for c in ls["filhos"]:
                if c["tipo"] in (nome, "#%08x" % (zlib.crc32(nome.encode()) ^ 0xFFFFFFFF)):
                    return simplificar(c)
    return None


def _textura(unpacked, arqs, caminho, tmp):
    """textura do archive -> Image RGBA (None se não tem)"""
    g = hud_jogo.ler(unpacked, arqs, caminho)
    if g is None:
        return None
    open(tmp, "wb").write(g)
    im, _ = convert(tmp)
    return im.convert("RGBA") if im is not None else None


def fotos_pistas(unpacked, arqs, out_dir, tmp, info):
    """as 2 metades (A e B, 512 x 512) da foto de cada nível do catálogo; jpg
    (são opacas)"""
    os.makedirs(os.path.join(out_dir, "pistas"), exist_ok=True)
    info["pistas"] = {}
    for nivel in sorted(textos_pistas()):
        lados = []
        for lado in "AB":
            im = _textura(unpacked, arqs, FOTO_PISTA % (nivel, lado), tmp)
            if im is None:
                break
            nome = "pistas/%s_%s.jpg" % (nivel, lado)
            im.convert("RGB").save(os.path.join(out_dir, nome), quality=92)
            lados.append(nome)
        if len(lados) == 2:
            info["pistas"][nivel] = lados
    print("[+] fotos das pistas: %d níveis" % len(info["pistas"]))


def fotos_pneus(unpacked, arqs, out_dir, tmp, info):
    """foto de cada peça por classe (componentes.xml: <slot> -> Component
    mComponentName / mFEModel), png com o alfa do jogo. info["pneus"] = só os
    pneus (pré-corrida); info["pecas_fotos"] = todas (o ID_COMPONENT_SPRITE do
    Upgrade da garagem, 0x5bfb68 "/%s/NonFenderTextures/Upgrade/%s")"""
    import xml.etree.ElementTree as ET
    os.makedirs(os.path.join(out_dir, "pecas"), exist_ok=True)
    raiz = ET.parse(os.path.join(PROJ, "data", "componentes.xml")).getroot()
    info["pneus"] = {}
    info["pecas_fotos"] = {}
    info["pecas_grupo"] = {}
    feitas = {}
    for classe in raiz:
        for slot in classe:
            # a foto do grupo (o Tune & Setup, 0x3ecf48: Suspension_Standard, Gearbox_Standard)
            fg = slot.get("mFEModel", "")
            if fg:
                if fg not in feitas:
                    im = _textura(unpacked, arqs, FOTO_PECA % fg, tmp)
                    feitas[fg] = None
                    if im is not None:
                        feitas[fg] = "pecas/%s.png" % fg
                        im.save(os.path.join(out_dir, feitas[fg]))
                if feitas[fg]:
                    info["pecas_grupo"].setdefault(classe.tag, {})[slot.tag] = feitas[fg]
            for c in slot.iter("Component"):
                fe = c.get("mFEModel", "")
                if not fe:
                    continue
                if fe not in feitas:
                    im = _textura(unpacked, arqs, FOTO_PECA % fe, tmp)
                    feitas[fe] = None
                    if im is not None:
                        feitas[fe] = "pecas/%s.png" % fe
                        im.save(os.path.join(out_dir, feitas[fe]))
                if feitas[fe]:
                    info["pecas_fotos"].setdefault(classe.tag, {})[c.get("mComponentName")] = feitas[fe]
                    if slot.tag == "Tire":
                        info["pneus"].setdefault(classe.tag, {})[c.get("mComponentName")] = feitas[fe]
    print("[+] fotos das peças: %d (pneus em %d classes)" % (sum(1 for v in feitas.values() if v), len(info["pneus"])))


def textos_pecas():
    """os nomes das peças na tela (componentes.xml mFEName: Standard, Stage_1,
    Wheel_01...), chaves da tabela de textos"""
    import xml.etree.ElementTree as ET
    arq = os.path.join(PROJ, "data", "componentes.xml")
    if not os.path.exists(arq):
        return set()
    return {c.get("mFEName") for c in ET.parse(arq).getroot().iter("Component") if c.get("mFEName")}


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    unpacked = sys.argv[1]
    arqs = hud_jogo.ler_arquivos()
    raizes = {k: ler_fex(open(os.path.join(unpacked, v), "rb").read()) for k, v in DOCS.items()}
    lay = {"fonte": "UI_PS2/InGame (tools/fex_jogo.py)", "fontes": ["FONT_SMALL", "FONT_MEDIUM", "FONT_LARGE"],
           "camadas": {}}
    for doc, nome in CAMADAS:
        c = camada(raizes[doc], nome)
        if c is None:
            print("[!] sem %s em %s" % (nome, doc))
            continue
        lay["camadas"][nome] = c
        print("[+] %s/%s" % (doc, nome))
    json.dump(lay, open(os.path.join(PROJ, "data", "fex_resultados.json"), "w", encoding="utf-8"), indent=1)
    print("[+] data/fex_resultados.json")
    fe = {"fonte": "UI_PS2/FrontEnd (tools/fex_jogo.py)", "fontes": ["FONT_SMALL", "FONT_MEDIUM", "FONT_LARGE"],
          "camadas": {}}
    raizes_fe = {k: ler_fex(open(os.path.join(unpacked, v), "rb").read()) for k, v in DOCS_FE.items()}
    for doc, nome in CAMADAS_FE:
        c = camada(raizes_fe[doc], nome)
        if c is None:
            print("[!] sem %s em %s" % (nome, doc))
            continue
        fe["camadas"][nome] = c
    json.dump(fe, open(os.path.join(PROJ, "data", "fex_frontend.json"), "w", encoding="utf-8"), indent=1)
    print("[+] data/fex_frontend.json (%d camadas)" % len(fe["camadas"]))
    tsw = hud_jogo.ler(unpacked, arqs, TIRE_SURFACE_WEATHER)
    if tsw:
        open(os.path.join(PROJ, "data", "tire_surface_weather.xml"), "wb").write(tsw)
        print("[+] data/tire_surface_weather.xml")
    gar = hud_jogo.ler(unpacked, arqs, GARAGE)
    if gar:
        open(os.path.join(PROJ, "data", "garage.xml"), "wb").write(gar)
        print("[+] data/garage.xml")
    out_dir = os.path.join(PROJ, "assets", "ui")
    os.makedirs(out_dir, exist_ok=True)
    info = {"texturas": {}}
    tmp = os.path.join(out_dir, "_tmp.gob")
    for nome, (bog, bed) in list(TEXTURAS.items()) + list(FE_TEXTURAS.items()):
        g = hud_jogo.ler(unpacked, arqs, bog)
        if g is None:
            print("[!] sem %s" % bog)
            continue
        open(tmp, "wb").write(g)
        im, err = convert(tmp)
        if im is None:
            print("[!] %s: %s" % (bog, err))
            continue
        im = im.convert("RGBA")
        im.save(os.path.join(out_dir, nome + ".png"))
        b = hud_jogo.ler(unpacked, arqs, bed) if bed else None
        info["texturas"][nome] = {"png": nome + ".png", "w": im.width, "h": im.height,
                                  "caixas": hud_jogo.ler_bed(b) if b else {}}
        if nome.startswith("FONT_"):
            k = hud_jogo.kerning(unpacked, arqs, bog[:-4])
            if k:
                info["texturas"][nome]["kern"] = k
        print("[+] %s %dx%d, %d caixas" % (nome, im.width, im.height, len(info["texturas"][nome]["caixas"])))
    fotos_pistas(unpacked, arqs, out_dir, tmp, info)
    fotos_pneus(unpacked, arqs, out_dir, tmp, info)
    os.remove(tmp)
    info["textos"] = {}
    fe = set(FE_TEXTOS) | textos_pistas() | textos_pecas()
    for lingua, arq in (("en", "15205_en.txt"), ("pt", "15212_pt.txt")):
        t = {}
        for ln in open(os.path.join(unpacked, "text", arq), "rb").read().split(b"\n"):
            k, _, v = ln.rstrip(b"\r").partition(b"\t")
            k = k.decode("latin-1")
            if (k in CHAVES_TEXTO or k in fe) and k not in t:
                t[k] = v.decode("latin-1")
        info["textos"][lingua] = t
    json.dump(info, open(os.path.join(out_dir, "ui.json"), "w", encoding="utf-8"), indent=1, ensure_ascii=False)
    print("[+] assets/ui/ui.json")


if __name__ == "__main__":
    main()
