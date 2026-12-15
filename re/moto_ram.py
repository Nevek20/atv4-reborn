"""
moto_ram.py
===========
Piloto da moto do jogador num save state (dez/2026, Motos ciclo 2): o
estado do grafo (rider+0x2d8, 21 floats; o 18 é int), a mola do corpo
(ponteiro em rider+0x310: +0x10 âncora, +0x20 / +0x30 ponto agora e
anterior, +0x40 x, +0x50 u no mundo, +0x60 c, +0x70 saída), o ARSE
(rider+0x2f0), a origem (rider+0x300) e a pose que o grafo 0x18f1f8 montou.

O grafo: o objeto dos nós (0xa4 bytes, 0x18eb28) tem a vtable 0x569fc8 em
+4; +0x94 = o grafo, grafo+0x10 = tabela dos nós (21, tabela 0x54d538). Nó:
+0xc / +0x10 os 2 slots (um por quadro), +0x14 o ativo, +0x28 o buffer
(+8 dados: por osso [t.xyz, 1, q.xyzw], 0x20 bytes; +0xc máscara). Slot:
[0] A, [1] B (-1), [7] peso (ou o tempo do clipe), [0x23] a função
(0x22f230 clipe, 0x230b70 mistura, 0x19c868 passa A, 0x230430 Merge_Mask).
Os nós só calculam os ossos da máscara deles (0x7f4718 +0x2c o corpo, +0x20
dedos e panos no Mask_Base); o resto do buffer é lixo. A pose final = nó
18 (Blend_Out) no corpo + nó 19 (Mask_Base) nos dedos e panos (o nó 20
solta o buffer depois de usar). Os buffers dos nós do meio podem estar
reaproveitados (só o 18 e o 19 valem sempre).

Saves do Matheus (atv4-dados/savestates): moto_parado, moto_andando,
moto_virando (esquerda), moto_empinando, moto_voando.

Uso: python re/moto_ram.py arquivo.p2s [...]            (mostra)
     python re/moto_ram.py --json tests/ref/ref_ram_moto.json arquivo.p2s [...]
"""
import sys, os, struct, json, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'tools'))
from ler_savestate import ler_ram

VEH = 0xc7eb00
OSSOS = 47
VTABLE_NOS = 0x569fc8
MASCARAS = 0x7f4718              # +0x20 base (dedos, panos), +0x2c corpo


def _mascara(ram, P, m):
    nb = struct.unpack_from('<I', ram, m)[0]
    w = P(m + 8)
    return [b for b in range(min(nb, OSSOS))
            if struct.unpack_from('<I', ram, w + 4 * (b >> 5))[0] >> (b & 31) & 1]


def _grafo(ram, P):
    alvo = struct.pack('<I', VTABLE_NOS)
    i = ram.find(alvo)
    while i >= 0 and i % 4:
        i = ram.find(alvo, i + 1)
    if i < 0:
        raise SystemExit('sem o objeto dos nós da moto (vtable 0x%x)' % VTABLE_NOS)
    obj = i - 4
    tab = P(P(obj + 0x25 * 4) + 0x10)
    nos = []
    for k in range(21):
        n = P(tab + 4 * k)
        sl = P(n + 0xc + 4 * struct.unpack_from('<I', ram, n + 0x14)[0])
        a, b = struct.unpack_from('<2i', ram, sl)
        nos.append({'fn': hex(struct.unpack_from('<I', ram, sl + 0x8c)[0]), 'a': a, 'b': b,
                    'peso': struct.unpack_from('<f', ram, sl + 0x1c)[0], 'buf': P(n + 0x28)})
    return nos


