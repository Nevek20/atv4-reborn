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

Também as telas do menu de fora da corrida (dez/2026): o Menu Principal
(LAYER_MAIN_MENU do MainMenu.fex) e a Garagem (LAYER_GARAGE_MAIN,
LAYER_VEHICLE_MAIN, LAYER_RIDER_MAIN e LAYER_CHANGE_VEHICLE do Garage.fex),
com o que o Frontend\\Common.fex põe em volta: LAYER_BACKGROUND (fundo),
LAYER_HISTORY (o título com a faixa torta), LAYER_SELECTOR (a fileira de
opções E as linhas de ajuste ID_SETTING_0..15), LAYER_TIPS (a faixa de
baixo), LAYER_BUTTON_DPAD, LAYER_INFO_BOX e LAYER_FIXED (a moldura: quem
chama quem, com o ID_NEW_PINGURENDERER do carro 3D).

Blocos (nov/2026, conferidos com a RAM do placar_final.p2s):
  Ingame.fpj: Font0 FE_FontSmall, Font1 FE_FontMedium, Font2 FE_FontLarge.
  PostRace.fex = other/16698, Common.fex = other/16690 (os nomes do
  archive são hash), NewPause.fex = other/16696.
  Frontend (dez/2026, pelos nomes de camada e pelo exe 0x1190e0, que carrega
  "Frontend\\Garage.fex"): Frontend/Common.fex = other/16589,
  Garage.fex = other/16590, MainMenu.fex = other/16591.

