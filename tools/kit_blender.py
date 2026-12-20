"""Kit do Blender pra editar a carroceria de um carro (melhoria nossa, modelo_editado).

Monta um .blend com a carroceria do jogo pra editar, os pneus de referência
(parados e no topo do curso) e o corte automático de agora, travados, e o
botão de exportar (texto EXPORTAR.py) que grava o <modelo>_editado.obj no
lugar que o jogo lê (carro/visual/modelo_editado.gd). O kit tem dados do jogo:
fica fora do git (kit_blender/ no .gitignore).

Uso (no projeto, com os assets montados):
    python tools/kit_blender.py BUGGY_11 [--saida kit_blender] [--blender caminho]
Precisa do $GODOT e do Blender 4.x (no PATH ou --blender). Sai:
    <saida>/<carro>.blend, LEIA-ME.txt e .gdignore (o Godot não olha a pasta)
Este mesmo arquivo roda dentro do Blender (blender -b -P tools/kit_blender.py -- ...).
Ida e volta (teste_modelo_editado): blender -b -P tools/kit_blender.py --
    --ida-e-volta <modelo.obj> <saida.obj> [x0 x1 y0 y1 z0 z1 dy]
importa como o kit, sobe dy os pontos da caixa (frame do .obj) e exporta pelo
mesmo EXPORTAR.py do kit.
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

NOME_CORPO = "CARROCERIA (edite esta)"
COLECAO_REF = "REFERENCIAS (nao exporta)"

# vai dentro do .blend como o texto EXPORTAR.py (Scripting > Run Script)
EXPORTAR = r'''# ATV4 Reborn: exporta a carroceria editada pro jogo (Run Script, o botao de play)
import bpy, os

NOME = "%(nome)s"
DESTINO = "%(destino)s"          # relativo a pasta do projeto (onde fica o project.godot)
PC = r"C:\Users\Guida\Desktop\Estudo de programação\ATV 4 Engenharia reversa"


def projeto():
    d = os.path.dirname(bpy.path.abspath(bpy.data.filepath))
    while d and os.path.dirname(d) != d:
        if os.path.exists(os.path.join(d, "project.godot")):
            return d
        d = os.path.dirname(d)
    if os.path.exists(os.path.join(PC, "project.godot")):
        return PC
    return None


def aviso(msg, icone="INFO"):
    print("ATV4:", msg)
    def desenha(self, ctx):
        for linha in msg.split("\n"):
            self.layout.label(text=linha)
    try:
        bpy.context.window_manager.popup_menu(desenha, title="ATV4 Reborn", icon=icone)
    except Exception:
        pass


def exportar():
    ob = bpy.data.objects.get(NOME)
    if ob is None:
        aviso("Nao achei o objeto '%%s' (nao muda o nome dele)." %% NOME, "ERROR")
        return
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")      # o que foi feito no Edit Mode entra
    raiz = projeto()
    if os.path.isabs(DESTINO):                      # teste (teste_modelo_editado)
        destino = DESTINO
        extra = ""
    elif raiz is None:
        if not bpy.data.filepath:
            aviso("Salva o .blend primeiro (Ctrl+S).", "ERROR")
            return
        destino = os.path.join(os.path.dirname(bpy.path.abspath(bpy.data.filepath)), os.path.basename(DESTINO))
        extra = "\nNao achei o projeto: copia ele pra %%s" %% DESTINO
    else:
        destino = os.path.join(raiz, *DESTINO.split("/"))
        extra = ""
    os.makedirs(os.path.dirname(destino), exist_ok=True)
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    ob.hide_set(False)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    opcoes = dict(filepath=destino, export_selected_objects=True, apply_modifiers=True,
                  export_colors=True, export_uv=True, export_normals=True,
                  export_materials=True, export_triangulated_mesh=True, path_mode="STRIP")
    # so as opcoes que este Blender conhece (testado no 4.0; o nome pode mudar)
    tem = bpy.ops.wm.obj_export.get_rna_type().properties.keys()
    falta = [k for k in opcoes if k not in tem]
    if falta:
        print("ATV4: este Blender nao tem", falta)
    bpy.ops.wm.obj_export(**{k: v for k, v in opcoes.items() if k in tem})
    aviso("Exportado: %%s%%s\nNo Godot: F5 (ou F4/troca de carro) pra ver." %% (destino, extra))


exportar()
'''

LEIA_ME = """KIT DO BLENDER: %(nome)s (ATV4 Reborn)

