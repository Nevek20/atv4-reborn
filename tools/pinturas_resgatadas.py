"""
pinturas_resgatadas.py
======================
Pinturas prontas que o jogo tem no archive e não usa (docs/assets.md,
"coisas escondidas"): copia pra pasta do veículo que elas cabem, em
assets/carros/<atv>/resgatadas/<Nome>.png. A oficina (aba Pintura) mostra
como "pintura resgatada" no lugar da montada pelas camadas.

    SandStorm e WolfTrekker  Vehicles/AtV/Textures/Generic: carenagem do
                             ATV_04 (Hawk; as 14 caixas do .bed batem)
    Fury                     Vehicles/AtV/Textures/Fairing/ATV_06_fury e
                             ATV_08_fury (Baron e Wildcat; a _ui é a mesma
                             em 512, a do menu: usa ela). Não é abandonada:
                             é a do modo história (0x17cc90), dos 8 com
                             P2PStoryMode="TRUE": também Buggy_08 e 09
                             (McKenzies e Viper), Truck_07 e 08 e as
                             motos Bike_05 e 07 (RAW e Raider)

    Piloto Fury              Characters/Textures/Template/rider_fury_ui (o
                             modo história troca o piloto de cada corredor
                             pela rider_fury): assets/piloto/resgatadas/Fury.png,
                             na aba Piloto da oficina. A _ui (512) é a mesma
                             do menu, do tamanho da montada

O caminho do archive vira o arquivo da pasta de texturas pelo
data/arquivos.tsv (nunca pela posição no unpacked).

Uso:
    python tools/pinturas_resgatadas.py <dados>/texturas
"""
import os
import shutil
import sys

PROJ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

RESGATADAS = {
    "atv_04": [("SandStorm", "Vehicles/AtV/Textures/Generic/SandStorm.bog"),
               ("WolfTrekker", "Vehicles/AtV/Textures/Generic/WolfTrekker.bog")],
    "atv_06": [("Fury", "Vehicles/AtV/Textures/Fairing/ATV_06_fury_ui.bog")],
    "atv_08": [("Fury", "Vehicles/AtV/Textures/Fairing/ATV_08_fury_ui.bog")],
    # os outros com P2PStoryMode="TRUE"
    "buggy_08": [("Fury", "Vehicles/Buggy/Textures/Fairing/Buggy_08_fury_ui.bog")],
    "buggy_09": [("Fury", "Vehicles/Buggy/Textures/Fairing/Buggy_09_fury_ui.bog")],
    "truck_07": [("Fury", "Vehicles/Truck/Textures/Fairing/Truck_07_fury_ui.bog")],
    "truck_08": [("Fury", "Vehicles/Truck/Textures/Fairing/Truck_08_fury_ui.bog")],
    # motos 05 e 07 (RAW e Raider): a _ui em 512, o layout da pintura.png
    "bike_05": [("Fury", "Vehicles/Bike/Textures/Fairing/Bike_05_fury_ui.bog")],
    "bike_07": [("Fury", "Vehicles/Bike/Textures/Fairing/Bike_07_fury_ui.bog")],
    # motos antigas (bônus, sem camadas): a pintura.png é uma, a outra aqui
    "bike_bonus_01": [("Azul 8", "Vehicles/Bike/Textures/Generic/MXBikeFairing_256index_blue.bog")],
    "bike_bonus_02": [("Vermelha 2", "Vehicles/Bike/Textures/Generic/MXBikeFairing_256index.bog")],
}


# roupa pronta do piloto (aba Piloto): assets/piloto/resgatadas/<nome>.png
PILOTO = [("Fury", "Characters/Textures/Template/rider_fury_ui.bog")]


def indice() -> dict:
    """caminho do archive -> nome do png na pasta de texturas"""
    out = {}
    for ln in open(os.path.join(PROJ, "data", "arquivos.tsv"), encoding="utf-8"):
        if ln.startswith("#"):
            continue
        c = ln.rstrip("\n").split("\t")
        if len(c) >= 5 and c[4].startswith("gob/"):
            out[c[0]] = os.path.splitext(os.path.basename(c[4]))[0] + ".png"
    return out


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    tex = sys.argv[1]
    idx = indice()
    n = 0
    for carro, lista in RESGATADAS.items():
        pasta = os.path.join(PROJ, "assets", "carros", carro)
        if not os.path.isdir(pasta):
            print("[!] %s: sem a pasta do carro (rodar o gerar_buggies --classe atv)" % carro)
            continue
        out = os.path.join(pasta, "resgatadas")
        os.makedirs(out, exist_ok=True)
        for nome, caminho in lista:
            png = idx.get(caminho)
            src = os.path.join(tex, png) if png else ""
            if not png or not os.path.isfile(src):
                print("[!] %s: falta %s (%s)" % (carro, caminho, png))
                continue
            shutil.copyfile(src, os.path.join(out, nome + ".png"))
            n += 1
            print("%s/resgatadas/%s.png <- %s" % (carro, nome, png))
    out = os.path.join(PROJ, "assets", "piloto", "resgatadas")
    for nome, caminho in PILOTO:
        png = idx.get(caminho)
        src = os.path.join(tex, png) if png else ""
        if not png or not os.path.isfile(src):
            print("[!] piloto: falta %s (%s)" % (caminho, png))
            continue
        os.makedirs(out, exist_ok=True)
        shutil.copyfile(src, os.path.join(out, nome + ".png"))
        n += 1
        print("piloto/resgatadas/%s.png <- %s" % (nome, png))
    print("[+] %d pinturas resgatadas" % n)


if __name__ == "__main__":
    main()