Saída:
    data/fex_resultados.json   camadas das telas da corrida
    data/fex_menu.json         camadas do menu de fora da corrida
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
         'mVelocityY', 'mVisible', 'mZedOffset', 'mType',
         # frontend (dez/2026): classes, ids e chaves novas, todas lidas do exe
         'cDOBargraph', 'cDOColourPicker', 'cDOFEXColourPicker', 'cDOFEXTransitionSprite', 'cDOGridText',
         'cDOHistory', 'cDOKeyboardTextEntry', 'cDOLoadingCogs', 'cDOMovie', 'cDONetStatusSprite',
         'cDOPinguRenderer', 'cDOTabulatedText', 'cDOThumbnailViewer', 'cDOTips', 'cDOTrackSelect',
         'cDOVanillaInfoBox', 'cDSAspectModifier', 'cDSForegroundTextureFader', 'cDSSprite', 'cDSZedCompare',
         'cDisplayStrategy', 'cSerialiseObject', 'Strategies', 'VALUE_TEXT',
         'mActivationGroup', 'mAnimTime', 'mAttachedData', 'mAttachedDataType', 'mAvailable', 'mBarAnimSpeed',
         'mBarColour', 'mBarTextureName', 'mCentreZero', 'mComparison', 'mEnabled', 'mExtraWrappingYSpace',
         'mFadeSpeed', 'mFadeTime', 'mFloatData', 'mFocusTime', 'mHighlightScale', 'mHighlightTextBottom',
         'mHighlightTextTop', 'mInputEventMode', 'mIntData1', 'mIntData2', 'mLabelTextColour',
         'mLabelTextSpacing', 'mLeftLabelText', 'mMaxBrightness', 'mMaxLength', 'mMaxSaturation',
         'mMaxVelocityX', 'mMaxVelocityY', 'mMessageID', 'mMinVelocityX', 'mMinVelocityY', 'mMoveAngle',
         'mMoveTime', 'mNormalScale', 'mNormalTextBottom', 'mNormalTextTop', 'mNumColumns', 'mNumRows',
         'mPlayerSize', 'mPulseTime', 'mRemoveUnwanted', 'mRightLabelText', 'mScrollSpeed', 'mStringData',
         'mTargetBarValue', 'mTexture', 'mVariableSpeed', 'mWideKeyScale',
         'ID_ARROW_L_SPRITE', 'ID_ARROW_R_SPRITE', 'ID_BARGRAPH_BACKGROUND1', 'ID_BARGRAPH_BACKGROUND2',
         'ID_BARGRAPH_BACKGROUND3', 'ID_BG_MOVIE', 'ID_BUTTON_FRAME', 'ID_BUTTON_HELP_FRAME', 'ID_BUTTON_TEXT',
         'ID_CHAR_COUNT', 'ID_COG_A', 'ID_COG_B', 'ID_COMPONENT_SPRITE', 'ID_CORNERING_BARGRAPH',
         'ID_COST_AMOUNT', 'ID_COST_FRAME', 'ID_COST_TITLE', 'ID_CREDITS_AMOUNT', 'ID_CREDITS_FRAME',
         'ID_CROSS_STRING', 'ID_CURRENT_COLOUR', 'ID_CURRENT_OPT_TEXT', 'ID_ENTRY', 'ID_FILE_TABLE',
         'ID_FIXED_LAYER_BUTTON_FRAME', 'ID_FRAME_HIGHLIGHT', 'ID_FRAME_LEFT', 'ID_FRAME_RIGHT', 'ID_GRADIENT',
         'ID_GRIDTEXT', 'ID_HISTORY', 'ID_HISTORY_SPRITE', 'ID_HISTORY_SPRITE_LOWER', 'ID_LEFT_TITLE',
         'ID_LOADINGCOGS', 'ID_LOADING_PULSE', 'ID_LOADING_SILHOUETTE', 'ID_LOADING_STRING', 'ID_LOCK_SPRITE',
         'ID_NEW_FEXCOLOURPICKER', 'ID_NEW_FRAME', 'ID_NEW_PINGURENDERER', 'ID_NEW_SPRITE', 'ID_NEW_STRING',
         'ID_NEW_TIPS', 'ID_NEW_TRANSITIONFRAME_00', 'ID_NEW_TRANSITIONFRAME_01', 'ID_NEW_VANILLAINFOBOX',
         'ID_NEXT_OPT_TEXT', 'ID_OLD_NEXT_OPT_TEXT', 'ID_OLD_OPT_TEXT', 'ID_OLD_TITLES_BG_TEXT',
         'ID_OLD_TITLES_TEXT', 'ID_PER_SCREEN_CONTENT', 'ID_POWER_BARGRAPH', 'ID_PREV_OPT_TEXT',
         'ID_PREV_TITLE_BG_TEXT', 'ID_PREV_TITLE_TEXT', 'ID_R1_SPRITE', 'ID_RIGHT_TITLE', 'ID_SCREEN_ALPHA_01',
         'ID_SCREEN_ALPHA_02', 'ID_SELECTOR', 'ID_SELECTOR_SPRITE', 'ID_SELECT_DS_SPRITE', 'ID_SELECT_TEXT',
         'ID_SETTING_HILIGHT_SPRITE', 'ID_SQUARE_STRING', 'ID_STATUS_SPRITE_LARGE', 'ID_STATUS_SPRITE_SMALL',
         'ID_STATUS_STRING', 'ID_STATUS_STRING_BACKGROUND_SPRITE', 'ID_STATUS_TEXT', 'ID_TIPS_LEADING_SPRITE',
         'ID_TIPS_SPRITE', 'ID_TIPS_TEXT', 'ID_TIPS_TRAILING_SPRITE', 'ID_TITLE', 'ID_TITLE_BG_TEXT',
         'ID_TITLE_TEXT', 'ID_TRACKSELECT', 'ID_TRANSITION_FRAME', 'ID_TROPHY', 'ID_WEIGHT_BARGRAPH',
         'ID_LAYER_FRAME'] + ['ID_SETTING_%d' % k for k in range(16)]
H = {zlib.crc32(n.encode()) ^ 0xFFFFFFFF: n for n in NOMES}

DOCS = {"PostRace": "other/16698_bloco.bin", "Common": "other/16690_bloco.bin",
        "NewPause": "other/16696_bloco.bin", "FECommon": "other/16589_bloco.bin",
        "Garage": "other/16590_bloco.bin", "MainMenu": "other/16591_bloco.bin"}
CAMADAS = [("Common", "LAYER_FAKE_HISTORY"), ("NewPause", "LAYER_PAUSE_BACKGROUND"),
           ("PostRace", "LAYER_RESULTS"), ("Common", "LAYER_IG_BUTTON_BAR"),
           ("NewPause", "LAYER_PAUSE_MENU"), ("PostRace", "LAYER_FINISHED_RACE"), ("Common", "LAYER_SELECTOR"),
           ("NewPause", "LAYER_CONFIRM")]
