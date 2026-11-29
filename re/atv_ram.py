"""
atv_ram.py
==========
Estado do ATV do jogador num save state (dez/2026, etapa 1b/1c): comandos
(corpo+0x36c..0x394), tempo no ar, Flip, giro no frame do corpo, escalas do
empinar (0x78c/0x790/0x794), Bicycling (0x72c..0x73c), curso das rodas e o
estado do piloto (rider+0x2d8). Saves do Matheus: atv_parado_vira,
atv_ar_puxando, atv_mortal, atv_empinando, atv_2rodas (atv4-dados).

Uso: python re/atv_ram.py arquivo.p2s [...]
"""
import sys, struct, zipfile, math
sys.path.insert(0, __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)), '..', 'tools'))
from ler_savestate import ler_ram
VEH = 0xc7eb00
def ler(p2s):
    ram = ler_ram(p2s)
    rd = lambda a, f: struct.unpack_from('<' + f, ram, a)
    P = lambda a: rd(a, 'I')[0] & 0x1ffffff
    c = P(VEH + 0x9d4)
    o = {}
    v = rd(c + 0x90, '3f'); w = rd(c + 0xa0, '3f')
    R = [rd(c + 0xb0 + 16 * i, '3f') for i in range(3)]   # direita, cima, frente
    dot = lambda a, b: sum(x * y for x, y in zip(a, b))
    o['v'] = v; o['|v|'] = rd(c + 0xe0, 'f')[0]
    o['w_local_graus'] = [round(math.degrees(dot(R[i], w)), 2) for i in range(3)]
    o['direita'] = [round(x, 4) for x in R[0]]; o['cima'] = [round(x, 4) for x in R[1]]; o['frente'] = [round(x, 4) for x in R[2]]
    nomes = ['dir_cru', 'dir', 'incl_cru', 'incl', 'acel_cru', 'acel', 'emb_cru', 'emb', 'freio_cru', 'freio']
    for k, n in enumerate(nomes):
        o[n] = round(rd(c + 0x36c + 4 * k, 'f')[0], 4)
    o['flags_394'] = hex(rd(c + 0x394, 'I')[0])
    o['rodas_chao_3c8'] = rd(c + 0x3c8, 'i')[0]
    o['frente_tras_3a0_3a4'] = rd(c + 0x3a0, '2i')
    o['ar_3d0'] = round(rd(c + 0x3d0, 'f')[0], 4); o['fora_chao_4e4'] = round(rd(c + 0x4e4, 'f')[0], 4)
    o['flip_tras_4f0'] = rd(c + 0x4f0, 'i')[0]; o['flip_frente_4f4'] = rd(c + 0x4f4, 'i')[0]
    o['empinando_700'] = rd(c + 0x700, 'i')[0]; o['acel_frente_704'] = round(rd(c + 0x704, 'f')[0], 3)
    o['esc_78c_790_794'] = [round(x, 4) for x in rd(c + 0x78c, '3f')]
    o['bici_72c_730'] = rd(c + 0x72c, '2i'); o['bici_t_lado_rampa'] = [round(x, 4) for x in rd(c + 0x734, '3f')]
    o['v_chao_418_440'] = [round(rd(c + 0x418, 'f')[0], 3), round(rd(c + 0x440, 'f')[0], 3)]
    o['marcha_2f0'] = rd(c + 0x2f0, 'i')[0]
    rodas = [P(c + 0x254 + 4 * i) for i in range(4)]
    o['curso_FL_RL_FR_RR'] = [round(rd(rr + 0xe8, 'f')[0] + rd(VEH + 0xab0 + 4 * i, 'f')[0], 4) for i, rr in enumerate(rodas)]
    o['roda_flags'] = [hex(rd(rr + 0x40, 'I')[0]) for rr in rodas]
    o['roda_contato_10c'] = [rd(rr + 0x10c, 'i')[0] for rr in rodas]
    rider = P(P(VEH + 0x9d0) + 0xf4)
    rp = P(rider + 0x2d8)
    o['piloto_rp'] = [round(x, 4) for x in rd(rp, '21f')]
    o['massa_e8'] = rd(c + 0xe8, 'f')[0]
    o['inercia'] = [rd(c + 0xf0, 'f')[0], rd(c + 0x104, 'f')[0], rd(c + 0x118, 'f')[0]]
    o['esterco_3bc'] = round(rd(c + 0x3bc, 'f')[0], 4)
    return o
if __name__ == '__main__':
    for f in sys.argv[1:]:
        print('==', f.split('/')[-1])
        for k, v in ler(f).items():
            print('  %-20s %s' % (k, v))
