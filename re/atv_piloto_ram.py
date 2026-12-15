"""
atv_piloto_ram.py
=================
Piloto do ATV do jogador num save state (dez/2026, conferência com a RAM,
irmão do moto_ram.py): o estado do grafo (rider+0x2d8, 0x186670), o ARSE
(rider+0x2f0), a origem (rider+0x300) e a pose que o grafo 0x18d5d0 montou.

O grafo: rider+0x36c -> +0xc = o objeto dos nós (vtable 0x56a018; o da
moto é a 0x569fc8), +8..+0x30 os 11 clipes, +0x7c o grafo, grafo+0x10 =
tabela dos nós (a 0 não é usada: nós 1..15 da tabela 0x54d460). Nó e slot
como na moto (+0xc / +0x10 os 2 slots, +0x14 o ativo, +0x28 o buffer, slot
[0] A, [1] B, [7] peso, [0x23] função). Saída = nó 15 (Blend_Out).

LOD: cada mistura tem um fator (holder +0x54..+0x70, o float em +4) que
multiplica o peso; vai no 'lod' (1 nos saves perto, 0.72 na largada da
CL01 com a câmera da introdução longe).

Máscara: todos os nós do ATV usam a do corpo (0x7f4718 +0x2c, a mesma da
moto). O ATV NÃO tem Mask_Base: no buffer os dedos e panos são lixo, e nas
matrizes locais do esqueleto (4x4 por osso, linhas = eixos, a 4ª = posição)
eles ficam FIXOS no TURN_CENTRE_SLOW quadro 0 (o atv_2rodas, direção toda
sem espelho, separa: os clipes mexem 3 panos até 5 cm no quadro 1). Esses
ossos (o 'fora') vêm das matrizes; os do corpo, do buffer do nó 15 (as
matrizes podem ser do quadro anterior).

Saves do Matheus (atv4-dados/savestates): atv_parado_vira, atv_empinando,
atv_2rodas, atv_ar_puxando, atv_mortal, atv_cl01_largada.

Uso: python re/atv_piloto_ram.py arquivo.p2s [...]            (mostra)
     python re/atv_piloto_ram.py --json tests/ref/ref_ram_atv.json arquivo.p2s [...]
"""
import sys, os, struct, json, math
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'tools'))
from ler_savestate import ler_ram

VEH = 0xc7eb00
OSSOS = 47
VTABLE_NOS = 0x56a018
MASCARAS = 0x7f4718              # +0x2c corpo
NOS = 16                          # 0 vazio, 1..15


def _mascara(ram, P, m):
    nb = struct.unpack_from('<I', ram, m)[0]
    w = P(m + 8)
    return [b for b in range(min(nb, OSSOS))
            if struct.unpack_from('<I', ram, w + 4 * (b >> 5))[0] >> (b & 31) & 1]