# menu de fora da corrida -> data/fex_menu.json (as de Common.fex vêm por
# referência: LAYER_FIXED chama todas)
CAMADAS_MENU = [("FECommon", "LAYER_FIXED"), ("FECommon", "LAYER_BACKGROUND"),
                ("FECommon", "LAYER_MOVING_SPRITE_BGROUND"), ("FECommon", "LAYER_MOVING_SPRITE_FGROUND"),
                ("FECommon", "LAYER_HISTORY"), ("FECommon", "LAYER_SELECTOR"), ("FECommon", "LAYER_TIPS"),
                ("FECommon", "LAYER_BUTTON_DPAD"), ("FECommon", "LAYER_INFO_BOX"),
                ("MainMenu", "LAYER_MAIN_MENU"), ("MainMenu", "LAYER_PRESS_START"),
                ("Garage", "LAYER_GARAGE_MAIN"), ("Garage", "LAYER_VEHICLE_MAIN"),
                ("Garage", "LAYER_RIDER_MAIN"), ("Garage", "LAYER_CHANGE_VEHICLE")]
TEXTURAS = {
    "4_bit_generics": ("UI_PS2/FrontEnd/Textures/fex_new/#657f9b86", "UI_PS2/FrontEnd/Textures/fex_new/#069922b6"),
    "FE_extras": ("UI_PS2/FrontEnd/Textures/fex_new/FE_extras.bog", "UI_PS2/FrontEnd/Textures/fex_new/FE_extras.bed"),
    "pause_bits": ("UI_PS2/InGame/Textures/pause_bits.bog", "UI_PS2/InGame/Textures/pause_bits.bed"),
    "new_buttons_4bit_en_GB": ("UI_PS2/FrontEnd/Textures/fex_new/new_buttons_4bit_en_GB.bog",
                               "UI_PS2/FrontEnd/Textures/fex_new/new_buttons_4bit_en_GB.bed"),
    "FONT_LARGE": ("Fonts/FE_FontLarge.bog", "Fonts/FE_FontLarge.bed"),
    # menu de fora da corrida (dez/2026)
    "BG_TEMP2": ("UI_PS2/FrontEnd/Textures/fex_new/BG_TEMP2.bog", ""),
    "new_selector": ("UI_PS2/FrontEnd/Textures/fex_new/new_selector.bog", ""),
    "shop_locks": ("UI_PS2/FrontEnd/Textures/fex_new/shop_locks.bog",
                   "UI_PS2/FrontEnd/Textures/fex_new/shop_locks.bed"),
}
CHAVES_TEXTO = ["RACE_RESULTS", "POSITION", "NAME", "TOTAL_TIME", "BEST_LAP", "STUNT_SCORE", "CONTINUE",
                # pausa (0x462190) e Race again (0x4cd270); barra (0x457b00: SELECT e BACK)
                "PAUSE_MENU", "Resume", "Respot", "RESTART", "QUIT", "Game_options", "Photographer",
                "Race_again", "EXIT", "SELECT", "BACK",
                # confirmação (0x4add68 -> 0x4b0308: título e pergunta por opção)
                "SURE_QUESTION_MARK", "SURE_RESTART", "SURE_QUIT", "YES", "NO",
                # menu de fora da corrida (dez/2026): opções de cada tela na ordem
                # do exe (cMainMenuState 0x5bc688, cGarageMainState 0x5c0010 e
                # 0x5c0268, cVehicleMainState 0x5bd9d0, cRiderMainState 0x5c0190)
                # o Menu Principal usa Track_Editor e Options (minúsculas na tabela:
                # a RAM do 03_main_garage mostra "Editor de Pistas   Opções")
                "MAIN_MENU", "SINGLE_PLAYER", "MULTIPLAYER", "GARAGE", "Track_Editor", "Options",
                "TRACK_EDITOR", "OPTIONS",
                "VEHICLE", "RIDER", "CHANGE_VEHICLE", "UPGRADE", "TUNE_AND_SETUP", "PAINT_SHOP", "LOGOS",
                "CHANGE_RIDER", "GEAR", "GENDER", "HAIR", "SKIN", "NUMBER", "NATIONALITY", "LOCATION",
                "MALE", "FEMALE", "COST", "CREDITS", "POWER_UNITS", "CORNERING", "WEIGHT_UNITS", "WEIGHT",
                "Vehicle_locked", "INSUFFICIENT_FUNDS", "Press_START_Button", "Loading", "GARAGE_DESC"]