1. Descompacta esta pasta DENTRO da pasta do projeto, assim:
     ATV 4 Engenharia reversa\\kit_blender\\%(blend)s
   (o .gdignore faz o Godot ignorar a pasta; o git tambem ignora)
2. Abre o %(blend)s no Blender (4.x ou mais novo).
3. Edita so o objeto "%(corpo)s".
   - Os pneus (pretos) sao os do jogo parado, no lugar certinho. Ficam
     travados: clicar neles nao seleciona.
   - "PNEU no topo do curso" (escondidos, olho na lista da direita): onde
     o pneu vai quando a suspensao sobe toda. So pra saber.
   - "CORTE AUTOMATICO" (escondido): o corte que o jogo faz hoje sozinho.
   - Pode mexer, apagar, criar ponto e face. Face nova: usa os materiais
     que ja existem nele (o s0_white e a pintura). Material novo fica branco.
   - Nao muda o nome do objeto nem move ele inteiro (a origem do carro
     sai do modelo do jogo).
4. Pra mandar pro jogo: aba Scripting (la em cima), texto EXPORTAR.py
   aberto, botao de play (Run Script) ou Alt+P com o mouse no texto.
   Grava %(destino)s
   e aparece uma janelinha dizendo onde gravou.
5. No Godot: F5. Com o arquivo editado o jogo usa ele no lugar do corte
   automatico (melhoria "modelo_editado"; MODO_FIEL=1 volta pro jogo).
   Pra desistir: apaga o %(arquivo)s.

Salva o .blend (Ctrl+S) quando quiser continuar depois. Pra guardar no
atv4-dados (o .blend e o _editado.obj; dai todo PC monta igual):
     python tools/montar_assets.py --guardar-editados
