extends RefCounted
## Rival pedindo o PreLoad (dez/2026). Porta do objeto do pré-pulo do piloto
## da IA (piloto+0x168, 0x20 bytes: construtor 0x350258, ligado no 0x3502c0,
## zera no 0x3506d0; passo 0x3502c8 -> 0x350460, só com o PreLoad Enable do
## veículo, params+0xccc). A rota marca a crista: o link do FIM do trecho
## (segmento +0x24) tem no bloco extra (+0x44 -> [0] limite mph, [1] carga) a
## carga; o rival escreve ela no 0x6f0 do veículo (car.pl_pendente) e o
## PreLoad do carro (carro_atv._preload, estado 0) solta na hora com
## min(carga, 1), sem precisar puxar e empurrar o analógico.
##
## Estados (+4):
##   0 olhando: só quando o trecho mudou neste passo (seguidor +0x54) ou logo
##     depois de pedir (+0xc): link do fim com bloco -> limpa o +0xc; carga >=
##     0.0001 -> guarda carga e link, 1;
##   1 indo: ainda no trecho do link e o tempo até o fim <= 0.2 s -> 2;
##   2 perto: <= 0.1 s -> guarda as rodas no chão (veículo+0x8a8), 3;
##   3 pedindo: escreve a carga no 0x6f0 quando o tempo <= dt (chegou) ou
##     mudou de trecho (e aí vai pro 4) e, antes disso, a cada passo em que
##     parte das rodas saiu do chão (0 < no chão < todas) com alguma no chão
##     no passo anterior;
##   4 zera o 0x6f0, liga o +0xc e volta pro 0.
## No 1 e no 2, saiu do trecho: carga 0 e volta pro 0.
## Tempo até o fim (0x350718): (1 - fração no comprimento) x comprimento do
## trecho na lateral do carro (0x3295a8 com DAT_00551558 = 1: lerp das
## bordas +0x80 / +0x84 pela fração na largura) / |v| (piloto+0x18 +0xa0).
##
## Na RAM (atv_cl01_largada, os 7 rivais parados no portão): estado 0,
## carga 0, +0xc = 1, +0x14 = o veículo. A CL01 tem 6 links com carga 1.0 (as
## cristas); o RX01, nenhum.

const T_1 := 0.2                # s: estado 1 -> 2
const T_2 := 0.1                # s: estado 2 -> 3
const CARGA_MIN := 0.0001

var est := 0                    # +4
var carga := 0.0                # +8
var recem := true               # +0xc: 1 no construtor e depois de pedir
var link := -1                  # +0x10: nó da linha do link do fim (o marcado)
var no_chao := 0                # +0x18: rodas no chão guardadas no 2 -> 3


## 0x3506d0 (piloto da IA zerando)
func zerar(car) -> void:
	est = 0
	carga = 0.0
	link = -1
	recem = true
	if car:
		car.pl_pendente = 0.0


## um passo (0x350460). no_fim = nó da linha no fim do trecho de agora,
## mudou = o trecho mudou neste passo, carga_fim = a do link do fim (< 0 =
## link sem bloco extra), t_fim = tempo até o fim do trecho
func passo(dt: float, car, no_fim: int, mudou: bool, carga_fim: float, t_fim: float) -> void:
	match est:
		0:
			if not (recem or mudou) or carga_fim < 0.0:
				return
			if carga_fim >= CARGA_MIN:
				carga = carga_fim
				est = 1
				link = no_fim
			recem = false
		1:
			if link != no_fim:
				carga = 0.0
				est = 0
			elif t_fim <= T_1:
				est = 2
		2:
			if link != no_fim:
				carga = 0.0
				est = 0
			elif t_fim <= T_2:
				no_chao = car.grounded
				est = 3
		3:
			var n: int = car.grounded
			var saindo := false
			if n >= 1 and n < car.wheels.size():
				saindo = no_chao > 0
			no_chao = n
			var chegou: bool = link != no_fim or t_fim <= dt
			if saindo or chegou:
				car.pl_pendente = carga
			if chegou:
				carga = 0.0
				est = 4
		4:
			car.pl_pendente = 0.0
			est = 0
			recem = true