# famílias inteiras: as dicas da faixa de baixo (LAYER_TIPS) e o nome de cada
# veículo (a chave é o Name do vehicles.xml: BUGGY_10 = "Renegade (PRO)")
PREFIXOS_TEXTO = ("TIPS_", "ATV_", "BIKE_", "BUGGY_", "TRUCK_")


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
         "mColourTL", "mColourTR", "mColourBL", "mColourBR",
         # seletor e barras do frontend: a opção em descanso (mNormalText*) e
         # a escolhida (mHighlightText*); a barra (mBarColour) e o rótulo dela
         "mNormalTextTop", "mNormalTextBottom", "mHighlightTextTop", "mHighlightTextBottom",
         "mBarColour", "mLabelTextColour")


def simplificar(no):
    """bloco do .fex -> nó do layout (nome, classe, rect, cores, props, filhos)"""
    p = {}
    for k, v in no["props"]:
        if not isinstance(v, dict):
            p.setdefault(k, v)
    out = {"nome": p.get("mID", no["tipo"])}
    for k in ("mVisible", "mAlpha", "mRotation", "mHotspotX", "mHotspotY", "BoxName", "TexName", "mFont",
              "mFlags", "mJustify", "mSpacingMode", "mScale", "mAspect", "mpStringName", "mStringNameInTable",
              "mVelocityX", "mVelocityY", "mMoving", "mScrollStyle", "mEndXPos", "mEndYPos", "mIncludeCopy",
              # frontend: seletor (escalas), barra (valor, textura, rótulos) e dicas
              "mNormalScale", "mHighlightScale", "mTargetBarValue", "mBarTextureName", "mBarAnimSpeed",
              "mLeftLabelText", "mRightLabelText", "mLabelTextSpacing", "mCentreZero", "mScrollSpeed",
              "mFadeSpeed", "mFadeTime", "mAnimTime", "mNumRows", "mNumColumns", "mAvailable"):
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
    menu = {"fonte": "UI_PS2/FrontEnd (tools/fex_jogo.py)", "fontes": ["FONT_SMALL", "FONT_MEDIUM", "FONT_LARGE"],
            "camadas": {}}
    for doc, nome in CAMADAS_MENU:
        c = camada(raizes[doc], nome)
        if c is None:
            print("[!] sem %s em %s" % (nome, doc))
            continue
        menu["camadas"][nome] = c
        print("[+] %s/%s" % (doc, nome))
    json.dump(menu, open(os.path.join(PROJ, "data", "fex_menu.json"), "w", encoding="utf-8"), indent=1)
    print("[+] data/fex_menu.json")
    # a cena 3D da garagem (câmera por classe e por tela, luz, lugar do carro e
    # do piloto, silhuetas): Setup/GARAGE.xml do jogo
    g = hud_jogo.ler(unpacked, arqs, "Setup/GARAGE.xml")
    if g:
        open(os.path.join(PROJ, "data", "garage.xml"), "wb").write(g)
        print("[+] data/garage.xml")
    else:
        print("[!] sem Setup/GARAGE.xml")
    out_dir = os.path.join(PROJ, "assets", "ui")
    os.makedirs(out_dir, exist_ok=True)
    info = {"texturas": {}}
    tmp = os.path.join(out_dir, "_tmp.gob")
    for nome, (bog, bed) in TEXTURAS.items():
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
    os.remove(tmp)
    info["textos"] = {}
    for lingua, arq in (("en", "15205_en.txt"), ("pt", "15212_pt.txt")):
        t = {}
        for ln in open(os.path.join(unpacked, "text", arq), "rb").read().split(b"\n"):
            k, _, v = ln.rstrip(b"\r").partition(b"\t")
            k = k.decode("latin-1")
            if (k in CHAVES_TEXTO or k.startswith(PREFIXOS_TEXTO)) and k not in t:
                t[k] = v.decode("latin-1")
        info["textos"][lingua] = t
    json.dump(info, open(os.path.join(out_dir, "ui.json"), "w", encoding="utf-8"), indent=1, ensure_ascii=False)
    print("[+] assets/ui/ui.json")


if __name__ == "__main__":
    main()