e o commit la no atv4-dados. Ou me manda que eu guardo.
Se o EXPORTAR der erro: Window > Toggle System Console (no Windows) e me
manda o que aparecer.
"""


# --------------------------------------------------------------- fora do Blender

def _blender(arg):
    for c in ([arg] if arg else []) + [shutil.which("blender"),
                                       r"C:\Program Files\Blender Foundation\Blender 4.5\blender.exe",
                                       r"C:\Program Files\Blender Foundation\Blender 4.2\blender.exe"]:
        if c and os.path.exists(c):
            return c
    sys.exit("Blender nao achado: --blender <caminho do blender>")


def main():
    import argparse
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("carro", help="id do jogo (BUGGY_11) ou nome (Hurricane)")
    ap.add_argument("--saida", default=os.path.join(RAIZ, "kit_blender"))
    ap.add_argument("--blender", default="")
    a = ap.parse_args()
    import godot_caminho
    godot = godot_caminho.achar()
    if not godot:
        sys.exit("falta o GODOT (set GODOT=...)")
    tmp = tempfile.mkdtemp(prefix="kit_blender_")
    try:
        subprocess.run([godot, "--headless", "--path", RAIZ, "-s", "res://tests/gravar/kit_blender.gd",
                        "--", a.carro, tmp], check=True)
        info = json.load(open(os.path.join(tmp, "info.json"), encoding="utf-8"))
        os.makedirs(a.saida, exist_ok=True)
        blend = os.path.join(a.saida, info["nome"].lower().replace(" ", "_") + ".blend")
        subprocess.run([_blender(a.blender), "-b", "--factory-startup", "--python-exit-code", "1",
                        "-P", os.path.abspath(__file__), "--", tmp, blend], check=True)
        open(os.path.join(a.saida, ".gdignore"), "w").close()
        with open(os.path.join(a.saida, "LEIA-ME.txt"), "w", encoding="utf-8", newline="\r\n") as f:
            f.write(LEIA_ME % {"nome": info["nome"], "blend": os.path.basename(blend), "corpo": NOME_CORPO,
                               "destino": info["destino"], "arquivo": os.path.basename(info["destino"])})
        print("kit:", a.saida)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


# --------------------------------------------------------------- dentro do Blender

def _importa(path):
    antes = set(bpy.data.objects)
    bpy.ops.wm.obj_import(filepath=path)
    return [o for o in bpy.data.objects if o not in antes]


def _material(nome, cor):
    m = bpy.data.materials.new(nome)
    m.diffuse_color = cor
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = cor
    if cor[3] < 1.0:
        bsdf.inputs["Alpha"].default_value = cor[3]
        m.blend_method = "BLEND"
        m.show_transparent_back = False
    return m


def _referencia(path, nome, mat, col, esconde=False):
    obs = _importa(path)
    for o in obs:
        for c in o.users_collection:
            c.objects.unlink(o)
        col.objects.link(o)
        o.data.materials.clear()
        o.data.materials.append(mat)
        o.hide_select = True
        o.name = nome if len(obs) == 1 else "%s %s" % (nome, o.name.split("_")[-1])
        o.hide_set(esconde)
        o.hide_render = True
    return obs


def blender(tmp, blend):
    info = json.load(open(os.path.join(tmp, "info.json"), encoding="utf-8"))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    cena = bpy.context.scene
    # a carroceria primeiro: os materiais ficam com o nome do jogo (s0_white...)
    corpo = _importa(info["modelo"])
    assert len(corpo) == 1, corpo
    corpo = corpo[0]
    corpo.name = NOME_CORPO
    corpo.data.name = NOME_CORPO
    col = bpy.data.collections.new(COLECAO_REF)
    cena.collection.children.link(col)
    _referencia(os.path.join(tmp, "pneus_parados.obj"), "PNEU parado",
                _material("REF_PNEU", (0.08, 0.08, 0.08, 1.0)), col)
    _referencia(os.path.join(tmp, "pneus_topo.obj"), "PNEU no topo do curso",
                _material("REF_PNEU_TOPO", (0.9, 0.2, 0.1, 0.35)), col, esconde=True)
    _referencia(os.path.join(tmp, "corte_automatico.obj"), "CORTE AUTOMATICO",
                _material("REF_CORTE", (0.2, 0.5, 1.0, 0.5)), col, esconde=True)
    bpy.ops.file.pack_all()
    txt = bpy.data.texts.new("EXPORTAR.py")
    txt.write(EXPORTAR % {"nome": NOME_CORPO, "destino": info["destino"]})
    # a carroceria selecionada; vista com textura; o EXPORTAR aberto no Scripting
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    corpo.select_set(True)
    bpy.context.view_layer.objects.active = corpo
    for tela in bpy.data.screens:
        for area in tela.areas:
            for sp in area.spaces:
                if sp.type == "VIEW_3D":
                    sp.shading.type = "MATERIAL"
                    sp.clip_end = 1000.0
                elif sp.type == "TEXT_EDITOR":
                    sp.text = txt
    bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
    print("blend:", blend)


def ida_e_volta(modelo, saida, caixa):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ob = _importa(modelo)[0]
    ob.name = NOME_CORPO
    if caixa:
        x0, x1, y0, y1, z0, z1, dy = caixa
        n = 0
        for v in ob.data.vertices:
            x, y, z = v.co             # a malha fica no frame do .obj (o objeto leva o giro de 90°)
            if x0 < x < x1 and y0 < y < y1 and z0 < z < z1:
                v.co.y += dy
                n += 1
        print("movidos:", n)
    exec(EXPORTAR % {"nome": NOME_CORPO, "destino": saida.replace("\\", "/")}, {"__name__": "__main__"})


if __name__ == "__main__":
    try:
        import bpy
    except ImportError:
        bpy = None
    if bpy is None:
        main()
    else:
        argv = sys.argv[sys.argv.index("--") + 1:]
        if argv[0] == "--ida-e-volta":
            ida_e_volta(argv[1], argv[2], [float(x) for x in argv[3:10]])
        else:
            blender(argv[0], argv[1])