def ler(p2s):
    ram = ler_ram(p2s)
    rd = lambda a, f: struct.unpack_from('<' + f, ram, a)
    P = lambda a: rd(a, 'I')[0] & 0x1ffffff
    c = P(VEH + 0x9d4)
    rider = P(P(VEH + 0x9d0) + 0xf4)
    rp = P(rider + 0x2d8)
    s = list(rd(rp, '21f'))
    s[18] = float(rd(rp + 0x48, 'i')[0])       # flag (int) do empinar
    m = P(rider + 0x310)
    v3 = lambda a: list(rd(a, '3f'))
    o = {
        'estado': s,
        'mola': {'ancora': v3(m + 0x10), 'x': v3(m + 0x40), 'u_mundo': v3(m + 0x50),
                 'c': v3(m + 0x60), 'saida': v3(m + 0x70)},
        'arse': v3(rider + 0x2f0), 'origem': v3(rider + 0x300),
        'corpo': {'v': v3(c + 0x90), 'modulo_v': rd(c + 0xe0, 'f')[0],
                  'direita': v3(c + 0xb0), 'cima': v3(c + 0xc0), 'frente': v3(c + 0xd0),
                  'direcao_3c4': rd(c + 0x3c4, 'f')[0], 'lean_378': rd(c + 0x378, 'f')[0],
                  'fora_chao_4e4': rd(c + 0x4e4, 'f')[0], 'acel_frente_704': rd(c + 0x704, 'f')[0],
                  'rodas_898': list(rd(c + 0x898, '2i'))},
    }
    g = P(MASCARAS)
    base = _mascara(ram, P, P(g + 0x20))
    corpo = _mascara(ram, P, P(g + 0x2c))
    nos = _grafo(ram, P)
    if nos[18]['buf'] == 0 or nos[19]['buf'] == 0 or nos[20]['fn'] != '0x230430':
        raise SystemExit('%s: grafo da moto sem o nó 18 / 19 / Merge_Mask' % p2s)
    b18, b19 = P(nos[18]['buf'] + 8), P(nos[19]['buf'] + 8)
    pose = []
    for b in range(OSSOS):
        d = b19 if b in base else b18
        pose.append(list(rd(d + 0x20 * b, '3f')) + list(rd(d + 0x20 * b + 0x10, '4f')))
    o['pose'] = pose
    o['mascara_base'] = base
    o['mascara_corpo'] = corpo
    o['nos'] = [{k: v for k, v in n.items() if k != 'buf'} for n in nos]
    # conferência: osso 0 (MAIN_CONTROL) em z -0.386 e |q| perto de 1 (a
    # mistura do jogo NÃO normaliza: |q| fica até uns 5% abaixo)
    ns = [math.sqrt(sum(x * x for x in q[3:])) for q in pose]
    if abs(pose[0][2] + 0.386442) > 1e-3 or min(ns) < 0.8 or max(ns) > 1.001:
        raise SystemExit('%s: a pose do nó 18 não parece uma pose' % p2s)
    if sorted(set(base) | set(corpo)) != list(range(OSSOS)) or set(base) & set(corpo):
        raise SystemExit('%s: máscaras não dividem os %d ossos' % (p2s, OSSOS))
    return o


if __name__ == '__main__':
    args = sys.argv[1:]
    saida = None
    if args and args[0] == '--json':
        saida = args[1]
        args = args[2:]
    tudo = {}
    for f in args:
        nome = os.path.basename(f).split('.')[0]
        nome = nome.split('-', 1)[1] if '-' in nome else nome
        o = ler(f)
        tudo[nome] = o
        if saida is None:
            print('==', nome)
            print('  estado ', [round(x, 4) for x in o['estado']])
            for k, v in o['mola'].items():
                print('  mola %-8s %s' % (k, [round(x, 4) for x in v]))
            print('  arse %s origem %s' % ([round(x, 4) for x in o['arse']], [round(x, 4) for x in o['origem']]))
            for k, v in o['corpo'].items():
                print('  %-15s %s' % (k, [round(x, 4) for x in v] if isinstance(v, list) else round(v, 4)))
            print('  máscara base', o['mascara_base'])
            for k, n in enumerate(o['nos']):
                print('  nó %2d %-9s A %3d B %3d peso %.4f' % (k, n['fn'], n['a'], n['b'], n['peso'] if abs(n['peso']) < 1e3 else 0))
    if saida:
        # 9 dígitos = o float32 exato (o s0 de 4.8e-7 do empinando espelha o
        # grafo: arredondado a 6 casas virava 0 e o ROOT errava 1 mm)
        arred = lambda x: float('%.9g' % x) if isinstance(x, float) else ([arred(y) for y in x] if isinstance(x, list) else ({k: arred(v) for k, v in x.items()} if isinstance(x, dict) else x))
        with open(saida, 'w') as fp:
            json.dump(arred(tudo), fp, indent=1)
        print('gravado', saida, ', '.join(tudo))