def _quat(R):
    """matriz do jogo (linhas = eixos x, y, z) -> quatérnio (x, y, z, w)"""
    m = np.array(R).T
    t = m.trace()
    if t > 0:
        s = math.sqrt(t + 1) * 2
        return [(m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s, (m[1, 0] - m[0, 1]) / s, 0.25 * s]
    i = int(np.argmax(np.diag(m)))
    j, k = (i + 1) % 3, (i + 2) % 3
    s = math.sqrt(1 + m[i, i] - m[j, j] - m[k, k]) * 2
    q = [0.0, 0.0, 0.0, (m[k, j] - m[j, k]) / s]
    q[i] = 0.25 * s
    q[j] = (m[j, i] + m[i, j]) / s
    q[k] = (m[k, i] + m[i, k]) / s
    return q


def _matrizes(ram, pose_buf):
    """as matrizes locais do esqueleto: acha pelo MAIN_CONTROL (identidade
    na posição do ROOT do jogo) e fica com as locais (osso 1 a < 1 cm do
    buffer; a última cópia é a do mundo). Todas as locais têm que concordar
    nos ossos fora da máscara."""
    alvo = np.array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0.961886, -0.412777, 1], dtype=np.float32)
    a = np.frombuffer(ram[:len(ram) // 64 * 64], dtype='<f4').reshape(-1, 16)
    with np.errstate(invalid='ignore'):
        ok = np.nonzero(np.all(np.abs(a - alvo) < 2e-4, axis=1))[0]
    locais = []
    for i in ok:
        base = int(i) * 64
        t1 = struct.unpack_from('<3f', ram, base + 0x40 + 0x30)
        if max(abs(x - y) for x, y in zip(t1, pose_buf[1][:3])) < 0.01:
            locais.append(base)
    if not locais:
        raise SystemExit('sem as matrizes locais do piloto')
    return locais


def _pesos(s, lod):
    """os pesos do 0x18d5d0 pelo estado (d, r, i, ar, vel = 0, 1, 2, 3, 6)
    vezes o LOD: nó -> peso (os nós de clipe ficam de fora)"""
    r2 = min(1.0, abs(max(-1.0, min(1.0, 2 * s[1]))))
    ia = abs(s[2])
    w14 = r2 / (r2 + ia) if r2 + ia > 0 else 0.0
    return {8: s[6] * lod, 9: s[3] * lod, 10: s[3] * lod, 11: s[6] * lod,
            12: r2 * lod, 13: ia * lod, 14: w14 * lod, 15: 0.0}


def _conferir_pesos(p2s, s, lod, nos):
    """cada mistura da RAM tem o peso do estado x LOD; quem passa direto
    (0x19c868) tem peso 0 ou 1"""
    for k, w in _pesos(s, lod).items():
        n = nos[k]
        if n['fn'] == '0x230b70':
            if abs(n['peso'] - w) > 1e-5 * max(1.0, abs(w)):
                raise SystemExit('%s: nó %d peso %.7g, pelo estado %.7g' % (p2s, k, n['peso'], w))
        elif n['fn'] == '0x19c868':
            if 0.0 < w < 1.0:
                raise SystemExit('%s: nó %d passa direto com peso %.7g' % (p2s, k, w))


def _buffers_atuais(ram, P, nos, corpo):
    """os buffers são da avaliação desses pesos? (cada mistura = a linha
    reta das entradas no peso dela). Na largada da CL01 não: o save caiu
    depois do 0x18d5d0 escrever os pesos e antes de calcular os buffers"""
    def ler_buf(k):
        b = nos[k]['buf']
        if b == 0:
            return None
        d = P(b + 8)
        return [struct.unpack_from('<3f', ram, d + 0x20 * o) + struct.unpack_from('<4f', ram, d + 0x20 * o + 0x10)
                for o in range(OSSOS)]
    conferiu = False
    for k in range(1, NOS):
        n = nos[k]
        if n['fn'] != '0x230b70':
            continue
        m, a, b = ler_buf(k), ler_buf(n['a']), ler_buf(n['b'])
        if m is None or a is None or b is None:
            continue
        w = n['peso']
        for o in corpo:
            qa, qb = a[o][3:], b[o][3:]
            sg = -1.0 if sum(x * y for x, y in zip(qa, qb)) < 0 else 1.0
            esp = [x + (y - x) * w for x, y in zip(a[o][:3], b[o][:3])] + \
                  [x + (sg * y - x) * w for x, y in zip(qa, qb)]
            if max(abs(x - y) for x, y in zip(esp, m[o])) > 1e-5:
                return False
        conferiu = True
    return conferiu


def ler(p2s):
    ram = ler_ram(p2s)
    rd = lambda a, f: struct.unpack_from('<' + f, ram, a)
    P = lambda a: rd(a, 'I')[0] & 0x1ffffff
    rider = P(P(VEH + 0x9d0) + 0xf4)
    s = list(rd(P(rider + 0x2d8), '18f'))
    v3 = lambda a: list(rd(a, '3f'))
    o = {'estado': s, 'arse': v3(rider + 0x2f0), 'origem': v3(rider + 0x300)}
    h = P(P(rider + 0x36c) + 0xc)
    if rd(h + 4, 'I')[0] != VTABLE_NOS:
        raise SystemExit('%s: rider+0x36c+0xc não é o objeto dos nós do ATV' % p2s)
    # fator de LOD de cada mistura (holder +0x54..+0x70, *(+4)): o 0x18d5d0
    # multiplica todos os pesos por ele (1 perto; 0.72 na largada da CL01)
    lods = [rd(P(h + 4 * k) + 4, 'f')[0] for k in range(0x15, 0x1d)]
    if max(lods) - min(lods) > 1e-6:
        raise SystemExit('%s: fatores de LOD diferentes por nó %s' % (p2s, lods))
    o['lod'] = lods[0]
    tab = P(P(h + 0x7c) + 0x10)
    nos = [None]
    for k in range(1, NOS):
        n = P(tab + 4 * k)
        sl = P(n + 0xc + 4 * rd(n + 0x14, 'I')[0])
        a, b = rd(sl, '2i')
        nos.append({'fn': hex(rd(sl + 0x8c, 'I')[0]), 'a': a, 'b': b,
                    'peso': rd(sl + 0x1c, 'f')[0], 'buf': P(n + 0x28)})
    corpo = _mascara(ram, P, P(P(MASCARAS) + 0x2c))
    _conferir_pesos(p2s, s, o['lod'], nos)
    o['buffers_atuais'] = _buffers_atuais(ram, P, nos, corpo)
    b15 = nos[15]['buf']
    if b15 == 0 or _mascara(ram, P, P(b15 + 0xc)) != corpo:
        raise SystemExit('%s: saída (nó 15) sem buffer ou com outra máscara' % p2s)
    d = P(b15 + 8)
    buf = [list(rd(d + 0x20 * b, '3f')) + list(rd(d + 0x20 * b + 0x10, '4f')) for b in range(OSSOS)]
    locais = _matrizes(ram, buf)
    fora = [b for b in range(OSSOS) if b not in corpo]
    pose = []
    for b in range(OSSOS):
        if b in corpo:
            pose.append(buf[b])
            continue
        vs = []
        for base in locais:
            ad = base + 0x40 * b
            R = [list(rd(ad + 16 * r, '3f')) for r in range(3)]
            vs.append(list(rd(ad + 0x30, '3f')) + _quat(R))
        if any(max(abs(x - y) for x, y in zip(v, vs[0])) > 1e-5 for v in vs):
            raise SystemExit('%s: as matrizes locais discordam no osso %d' % (p2s, b))
        pose.append(vs[0])
    o['pose'] = pose
    o['mascara_corpo'] = corpo
    o['nos'] = [None] + [{k: v for k, v in n.items() if k != 'buf'} for n in nos[1:]]
    ns = [math.sqrt(sum(x * x for x in q[3:])) for q in pose]
    if abs(pose[0][2] + 0.412777) > 1e-3 or min(ns) < 0.8 or max(ns) > 1.001:
        raise SystemExit('%s: a pose do nó 15 não parece uma pose' % p2s)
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
        o = ler(f)
        tudo[nome] = o
        if saida is None:
            print('==', nome)
            print('  estado ', [round(x, 4) for x in o['estado']])
            print('  arse %s origem %s' % ([round(x, 4) for x in o['arse']], [round(x, 4) for x in o['origem']]))
            print('  lod %.5f' % o['lod'])
            for k, n in enumerate(o['nos']):
                if n:
                    print('  nó %2d %-9s A %3d B %3d peso %.5f' % (k, n['fn'], n['a'], n['b'], n['peso'] if abs(n['peso']) < 1e3 else 0))
    if saida:
        # 9 dígitos = o float32 exato (o sinal de um estado perto de 0 espelha)
        arred = lambda x: float('%.9g' % x) if isinstance(x, float) else ([arred(y) for y in x] if isinstance(x, list) else ({k: arred(v) for k, v in x.items()} if isinstance(x, dict) else x))
        with open(saida, 'w') as fp:
            json.dump(arred(tudo), fp, indent=1)
        print('gravado', saida, ', '.join(tudo))
