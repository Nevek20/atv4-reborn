extends Node3D
## Cena principal do protótipo: monta mundo, chão, carro, câmera e HUD
## tudo por código, pra ficar fácil de ler e mexer.

# veículos do jogo: física (base + veículo), pontos, câmera e a pasta dos
# assets ("dir", com o pecas.json do gerar_buggies.py: modelo, peças, rodas).
# "id" é o nome no vehicles.xml (posição na lista do jogo, contando do 1).
# Os 3 primeiros ficam fixos (os testes usam --veh 0/1/2).
# "fp" = câmera do piloto [altura, distância, inclinação] em relação ao volante
# (car.gd FP_UP/FP_BACK/FP_PITCH), ajustada pelo Matheus carro a carro no jogo.
# ATVs: em relação ao meio das manoplas (medidas dele, dez/2026; inclinação 0.19).
# Trucks: números dele (out/2026); o do Chimera foi medido com o volante pela
# metade (tools/volante.py antigo, centro 1.4 cm mais baixo e 1.2 cm mais pra
# frente) e foi refeito pro mesmo olho com o centro novo (0.32, 0.47 -> 0.31, 0.46).
const VEHICLES := [
	{"name": "Renegade", "id": "BUGGY_10", "cams": "BuggyCamSet_10", "dir": "res://assets/carros/buggy_10",
		"data": "res://data/vehicles/buggy_10.xml", "points": "res://data/vehicles/buggy_10_points.bin", "fp": [0.39, 0.52, 0.00]},
	{"name": "Sphinx", "id": "BUGGY_04", "cams": "BuggyCamSet_04", "dir": "res://assets/carros/buggy_04",
		"data": "res://data/vehicles/buggy_04.xml", "points": "res://data/vehicles/buggy_04_points.bin", "fp": [0.35, 0.48, 0.00]},
	# Sphinx do speedrun, pela ficha da tela de opções do vídeo (0:00): pneu
	# DIRT PREMIUM; 269,9 HP = Drive_torque 1,08 x 250 (0x1f5e90), ou seja,
	# motor todo Prototype + câmbio Prototype (soma 1.0); 2204 lbs = 1,0 t
	# (BodyMass L2). Embreagem L2: na troca 2->3 do vídeo a velocidade para
	# 0,28 s (L2 dá 0,30, L1 0,40). O câmbio Prototype libera a relação final
	# custom (0.61; o Level0 de fábrica dá 0.45, vehicle_data.factory_tuning)
	{"name": "Sphinx speedrun", "id": "BUGGY_04", "cams": "BuggyCamSet_04", "dir": "res://assets/carros/buggy_04",
		"data": "res://data/vehicles/buggy_04.xml", "points": "res://data/vehicles/buggy_04_points.bin", "fp": [0.35, 0.48, 0.00],
		"livery": "pintura_speedrun.png", "tune": {"engine": 1.0, "mass": 1.0, "shift": 1.0, "final": 0.61, "tire": "DIRT_PREMIUM"},
		"so_jogador": true},             # NOSSO (referência do speedrun): rival não usa
	# os outros buggies, na ordem da lista do jogo (tools/gerar_buggies.py)
	{"name": "Mosquito", "id": "BUGGY_01", "cams": "BuggyCamSet_01", "dir": "res://assets/carros/buggy_01",
		"data": "res://data/vehicles/buggy_01.xml", "points": "res://data/vehicles/buggy_01_points.bin", "fp": [0.35, 0.46, 0.00]},
	{"name": "Inferno", "id": "BUGGY_02", "cams": "BuggyCamSet_02", "dir": "res://assets/carros/buggy_02",
		"data": "res://data/vehicles/buggy_02.xml", "points": "res://data/vehicles/buggy_02_points.bin", "fp": [0.37, 0.50, 0.00]},
	{"name": "Trident", "id": "BUGGY_03", "cams": "BuggyCamSet_03", "dir": "res://assets/carros/buggy_03",
		"data": "res://data/vehicles/buggy_03.xml", "points": "res://data/vehicles/buggy_03_points.bin", "fp": [0.37, 0.56, -0.06]},
	{"name": "Bulldog", "id": "BUGGY_05", "cams": "BuggyCamSet_05", "dir": "res://assets/carros/buggy_05",
		"data": "res://data/vehicles/buggy_05.xml", "points": "res://data/vehicles/buggy_05_points.bin", "fp": [0.27, 0.40, -0.08]},
	{"name": "Phantom", "id": "BUGGY_06", "cams": "BuggyCamSet_06", "dir": "res://assets/carros/buggy_06",
		"data": "res://data/vehicles/buggy_06.xml", "points": "res://data/vehicles/buggy_06_points.bin", "fp": [0.37, 0.44, -0.04]},
	{"name": "Kraken V8", "id": "BUGGY_07", "cams": "BuggyCamSet_07", "dir": "res://assets/carros/buggy_07",
		"data": "res://data/vehicles/buggy_07.xml", "points": "res://data/vehicles/buggy_07_points.bin", "fp": [0.35, 0.44, 0.00]},
	{"name": "McKenzies", "id": "BUGGY_08", "cams": "BuggyCamSet_08", "dir": "res://assets/carros/buggy_08",
		"data": "res://data/vehicles/buggy_08.xml", "points": "res://data/vehicles/buggy_08_points.bin", "fp": [0.37, 0.40, 0.02]},
	{"name": "Viper", "id": "BUGGY_09", "cams": "BuggyCamSet_09", "dir": "res://assets/carros/buggy_09",
		"data": "res://data/vehicles/buggy_09.xml", "points": "res://data/vehicles/buggy_09_points.bin", "fp": [0.25, 0.46, -0.10]},
	{"name": "Hurricane", "id": "BUGGY_11", "cams": "BuggyCamSet_11", "dir": "res://assets/carros/buggy_11",
		"data": "res://data/vehicles/buggy_11.xml", "points": "res://data/vehicles/buggy_11_points.bin", "fp": [0.37, 0.48, 0.00]},
	{"name": "Storm", "id": "BUGGY_12", "cams": "LanciaCam", "dir": "res://assets/carros/buggy_12",
		"data": "res://data/vehicles/buggy_12.xml", "points": "res://data/vehicles/buggy_12_points.bin", "fp": [0.33, 0.46, 0.00]},
]
# física: base da classe + o arquivo do veículo
const BASE_BUGGY := "res://data/vehicles/buggy_base.xml"
const BASE_TRUCK := "res://data/vehicles/truck_base.xml"     # Setup/VehicleParams/Truck/TRUCK.xml
# os 12 trucks na ordem da lista do jogo (tools/gerar_buggies.py --classe truck),
# nomes do menu do jogo (text/15205_en.txt). Ficam fora do VEHICLES pra os
# testes dos buggies não mudarem; o menu, o V e o print_tela usam frota()
const TRUCKS := [
	{"name": "Buccaneer", "id": "TRUCK_01", "cams": "TruckCamSet_01", "dir": "res://assets/carros/truck_01",
		"data": "res://data/vehicles/truck_01.xml", "points": "res://data/vehicles/truck_01_points.bin", "base": BASE_TRUCK, "fp": [0.36, 0.47, 0.00]},
	{"name": "Shockwave", "id": "TRUCK_02", "cams": "TruckCamSet_02", "dir": "res://assets/carros/truck_02",
		"data": "res://data/vehicles/truck_02.xml", "points": "res://data/vehicles/truck_02_points.bin", "base": BASE_TRUCK, "fp": [0.42, 0.49, 0.00]},
	{"name": "Shinto", "id": "TRUCK_03", "cams": "TruckCamSet_03", "dir": "res://assets/carros/truck_03",
		"data": "res://data/vehicles/truck_03.xml", "points": "res://data/vehicles/truck_03_points.bin", "base": BASE_TRUCK, "fp": [0.36, 0.47, 0.00]},
	{"name": "Jericho", "id": "TRUCK_04", "cams": "TruckCamSet_11", "dir": "res://assets/carros/truck_04",
		"data": "res://data/vehicles/truck_04.xml", "points": "res://data/vehicles/truck_04_points.bin", "base": BASE_TRUCK, "fp": [0.30, 0.47, -0.04]},
	{"name": "Punisher", "id": "TRUCK_05", "cams": "TruckCamSet_05", "dir": "res://assets/carros/truck_05",
		"data": "res://data/vehicles/truck_05.xml", "points": "res://data/vehicles/truck_05_points.bin", "base": BASE_TRUCK, "fp": [0.36, 0.47, 0.00]},
	{"name": "Panther", "id": "TRUCK_06", "cams": "TruckCamSet_06", "dir": "res://assets/carros/truck_06",
		"data": "res://data/vehicles/truck_06.xml", "points": "res://data/vehicles/truck_06_points.bin", "base": BASE_TRUCK, "fp": [0.36, 0.47, 0.00]},
	{"name": "Herbst Truggy", "id": "TRUCK_07", "cams": "TruckCamSet_07", "dir": "res://assets/carros/truck_07",
		"data": "res://data/vehicles/truck_07.xml", "points": "res://data/vehicles/truck_07_points.bin", "base": BASE_TRUCK, "fp": [0.40, 0.47, 0.00]},
	{"name": "Herbst TT", "id": "TRUCK_08", "cams": "TruckCamSet_08", "dir": "res://assets/carros/truck_08",
		"data": "res://data/vehicles/truck_08.xml", "points": "res://data/vehicles/truck_08_points.bin", "base": BASE_TRUCK, "fp": [0.48, 0.57, -0.04]},
	{"name": "Hammerhead", "id": "TRUCK_09", "cams": "TruckCamSet_09", "dir": "res://assets/carros/truck_09",
		"data": "res://data/vehicles/truck_09.xml", "points": "res://data/vehicles/truck_09_points.bin", "base": BASE_TRUCK, "fp": [0.44, 0.55, 0.00]},
	{"name": "Fireball", "id": "TRUCK_10", "cams": "TruckCamSet_10", "dir": "res://assets/carros/truck_10",
		"data": "res://data/vehicles/truck_10.xml", "points": "res://data/vehicles/truck_10_points.bin", "base": BASE_TRUCK, "fp": [0.32, 0.47, 0.00]},
	{"name": "Goliath", "id": "TRUCK_11", "cams": "TruckCamSet_11", "dir": "res://assets/carros/truck_11",
		"data": "res://data/vehicles/truck_11.xml", "points": "res://data/vehicles/truck_11_points.bin", "base": BASE_TRUCK, "fp": [0.30, 0.47, -0.04]},
	{"name": "Chimera", "id": "TRUCK_12", "cams": "TruckCamSet_12", "dir": "res://assets/carros/truck_12",
		"data": "res://data/vehicles/truck_12.xml", "points": "res://data/vehicles/truck_12_points.bin", "base": BASE_TRUCK, "fp": [0.31, 0.46, -0.02]},
	# bônus resgatado: a CHASSIS_Truck_04 está completa no jogo e nenhum carro
	# usa. É a Chevrolet Silverado pre-runner, carroceria original do Jericho;
	# no remake o "Lazarus" (nome escolhido pelo Matheus)
	# (texturas preRunnerTruck_*); peças de fábrica do Jericho (id TRUCK_04),
	# câmera TruckCamSet_04 (tools/gerar_buggies.py BONUS). Física NOSSA
	# (data/vehicles/lazarus.xml, nov/2026): cabine dupla mais pesada, V8 com
	# mais torque, câmbio mais longo, curso maior e traseira mais presa que o
	# Jericho (o truck_bonus.xml que o gerar_buggies escreve é a do Jericho)
	{"name": "Lazarus", "id": "TRUCK_04", "cams": "TruckCamSet_04", "dir": "res://assets/carros/truck_bonus",
		"data": "res://data/vehicles/lazarus.xml", "points": "res://data/vehicles/truck_bonus_points.bin",
		"base": BASE_TRUCK, "fp": [0.36, 0.47, 0.00], "bonus": true, "som": "res://som/loops/t13_silverado_chevy_53_vortec"},
]
# ATVs (nov/2026, etapa 1: o modelo e a física de hoje; tools/gerar_buggies.py
# --classe atv). Ficam fora do frota() (os testes da frota percorrem ela) até a
# física e o piloto do ATV fecharem: o jogo (menu, V, câmera) usa frota_jogo().
# Desligado o que é de carro (volante, painel, motor, luzes, fumaça) e o
# piloto (o do ATV é outro: etapa 3)
const BASE_ATV := "res://data/vehicles/atv_base.xml"      # Setup/VehicleParams/AtV/ATV.xml
# as nossas da cabine do buggy ficam desligadas no ATV (lanterna, farol,
# fumaça e motor tremendo valem: dez/2026, pedido do Matheus; o som do motor
# também, um motor do Engine Simulator por ATV: docs/som_motor.md)
const DESLIGAR_ATV := ["volante_nosso", "volante_gira", "volante_treme", "maos", "painel",
	"motor_anima"]
# ordem da lista do jogo (vehicles.xml FEOrder); o ATV_08 (Wildcat) é o
# ATVCompMap_A (com para-lamas)
const ATVS := [
	{"name": "Nomad 250", "id": "ATV_01", "cams": "ATVCamSet_Generic", "dir": "res://assets/carros/atv_01",
		"data": "res://data/vehicles/atv_01.xml", "points": "res://data/vehicles/atv_01_points.bin", "base": BASE_ATV,
		"atv": true, "fp": [0.49, 0.46, 0.19], "desligar": DESLIGAR_ATV},
	{"name": "Misfit 250", "id": "ATV_02", "cams": "ATVCamSet_Generic", "dir": "res://assets/carros/atv_02",
		"data": "res://data/vehicles/atv_02.xml", "points": "res://data/vehicles/atv_02_points.bin", "base": BASE_ATV,
		"atv": true, "fp": [0.49, 0.50, 0.19], "desligar": DESLIGAR_ATV},
	{"name": "Warthog 350", "id": "ATV_03", "cams": "ATVCamSet_Generic", "dir": "res://assets/carros/atv_03",
		"data": "res://data/vehicles/atv_03.xml", "points": "res://data/vehicles/atv_03_points.bin", "base": BASE_ATV,
		"atv": true, "fp": [0.49, 0.50, 0.19], "desligar": DESLIGAR_ATV},
	{"name": "Hawk 350", "id": "ATV_04", "cams": "ATVCamSet_Generic", "dir": "res://assets/carros/atv_04",
		"data": "res://data/vehicles/atv_04.xml", "points": "res://data/vehicles/atv_04_points.bin", "base": BASE_ATV,
		"atv": true, "fp": [0.49, 0.48, 0.19], "desligar": DESLIGAR_ATV},
	{"name": "Ikon 450", "id": "ATV_05", "cams": "ATVCamSet_Generic", "dir": "res://assets/carros/atv_05",
		"data": "res://data/vehicles/atv_05.xml", "points": "res://data/vehicles/atv_05_points.bin", "base": BASE_ATV,
		"atv": true, "fp": [0.49, 0.48, 0.19], "desligar": DESLIGAR_ATV},
	{"name": "Baron 450", "id": "ATV_06", "cams": "ATVCamSet_Generic", "dir": "res://assets/carros/atv_06",
		"data": "res://data/vehicles/atv_06.xml", "points": "res://data/vehicles/atv_06_points.bin", "base": BASE_ATV,
		"atv": true, "fp": [0.51, 0.50, 0.19], "desligar": DESLIGAR_ATV},
	{"name": "Wickeedo 500", "id": "ATV_07", "cams": "ATVCamSet_Generic", "dir": "res://assets/carros/atv_07",
		"data": "res://data/vehicles/atv_07.xml", "points": "res://data/vehicles/atv_07_points.bin", "base": BASE_ATV,
		"atv": true, "fp": [0.49, 0.48, 0.19], "desligar": DESLIGAR_ATV},
	{"name": "Wildcat 650", "id": "ATV_08", "cams": "ATVCamSet_Generic", "dir": "res://assets/carros/atv_08",
		"data": "res://data/vehicles/atv_08.xml", "points": "res://data/vehicles/atv_08_points.bin", "base": BASE_ATV,
		"atv": true, "fp": [0.49, 0.50, 0.19], "desligar": DESLIGAR_ATV},
	{"name": "Scorpion 650", "id": "ATV_09", "cams": "ATVCamSet_Generic", "dir": "res://assets/carros/atv_09",
		"data": "res://data/vehicles/atv_09.xml", "points": "res://data/vehicles/atv_09_points.bin", "base": BASE_ATV,
		"atv": true, "fp": [0.51, 0.50, 0.19], "desligar": DESLIGAR_ATV},
	{"name": "Samurai 650", "id": "ATV_10", "cams": "ATVCamSet_Generic", "dir": "res://assets/carros/atv_10",
		"data": "res://data/vehicles/atv_10.xml", "points": "res://data/vehicles/atv_10_points.bin", "base": BASE_ATV,
		"atv": true, "fp": [0.51, 0.50, 0.19], "desligar": DESLIGAR_ATV},
]
# motos (dez/2026, ciclo 1: modelo e física, com o equilíbrio do jogo
# 0x2138e8; o piloto Bike_Riding, garfo e balança vêm depois). Fora do
# frota() como os ATVs. Ordem = FEOrder do vehicles.xml
const BASE_BIKE := "res://data/vehicles/bike_base.xml"    # Setup/VehicleParams/Bike/Bike.xml
# + o para-lama aberto (NOSSO) até o garfo e a balança se mexerem (ciclo 2)
const DESLIGAR_MOTO := DESLIGAR_ATV + ["paralama_aberto"]
const MOTOS := [
	{"name": "Racoon 125", "id": "BIKE_01", "cams": "BikeCamSet_Generic", "dir": "res://assets/carros/bike_01",
		"data": "res://data/vehicles/bike_01.xml", "points": "res://data/vehicles/bike_01_points.bin", "base": BASE_BIKE,
		"desligar": DESLIGAR_MOTO},
	{"name": "Seismo 250", "id": "BIKE_02", "cams": "BikeCamSet_Generic", "dir": "res://assets/carros/bike_02",
		"data": "res://data/vehicles/bike_02.xml", "points": "res://data/vehicles/bike_02_points.bin", "base": BASE_BIKE,
		"desligar": DESLIGAR_MOTO},
	{"name": "Trailhog 250", "id": "BIKE_03", "cams": "BikeCamSet_Generic", "dir": "res://assets/carros/bike_03",
		"data": "res://data/vehicles/bike_03.xml", "points": "res://data/vehicles/bike_03_points.bin", "base": BASE_BIKE,
		"desligar": DESLIGAR_MOTO},
	{"name": "Vandal 300", "id": "BIKE_04", "cams": "BikeCamSet_Generic", "dir": "res://assets/carros/bike_04",
		"data": "res://data/vehicles/bike_04.xml", "points": "res://data/vehicles/bike_04_points.bin", "base": BASE_BIKE,
		"desligar": DESLIGAR_MOTO},
	{"name": "RAW 450", "id": "BIKE_05", "cams": "BikeCamSet_Generic", "dir": "res://assets/carros/bike_05",
		"data": "res://data/vehicles/bike_05.xml", "points": "res://data/vehicles/bike_05_points.bin", "base": BASE_BIKE,
		"desligar": DESLIGAR_MOTO},
	{"name": "Woodski 450", "id": "BIKE_06", "cams": "BikeCamSet_Generic", "dir": "res://assets/carros/bike_06",
		"data": "res://data/vehicles/bike_06.xml", "points": "res://data/vehicles/bike_06_points.bin", "base": BASE_BIKE,
		"desligar": DESLIGAR_MOTO},
	{"name": "Raider 450", "id": "BIKE_07", "cams": "BikeCamSet_Generic", "dir": "res://assets/carros/bike_07",
		"data": "res://data/vehicles/bike_07.xml", "points": "res://data/vehicles/bike_07_points.bin", "base": BASE_BIKE,
		"desligar": DESLIGAR_MOTO},
	{"name": "Phoenix 650", "id": "BIKE_08", "cams": "BikeCamSet_Generic", "dir": "res://assets/carros/bike_08",
		"data": "res://data/vehicles/bike_08.xml", "points": "res://data/vehicles/bike_08_points.bin", "base": BASE_BIKE,
		"desligar": DESLIGAR_MOTO},
	{"name": "Avenger 650", "id": "BIKE_09", "cams": "BikeCamSet_Generic", "dir": "res://assets/carros/bike_09",
		"data": "res://data/vehicles/bike_09.xml", "points": "res://data/vehicles/bike_09_points.bin", "base": BASE_BIKE,
		"desligar": DESLIGAR_MOTO},
	{"name": "Guv'nor 650", "id": "BIKE_10", "cams": "BikeCamSet_Generic", "dir": "res://assets/carros/bike_10",
		"data": "res://data/vehicles/bike_10.xml", "points": "res://data/vehicles/bike_10_points.bin", "base": BASE_BIKE,
		"desligar": DESLIGAR_MOTO},
	# bônus resgatados (NOSSO, dez/2026, o Matheus escolheu): CHASSIS_Bike_01
	# e 02 (nomes em crc no archive), motos inteiras que nenhum veículo usa,
	# com plásticos, banco e escape na malha do quadro (nada em comum com os
	# quadros de hoje: motos cortadas). Pintura pronta do Generic
	# (MXBikeFairing: vermelha 2 e azul 8, a outra como resgatada). Nome,
	# moto de verdade e física NOSSOS: Stinger 125 = Honda CR125R 2005 (a
	# Racoon com o peso da Honda), Cyclone 250 = Yamaha YZ250F 2006 (a
	# Trailhog, a 250 4 tempos do jogo, com o peso e a potência da Yamaha);
	# data/vehicles/stinger.xml e cyclone.xml (o bike_bonus_0N.xml que o
	# gerar_buggies escreve é a física da moto base); tools/gerar_buggies.py BONUS
	{"name": "Stinger 125", "id": "BIKE_01", "cams": "BikeCamSet_Generic", "dir": "res://assets/carros/bike_bonus_01",
		"data": "res://data/vehicles/stinger.xml", "points": "res://data/vehicles/bike_bonus_01_points.bin",
		"base": BASE_BIKE, "desligar": DESLIGAR_MOTO, "bonus": true, "som": "res://som/loops/b11_stinger_cr125r_2t"},
	{"name": "Cyclone 250", "id": "BIKE_03", "cams": "BikeCamSet_Generic", "dir": "res://assets/carros/bike_bonus_02",
		"data": "res://data/vehicles/cyclone.xml", "points": "res://data/vehicles/bike_bonus_02_points.bin",
		"base": BASE_BIKE, "desligar": DESLIGAR_MOTO, "bonus": true, "som": "res://som/loops/b12_cyclone_yz250f"},
]
var veh_idx := 0
# largada do RX_01: centro das 4 rodas e direção do carro nos 6 save states
# parados na largada (tests/ref/ref_ram_chao.json), passados pro remake por
# Terrain.do_jogo (jogo (580.8, z 1564.3), frente a -115.1° no jogo).
# É asfalto (COMMON_3 TARMAC), então ali a roda não treme.
const SPAWN_XZ := Vector2(540.3, 580.8)
const SPAWN_YAW := -154.9                 # graus, frente = +Z do carro
# pistas do treino livre (F4 troca e recarrega a cena; PISTA=cl01 abre direto;
# até ter o menu): as do catálogo (data/pistas/catalogo.json, tools/
# pistas_jogo.py) com o terreno gerado (tools/montar_pista.py). Largada: a
# medida na RAM quando tem (PISTAS); senão a pole do grid da pista
# (corrida.json, cStartPosition). Largada da CL_01 = centro das 4 rodas do
# atv_cl01_largada.p2s (jogo (832.3, z 2400.7), chão plano a 4.0 m, a altura
# do stream bate com a RAM a 0.1 mm). Ambiente = o Env do evento (catálogo):
# Supercross na CL_01 (o dos saves)
const PISTAS := {
	"rx01": {"spawn": SPAWN_XZ, "yaw": SPAWN_YAW},
	"cl01": {"spawn": Vector2(864.7, 832.33), "yaw": -89.1},
}
static var pista_atual := ""
static var _catalogo := {}
# o front-end (menu/frontend.gd) manda a escolha antes de abrir esta cena:
# {"veh": índice da frota_jogo(), "corrida": true começa a corrida, "voltas"}.
# Vazio (F5 no main.tscn, testes) = o treino livre de sempre
static var do_menu := {}
const FRONTEND := "res://menu/frontend.tscn"


## o catálogo das pistas do jogo: chave -> nível, nome, tipo, evento, env...
static func catalogo() -> Dictionary:
	if _catalogo.is_empty() and FileAccess.file_exists("res://data/pistas/catalogo.json"):
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/pistas/catalogo.json"))
		if j is Dictionary:
			_catalogo = j.get("pistas", {})
	return _catalogo


## a pista tem terreno gerado (dá pra andar nela)
static func tem_terreno(p: String) -> bool:
	return FileAccess.file_exists("res://assets/pista/terreno/%s_height.bin" % p)


## a pista desta cena: a do F4, senão PISTA=, senão o RX01; sem o terreno
## gerado (tools/montar_pista.py) volta pro RX01
static func pista() -> String:
	if pista_atual == "":
		pista_atual = OS.get_environment("PISTA").to_lower() if OS.has_environment("PISTA") else "rx01"
	if not (PISTAS.has(pista_atual) or catalogo().has(pista_atual)) or not tem_terreno(pista_atual):
		pista_atual = "rx01"
	return pista_atual


## nome da pista no jogo (texto do jogo em inglês)
static func nome_pista(p: String = "") -> String:
	var c: Dictionary = catalogo().get(p if p != "" else pista(), {})
	return "%s (%s)" % [c.get("nome", p), String(c.get("tipo", "")).to_lower()] if not c.is_empty() else p


## largada sem medida da RAM: a pole do grid (corrida.json); sem grid, o meio
## do terreno. [Vector2 xz do remake, yaw em graus]
func _largada_grid() -> Array:
	var arq := Terrain.dado("corrida.json", pista())
	if FileAccess.file_exists(arq):
		var d = JSON.parse_string(FileAccess.get_file_as_string(arq))
		if d is Dictionary and not d.get("grid", []).is_empty():
			var g: Dictionary = d.grid[0]
			var p := Terrain.do_jogo(Vector3(g.pos[0], g.pos[1], g.pos[2]))
			var dd := Terrain.dir_do_jogo(Vector3(g.dir[0], g.dir[1], g.dir[2]))
			return [Vector2(p.x, p.z), rad_to_deg(atan2(dd.x, dd.z))]
	return [Vector2(Terrain.Z0 * 0.5, Terrain.Z0 * 0.5), 0.0]


func spawn_xz() -> Vector2:
	return PISTAS[pista()].spawn if PISTAS.has(pista()) else _largada_grid()[0]


func spawn_yaw() -> float:
	return PISTAS[pista()].yaw if PISTAS.has(pista()) else _largada_grid()[1]

const Car := preload("res://carro/car.gd")
const Terrain := preload("res://pista/terrain.gd")
const Melhorias := preload("res://melhorias.gd")
const SomJogo := preload("res://som/som_jogo.gd")
const CameraPiloto := preload("res://camera/camera_piloto.gd")
const CameraOrbita := preload("res://camera/camera_orbita.gd")
const GuidaoLivre := preload("res://camera/guidao_livre.gd")
const Farol := preload("res://carro/visual/farol.gd")
const ObjetosRX01 := preload("res://pista/objetos_rx01.gd")
const Ceu := preload("res://pista/ceu.gd")
const ReporCarro := preload("res://pista/repor_carro.gd")

var car  # instância de car.gd (sem tipo estático de propósito: métodos próprios do script)
var cam: Camera3D
var hud: Label
var fps_label: Label                     # contador de FPS (F2 liga e desliga); F1 esconde o HUD
var hud_basico                           # menu/hud_basico.gd: marcha e velocidade (NOSSO, sem assets/hud)
var resultados                           # menu/resultados.gd: tela de resultados da corrida (PostRace.fex)
var fader                                # menu/fader.gd: tela preta da reposição do jogador
var repor_livre = null                   # pista/repor_carro.gd da queda no treino livre (com o fader)
var _resultado_visto := false            # já mostrou nesta chegada
var _resultado_t := 0.0                  # relógio da tabela (0x4c18e0: refaz a cada 2 s)
var hud_jogo                             # menu/hud_jogo.gd: o HUD do jogo (HUD_CIRCUIT.xml)
var hud_texto := true                    # F1: tudo -> só o HUD básico -> nada
var cam_mode := 0                        # 0 perto, 1 longe, 2 capô, 3 para-choque, 4 piloto
var terrain
var corrida                              # pista/corrida.gd (Enter começa, Backspace volta pro treino)
var objetos                              # objetos_rx01.gd (aviso() no HUD se faltar o assets/pista/rx01)
var ceu                                  # ceu.gd (null sem assets/pista/rx01/ceu)
var marcas                               # pista/marcas.gd (null sem assets/pista/<pista>/marcas.png)
var cam_piloto                           # camera_piloto.gd: efeitos de velocidade e olhar livre
# órbita da câmera de corrida pelo analógico direito / mouse (melhoria nossa,
# o Forza; camera_orbita.gd). false = só a câmera do jogo
var ORBITA := Melhorias.ligada("orbita")
var orbita = CameraOrbita.new()


func _ready() -> void:
	Terrain.usar_pista(pista())
	var rx01 := pista() == "rx01"
	_make_environment()
	terrain = Terrain.new()
	add_child(terrain)
	# casas, arquibancadas, placas, guard-rail, pedras, árvores... do evento
	# da pista (porta do jogo, objetos_rx01.gd; RX01 Rallycross, CL01
	# Supercross)
	objetos = ObjetosRX01.new()
	objetos.name = "Objetos"
	add_child(objetos)
	objetos.montar()
	# céu do jogo (SkyDome do Environment.xml: nuvens + montanhas, ceu.gd)
	# marcas de pneu no chão (pista/marcas.gd: 128 fitas pra todos os carros)
	var mc = preload("res://pista/marcas.gd").new()
	mc.name = "Marcas"
	if mc.montar(self, terrain):
		add_child(mc)
		marcas = mc
	else:
		mc.free()
	ceu = Ceu.new()
	ceu.name = "Ceu"
	add_child(ceu)
	if not ceu.montar():
		ceu.queue_free()
		ceu = null

	spawn_vehicle(clampi(int(do_menu.get("veh", 0)), 0, frota_jogo().size() - 1), spawn_point(), deg_to_rad(spawn_yaw()))
	# corrida em toda pista com data/pistas/<pista>/corrida.json (corrida.montar)
	corrida = preload("res://pista/corrida.gd").new()
	corrida.name = "Corrida"
	add_child(corrida)
	if not corrida.montar(self):
		corrida.queue_free()
		corrida = null
	elif int(do_menu.get("voltas", 0)) > 0:
		corrida.voltas = int(do_menu.voltas)        # Laps da Single Events

	cam = Camera3D.new()
	cam.far = 4000.0
	cam.near = 0.1
	cam.fov = 70.0
	add_child(cam)
	cam.current = true
	# a câmera é posta no _process a partir do carro interpolado
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.global_position = spawn_point() + Vector3(-8, 4, 0)
	# ordem de desenho dos efeitos transparentes pelo carro (efeitos/ordem_fx.gd,
	# NOSSO): a poeira e a água não trocam de ordem entre si e piscam
	add_child(preload("res://efeitos/ordem_fx.gd").new(self))

	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(16, 12)
	hud.add_theme_font_size_override("font_size", 18)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 6)
	layer.add_child(hud)
	fps_label = Label.new()
	fps_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	fps_label.offset_left = -420
	fps_label.offset_right = -16
	fps_label.offset_top = 12
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_label.add_theme_font_size_override("font_size", 18)
	fps_label.add_theme_color_override("font_outline_color", Color.BLACK)
	fps_label.add_theme_constant_override("outline_size", 6)
	layer.add_child(fps_label)
	hud_basico = preload("res://menu/hud_basico.gd").new(self)
	layer.add_child(hud_basico)
	hud_jogo = preload("res://menu/hud_jogo.gd").new()
	if hud_jogo.montar():
		layer.add_child(hud_jogo)
		layer.move_child(hud_jogo, 0)         # embaixo do texto de depuração e dos menus
	else:
		hud_jogo.free()
		hud_jogo = null
	# tela preta da reposição (fader da câmera do jogo), embaixo do HUD
	fader = preload("res://menu/fader.gd").new()
	layer.add_child(fader)
	layer.move_child(fader, 0)
	# ícones dos botões pelo aparelho usado (menu/botoes.gd, NOSSO)
	var botoes := preload("res://menu/botoes.gd").new()
	botoes.name = "Botoes"
	add_child(botoes)
	resultados = preload("res://menu/resultados.gd").new()
	if resultados.montar():
		resultados.tela_larga = Melhorias.ligada("tela_larga")   # NOSSO: caixas até a borda na tela larga
		layer.add_child(resultados)
		resultados.dono = self
		resultados.process_mode = Node.PROCESS_MODE_ALWAYS   # a pausa congela o resto
	else:
		resultados.free()
		resultados = null
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), fps_label.visible)
	_make_menu(layer)
	oficina = preload("res://menu/oficina.gd").new(self)   # O: pintura (provisório até ter a Garagem)
	layer.add_child(oficina)
	cam_piloto = CameraPiloto.new()
	cam_piloto.name = "CameraPiloto"
	add_child(cam_piloto)
	cam_piloto.car = car
	if corrida and bool(do_menu.get("corrida", false)):
		corrida.comecar.call_deferred()            # START RACE do front-end: com a introdução
	do_menu.erase("corrida")                       # o F4 recarrega a cena: sem largar de novo


## veio do front-end: Exit / Quit e o Esc do treino voltam pra ele (no jogo,
## os menus); sem ele (F5 no main.tscn) fica o treino livre / fecha
func voltar_menu() -> bool:
	if do_menu.is_empty() or not is_inside_tree():
		return false
	get_tree().paused = false
	do_menu = {}
	get_tree().change_scene_to_file.call_deferred(FRONTEND)
	return true


## buggies + trucks (menu, V, print_tela); os testes dos buggies usam só VEHICLES
static func frota() -> Array:
	return VEHICLES + TRUCKS


## a frota do jogo (menu, V, câmera): a de cima + os ATVs (ainda em obras)
static func frota_jogo() -> Array:
	return frota() + ATVS + MOTOS


## carro pronto pra entrar na cena (main, print_tela e testes da frota)
static func configurar(c, v: Dictionary) -> void:
	c.asset_dir = v.dir
	c.data_files = dados(v)
	c.points_file = v.points
	c.vehicle_id = v.id
	c.som_pasta = v.get("som", "")
	c.tune_override = v.get("tune", {})
	c.livery_file = v.get("livery", "pintura.png")
	if v.has("fp"):
		c.FP_UP = v.fp[0]
		c.FP_BACK = v.fp[1]
		c.FP_PITCH = v.fp[2]
	c.vehicle_name = "%s (%s)" % [v.name, v.id]
	if v.id.begins_with("TRUCK"):
		c.desligadas = Car.PENDENTES_TRUCK   # trucks: melhorias ligadas aos poucos
	c.desligadas = c.desligadas + v.get("desligar", [])


## arquivos de física do veículo: base da classe + o dele
static func dados(v: Dictionary) -> Array:
	return [v.get("base", BASE_BUGGY), v.data]


func spawn_vehicle(i: int, pos: Vector3, yaw: float) -> void:
	var manual := false
	if car != null:
		manual = car.manual
		car.queue_free()
	veh_idx = i
	var v: Dictionary = frota_jogo()[i]
	car = Car.new()
	configurar(car, v)
	car.cores_pintura = preload("res://carro/visual/pintura.gd").salvas(car.chave())   # oficina (só o jogador)
	car.piloto_escolhas = preload("res://carro/piloto/piloto_pintura.gd").salvas()
	car.pecas_escolhidas = preload("res://carro/dados/pecas.gd").salvas(car.chave())     # oficina, Upgrade
	car.terrain = terrain
	car.objetos = objetos
	if objetos:
		objetos.carro = car
	add_child(car)
	car.manual = manual
	# Tune & Setup (GearboxType): o câmbio escolhido vale ao montar; o M troca na hora (NOSSO)
	var gt := String(car.pecas_escolhidas.get("GearboxType", ""))
	if gt != "":
		car.manual = gt.ends_with("Manual")
	car.reset_to(pos, yaw)
	car.repor_queda.connect(_piloto_caido)
	gcams.clear()
	cam_ready = false


## o piloto está no chão há mais de 2 s (0x1833d8 -> 0x15bd28): na corrida
## a reposição do jogo (espera 0.3 s e a tela preta; sem efeito com uma
## andando). No treino livre (NOSSO, o jogo não tem) repõe no lugar, como o
## R, mas com a mesma espera e tela preta da corrida (repor_carro.gd; o
## Matheus pediu, dez/2026)
func _piloto_caido() -> void:
	if corrida and corrida.ia and corrida.ia.repor_jog:
		corrida.ia.pedir_repor_jogador()
		return
	if repor_livre == null or repor_livre.car != car:
		repor_livre = ReporCarro.new(car, _repor_no_lugar, func() -> Array: return [], Callable(), fader)
	repor_livre.pedir()


## treino livre: de pé no mesmo lugar (NOSSO)
func _repor_no_lugar() -> void:
	var p: Vector3 = car.global_position
	car.reset_to(Vector3(p.x, terrain.height_at(p.x, p.z) + 1.5, p.z), car.global_rotation.y)


## reposição da queda no treino livre (0x15c0e8 no passo, como o ia.gd faz
## com a da corrida); a corrida começando derruba a do treino
func _physics_process(dt: float) -> void:
	if repor_livre == null:
		return
	if (corrida and corrida.ia and corrida.ia.repor_jog) or repor_livre.car != car:
		repor_livre.terminar()
		repor_livre = null
		return
	if repor_livre.estado != 0:
		repor_livre.passo(dt)


## luz e névoa da pista (PORTA, nov/2026; docs Luz e névoa): o leitor do
## Environment.xml é o 0x1c15d8 (Lighting/InSun e InShadow: pares Ambient/Sun,
## Bantam, Rider/RiderSun, Vehicle/VehicleSun com Strength + Colour, Dir só no
## Sun; Fog: Start, End (sem End = DrawDistance Terrain), Density, Colour).
## No RX01: ambiente 0.66 x (0.92, 0.95, 0.96), sol 1.0 x (0.98, 0.97, 0.90),
## névoa linear de 87.5 m até 400 m na cor (0.48, 0.44, 0.42). O PS2 não tem
## tonemap: saída linear (o filmic do Godot achatava e clareava tudo)
const AMBIENTE_XML := "res://data/pistas/rx01/environment.xml"


static func ler_ambiente(caminho: String = AMBIENTE_XML) -> Dictionary:
	var out := {"ambiente": [0.66, Color(0.9231, 0.9525, 0.9647)], "sol": [1.0, Color(0.98, 0.9676, 0.9035)],
		"sol_dir": Vector3(0.396, -0.780, 0.483), "nevoa": [87.5, -1.0, Color(0.4784, 0.4367, 0.4221)],
		"terreno": 400.0}
	var x := XMLParser.new()
	if x.open(caminho) != OK:
		return out
	var pilha: Array[String] = []
	var cor_de := ""
	while x.read() == OK:
		if x.get_node_type() == XMLParser.NODE_ELEMENT_END:
			pilha.pop_back()
			continue
		if x.get_node_type() != XMLParser.NODE_ELEMENT:
			continue
		var nome := x.get_node_name()
		var dentro := "/".join(pilha)
		var a := {}
		for i in x.get_attribute_count():
			a[x.get_attribute_name(i)] = x.get_attribute_value(i)
		if dentro == "Root/Lighting/InSun" and nome in ["Ambient", "Sun"]:
			cor_de = "ambiente" if nome == "Ambient" else "sol"
			out[cor_de][0] = float(a.get("Strength", out[cor_de][0]))
		elif nome == "Colour" and dentro.begins_with("Root/Lighting/InSun/") and cor_de != "":
			if dentro.ends_with("Ambient") or dentro.ends_with("/Sun"):
				out[cor_de][1] = Color(float(a.R), float(a.G), float(a.B))
		elif nome == "Dir" and dentro == "Root/Lighting/InSun/Sun":
			out.sol_dir = Vector3(float(a.X), float(a.Y), float(a.Z))
		elif nome == "Fog" and dentro == "Root":
			out.nevoa[0] = float(a.get("Start", 87.5))
			out.nevoa[1] = float(a.get("End", -1.0))
		elif nome == "Colour" and dentro == "Root/Fog":
			out.nevoa[2] = Color(float(a.R), float(a.G), float(a.B))
		elif nome == "DrawDistance" and dentro == "Root":
			out.terreno = float(a.get("Terrain", 400.0))
		if not x.is_empty():
			pilha.append(nome)
	if out.nevoa[1] < 0.0:
		out.nevoa[1] = out.terreno           # 0x1c15d8: sem End vale o DrawDistance Terrain
	return out


func _make_environment() -> void:
	var amb := ler_ambiente(Terrain.dado("environment.xml", pista()))
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.36, 0.52, 0.74)
	sky_mat.sky_horizon_color = Color(0.78, 0.74, 0.66)
	sky_mat.ground_horizon_color = Color(0.62, 0.55, 0.45)
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = amb.ambiente[1]
	# o PS2 soma a luz na cor da tela e o Godot em linear: a força do XML vai
	# ^2.2 (a cor o Godot já converte). Ambiente 0.66 -> 0.40; sol 1.0 -> 1.0
	env.ambient_light_energy = pow(amb.ambiente[0], 2.2)
	if OS.has_environment("AMB_E"):              # diagnóstico: força da luz no Godot
		env.ambient_light_energy = float(OS.get_environment("AMB_E"))
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = amb.nevoa[2]
	env.fog_density = 1.0
	env.fog_depth_begin = amb.nevoa[0]
	env.fog_depth_end = amb.nevoa[1]
	env.fog_depth_curve = 1.0
	env.fog_sky_affect = 0.0                 # cúpulas do céu: Fog="0" (ceu.gd)

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.basis = Basis.looking_at(Terrain.dir_do_jogo(amb.sol_dir))
	sun.light_color = amb.sol[1]
	sun.light_energy = pow(amb.sol[0], 2.2)
	if OS.has_environment("SOL_E"):
		sun.light_energy = float(OS.get_environment("SOL_E"))
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 150.0
	add_child(sun)


func spawn_point() -> Vector3:
	var p := spawn_xz()
	return Vector3(p.x, terrain.height_at(p.x, p.y) + 1.5, p.y)


func _input(event: InputEvent) -> void:
	# Tab antes da interface (senão a lista usa o Tab pra trocar de foco)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_TAB or (menu.visible and event.physical_keycode == KEY_ESCAPE):
			_toggle_menu()
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_F1:
				# tudo -> só marcha e velocidade -> nada (os testes de print põem
				# hud.visible = false e somem os dois)
				if hud.visible and hud_texto:
					hud_texto = false
					hud.text = ""
				elif hud.visible:
					hud.visible = false
				else:
					hud.visible = true
					hud_texto = true
					_hud_t = 0.0
			KEY_F2:
				fps_label.visible = not fps_label.visible
				# mede o tempo de desenho na CPU e na GPU (só com o F2 ligado)
				RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), fps_label.visible)
			KEY_F3:
				_troca_cpp()
			KEY_F4:
				_troca_pista()
			KEY_V:                      # (era o C; o C virou manobra nas setas, o Matheus pediu)
				_troca_camera()
			KEY_G:
				cam_piloto.ligado = not cam_piloto.ligado
			KEY_O:
				oficina.abrir()
			KEY_R:
				if corrida and corrida.botao_repor():
					return              # na corrida: o botão de reposição do jogo
				var p: Vector3 = car.global_position
				car.reset_to(Vector3(p.x, terrain.height_at(p.x, p.z) + 1.5, p.z), car.global_rotation.y)
				reset_camera()
			KEY_T:
				car.reset_to(spawn_point(), deg_to_rad(spawn_yaw()))
				car.limpar_sujeira()        # recomeço da corrida: o jogo zera (0x223db0)
				reset_camera()
			KEY_ENTER, KEY_KP_ENTER:
				if _continuar_resultados():
					return
				if corrida:
					corrida.comecar()
			KEY_BACKSPACE:
				if corrida:
					corrida.parar()
			KEY_F:
				car.flip_model()
			KEY_B:
				car.trocar_volante()
			KEY_N:
				AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
			KEY_H:
				Farol.ligado = not Farol.ligado
			# ajuste ao vivo da câmera do piloto (1/2 altura, 3/4 distância,
			# 5/6 inclinação, 7/8 campo de visão); os valores aparecem no HUD
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
				if cam_mode == 4:
					_ajusta_piloto(event.physical_keycode)
			# ajuste ao vivo do painel (9/0 desce/sobe, -/= esquerda/direita, 1 cm)
			KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL:
				if cam_mode == 4 and car.painel:
					car.painel.mover({KEY_9: Vector2(0, -0.01), KEY_0: Vector2(0, 0.01),
						KEY_MINUS: Vector2(-0.01, 0), KEY_EQUAL: Vector2(0.01, 0)}[event.physical_keycode])
			KEY_ESCAPE:
				if not abrir_pausa() and not voltar_menu():
					get_tree().quit()       # fora da corrida o Esc fecha o jogo (vindo do menu, volta pra ele)
	# controle: Select troca a câmera (o A é a embreagem, car.gd, e pula a introdução)
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_BACK:
		_troca_camera()
	# A pula a introdução e a descida da câmera (o X do PS2, como no jogo)
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A \
			and corrida and corrida.pode_pular():
		corrida.comecar()
	# Start / A na tela de resultados: Continue; Start na corrida: pausa
	if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_START, JOY_BUTTON_A]:
		if not _continuar_resultados() and event.button_index == JOY_BUTTON_START:
			abrir_pausa()
	# olhar livre na câmera do piloto e órbita nas de corrida: botão direito
	# do mouse apertado
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		cam_piloto.mouse_botao(event.pressed and cam_mode == 4)
		orbita.mouse_botao(event.pressed and cam_mode <= 1 and ORBITA)
		guidao_livre.mouse_botao(event.pressed and _guidao_gira())
	elif event is InputEventMouseMotion and cam_mode == 4:
		cam_piloto.mouse_arrasto(event.relative)
	elif event is InputEventMouseMotion and _guidao_gira():
		guidao_livre.mouse_arrasto(event.relative)
	elif event is InputEventMouseMotion and cam_mode <= 1:
		orbita.mouse_arrasto(event.relative)


## câmera do guidão do ATV com o olhar livre (NOSSO)
func _guidao_gira() -> bool:
	return cam_leve and cam_mode == 2 and GUIDAO_LIVRE


func _troca_camera() -> void:
	# ATV e moto: perto, longe, guidão (a do jogo) e para-choque; a nossa do
	# piloto (4) é só dos buggies e trucks (o Matheus, dez/2026: a primeira
	# pessoa do ATV é a do guidão do jogo, melhorada)
	cam_mode = (cam_mode + 1) % (4 if cam_leve else 5)
	orbita.reiniciar()


# ------------------------------------------------------------ menu de carros
var oficina                              # menu/oficina.gd (pintura do carro)
var menu                                 # menu/selecao.gd (Tab: uma aba por classe)


func _make_menu(layer: CanvasLayer) -> void:
	menu = preload("res://menu/selecao.gd").new()
	menu.montar(frota_jogo())
	menu.escolheu.connect(func(i: int): _swap_vehicle(i); _toggle_menu())
	layer.add_child(menu)


func _toggle_menu() -> void:
	if menu.visible:
		menu.fechar()
	else:
		menu.abrir(veh_idx)


func _swap_vehicle(i: int) -> void:
	if corrida:
		corrida.parar()          # trocar de carro no meio volta pro treino
	var p: Vector3 = car.global_position
	spawn_vehicle(i, Vector3(p.x, terrain.height_at(p.x, p.z) + 1.5, p.z), car.global_rotation.y)


## monta o mesmo carro de novo no lugar (oficina: peças novas mudam a física)
func remontar_carro() -> void:
	_swap_vehicle(veh_idx)


func _ajusta_piloto(k: int) -> void:
	match k:
		KEY_1: car.FP_UP -= 0.02
		KEY_2: car.FP_UP += 0.02
		KEY_3: car.FP_BACK -= 0.02
		KEY_4: car.FP_BACK += 0.02
		KEY_5: car.FP_PITCH -= 0.02
		KEY_6: car.FP_PITCH += 0.02
		KEY_7: car.FP_FOV -= 2.0
		KEY_8: car.FP_FOV += 2.0
	car.update_eye()


var _hud_t := 0.0


func _process(delta: float) -> void:
	if car == null:
		return
	_update_camera(delta)
	if ceu:
		ceu.seguir(cam, delta)
	if fps_label.visible:
		var f := Engine.get_frames_per_second()
		fps_label.text = "%d FPS" % f + _medidor(delta)
		fps_label.add_theme_color_override("font_color",
			Color(0.5, 1, 0.5) if f >= 55 else (Color(1, 0.9, 0.3) if f >= 30 else Color(1, 0.4, 0.4)))
	_passo_resultados()
	var mostra_hud: bool = hud.visible and not (corrida and corrida.pode_pular()) \
		and not (resultados and resultados.visible)
	if hud_jogo:
		# o HUD do jogo vale em todas as câmeras, como no PS2
		hud_jogo.visible = mostra_hud
		if mostra_hud:
			hud_jogo.atualizar(delta, car, corrida)
		hud_basico.atualizar(delta, car, false)
	else:
		hud_basico.atualizar(delta, car, mostra_hud and cam_mode <= 1)
	if not hud.visible or not hud_texto:
		return
	# CPU: o texto grande do HUD 10x por segundo (era a cada quadro)
	_hud_t -= delta
	if _hud_t > 0.0:
		return
	_hud_t = 0.1
	var kmh: float = car.linear_velocity.length() * 3.6
	var fp := ""
	if cam_mode == 4:
		fp = "\n\npiloto: altura %.2f (1/2)  distância %.2f (3/4)  inclinação %.2f (5/6)  campo de visão %.0f° (7/8)  efeitos %s (G)" % [
			car.FP_UP, car.FP_BACK, car.FP_PITCH, car.FP_FOV, "ligados" if cam_piloto.ligado else "desligados"]
		if car.painel:
			fp += "\npainel: lado %+.2f (-/=)  altura %+.2f (9/0)" % [car.painel.ajuste.x, car.painel.ajuste.y]
	hud.text = "%d km/h   %d mph\nmarcha %s   %d rpm   câmbio %s   sujeira %d%%%s\nfísica: %s\n\nW/S ou setas: acelerar/frear (parado, segurar S = ré)   A/D: virar   Espaço ou A: embreagem (toque virando e acelerando = Clutch Turn)\nM: câmbio auto/manual   E/Q: sobe/desce marcha   R: desvirar   T: voltar pro início   Enter: corrida (5 voltas)   Backspace: treino livre\nV ou Select: câmera (%s)%s   Tab: menu de veículos   J/K/L ou Z/X/C: manobras   O: pintura   F: girar o modelo   B: volante (%s)   N: som %s   H: farol %s   F1: HUD (tudo / só o do jogo / nada)   F2: FPS   F3: C++ liga/desliga   F4: pista (%s)   Esc: sair" % [
		int(kmh), int(kmh / 1.609), car.gear_label(), int(car.rpm), "MANUAL" if car.manual else "AUTO", int(car.sujeira_nivel * 100.0), (" (%s)" % car.sujeira.aviso if car.sujeira and car.sujeira.aviso != "" else ("" if car.sujeira else " (sem assets/efeitos: rode o fx_jogo)")), car.vehicle_name, CAM_NAMES[cam_mode],
		" (analógico direito ou botão direito do mouse: girar em volta do carro)" if ORBITA and cam_mode <= 1 else "", car.volante_estilo if car.sw_malha else "do jogo", ("mudo" if AudioServer.is_bus_mute(0) else (car.som.pasta.get_file() if car.som else "sem loops")),
		("ligado" if Farol.ligado else "desligado") if (car.farol or (car.luzes and car.luzes.faces.farol > 0)) else "(sem farol no modelo)", nome_pista()]
	hud.text += fp
	var aviso_som: String = SomJogo.aviso()
	if aviso_som != "":
		hud.text += "\n" + aviso_som
	if objetos and objetos.aviso() != "":
		hud.text += "\n" + objetos.aviso()
	if not car.faltando.is_empty():
		hud.text += "\nFALTANDO (o modelo fica sem a peça): %s. Rode o tools/montar_assets.py --so carros e abra o Godot pra importar" % \
			", ".join(Array(car.faltando).map(func(p): return String(p).trim_prefix("res://")))
	hud.text += "\n\nchão: " + _chao()


## material do chão embaixo de cada roda (FE FD TE TD), o WheelJitter, o
## atrito do pneu e o Damping (arrasto do chão) nele
func _chao() -> String:
	var o: Array = car.jit_order
	if o.size() != 4:
		return "?"
	var out := []
	for k in [[0, "FE"], [2, "FD"], [1, "TE"], [3, "TD"]]:
		var w: Dictionary = car.wheels[o[k[0]]]
		out.append("%s %s (tremida %.1f, atrito %.2f, arrasto %.1f)%s" % [k[1], terrain.material_name(w.mat),
			terrain.wheel_jitter(w.mat, car.surface_jitter), w.mu, w.amort, "" if w.hit else " no ar"])
	return "   ".join(out)


const GameCamera := preload("res://camera/game_camera.gd")
const CAM_XML := "res://data/cameras.xml"
const CAM_NAMES := ["perto", "longe", "capô", "para-choque", "piloto"]
# CameraSet Type="Light" (ATV, moto): no xml 14837 o On_Hood não é do
# jogador e o Handlebars é (MountOnHandlebars, mRenderPOV 1): o 2 deles é a
# do guidão (até dez/2026 ficava fora do V, com o sinal da inclinação trocado)
var cam_leve := false
var _fp_compensa := 0.0                 # ATV: ângulo extra da câmera (rad, + = olha pra baixo)
# a do guidão olha um pouco pra baixo empinando e pra cima no endo, e mostra
# as luvas nas manoplas (NOSSO)
var GUIDAO_OLHA := Melhorias.ligada("guidao_olha")
var LUVAS_GUIDAO := Melhorias.ligada("luvas_guidao")
# e gira com o mouse (botão direito) ou o analógico direito até antes do corte
# das luvas aparecer (NOSSO, camera/guidao_livre.gd)
var GUIDAO_LIVRE := Melhorias.ligada("guidao_livre")
var guidao_livre = GuidaoLivre.new()
var _luvas := false                     # câmera do guidão com as luvas
# a borda do corte das luvas entrou na tela mesmo assim (manobra: as mãos
# saem do guidão e as pernas chegam a 16 cm da câmera): as luvas somem, como
# o jogo esconde o piloto nessa câmera, e voltam com a borda a FOLGA da beira
var _luvas_some := false
var _luvas_motivo := ""          # por que sumiram (diagnóstico: corte na tela / plano de perto)
var gcams := []                           # câmeras do jogo, uma por modo (0..3)
var cam_ready := false
# a câmera do piloto não existe no jogo; tremer igual à do capô é melhoria nossa
var TREMIDA_PILOTO := Melhorias.ligada("tremida_piloto")
var jit_piloto
var jit_acc := 0.0                        # passos de 1/60 das câmeras presas
var cam_queda = null                      # FollowOrbitNear no corpo do piloto caído (entrada 15)


func _make_cameras() -> void:
	var cs: String = frota_jogo()[veh_idx].cams
	cam_leve = GameCamera.tipo_do_set(CAM_XML, cs) == "Light"
	if cam_leve and cam_mode == 4:      # vinha da do piloto de um buggy: a do guidão
		cam_mode = 2
	gcams = [
		GameCamera.load_set(CAM_XML, cs, "FollowOrbitNear"),
		GameCamera.load_set(CAM_XML, cs, "FollowOrbitFar"),
		GameCamera.load_set(CAM_XML, cs, "MountOnHandlebars" if cam_leve else "MountOnHood"),
		GameCamera.load_set(CAM_XML, cs, "MountOnFront"),
	]


## normal = false: sem a normal do chão (4 alturas do terreno), que só entra
## no passo de 60 Hz das câmeras de corrida (game_camera._step)
func cam_state(normal := true) -> Dictionary:
	# transform interpolado: é o que aparece na tela (física roda a 50 Hz)
	var xf: Transform3D = car.get_global_transform_interpolated()
	var b := xf.basis.orthonormalized()
	var tp: Vector3 = xf * car.corpo(Vector3.ZERO)   # origem do modelo
	var v: Vector3 = car.linear_velocity
	return {
		"tp": tp, "basis": b, "vel": v, "v_f": v.dot(b.z),
		"speed": v.length(), "chao": car.jitter_chao, "batida": car.batida,
		"air_time": car.air_time, "grounded": car.grounded,
		"ground_n": ground_normal(tp.x, tp.z) if normal else Vector3.UP,
	}


## CPU: alguma das 2 câmeras de corrida vai dar passo neste quadro? A mesma
## conta do GameCamera.update (acc += minf(delta, 0.25); passo se >= STEP).
## A 200 FPS 3 de cada 4 quadros não têm passo e não precisam da normal
func _algum_passo(delta: float) -> bool:
	for i in 2:
		if gcams[i].acc + minf(delta, 0.25) >= GameCamera.STEP:
			return true
	return false


func ground_normal(x: float, z: float) -> Vector3:
	var e := 0.5
	return Vector3(terrain.height_at(x - e, z) - terrain.height_at(x + e, z), 2.0 * e,
		terrain.height_at(x, z - e) - terrain.height_at(x, z + e)).normalized()


## F3: liga/desliga a física, o visual e o som em C++ em todos os carros, na
## hora (comparar o F2 no mesmo lugar). Sem a biblioteca não faz nada.
## F4: próxima pista do catálogo (só as com o terreno gerado) e recarrega a cena
func _troca_pista() -> void:
	var nomes: Array = catalogo().keys()
	if nomes.is_empty():
		nomes = PISTAS.keys()
	var i := nomes.find(pista())
	for k in range(1, nomes.size() + 1):
		var n: String = nomes[(i + k) % nomes.size()]
		if tem_terreno(n):
			if n != pista():
				pista_atual = n
				if not do_menu.is_empty():
					do_menu.veh = veh_idx          # o carro de agora (o Tab pode ter trocado)
				get_tree().reload_current_scene()
			return


func _troca_cpp() -> void:
	var Base := preload("res://carro/camadas/carro_base.gd")
	if not Base.cpp_carregou():
		return
	Base.usar_cpp = not Base.usar_cpp
	var carros: Array = [car]
	if corrida and corrida.ia:
		for r in corrida.ia.rivais:
			carros.append(r.car)
	for c in carros:
		if is_instance_valid(c) and c.has_method("liga_cpp"):
			c.liga_cpp()
	if corrida and corrida.ia:
		corrida.ia.liga_cpp()


## linha do C++ no F2
func _cpp_txt() -> String:
	var Base := preload("res://carro/camadas/carro_base.gd")
	if not Base.cpp_carregou():
		return "C++: NÃO CARREGOU (falta a biblioteca em bin/ ou o Godot recusou: veja o Output)"
	return "C++: %s (%s)   F3 liga/desliga" % ["ligado" if Base.usar_cpp else "DESLIGADO",
		ClassDB.class_call_static("FisicaCarro", "versao")]


## F2: onde vai o tempo do quadro (média de 0.5 s). process = o monitor do
## Godot (o quadro todo), física = um passo de 50 Hz (os carros), desenho =
## CPU montando e GPU desenhando, chamadas = draw calls do quadro
var _med := {"n": 0, "t": 0.0, "proc": 0.0, "fis": 0.0, "cpu": 0.0, "gpu": 0.0, "txt": ""}
func _medidor(delta: float) -> String:
	var vp := get_viewport().get_viewport_rid()
	_med.n += 1
	_med.t += delta
	_med.proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	_med.fis += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	_med.cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	_med.gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	if _med.t >= 0.5:
		var n: float = _med.n
		var rivais: int = corrida.ia.rivais.size() if corrida and corrida.ia else 0
		_med.txt = "\nquadro %.2f ms   (Godot: process %.2f ms)\nfísica %.2f ms por passo de 50 Hz\ndesenho CPU %.2f ms   GPU %.2f ms\nchamadas %d   objetos %d   rivais %d\n" % [
			_med.t / n * 1000.0, _med.proc / n, _med.fis / n, _med.cpu / n, _med.gpu / n,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), rivais] + _cpp_txt()
		_med.n = 0
		_med.t = 0.0
		_med.proc = 0.0
		_med.fis = 0.0
		_med.cpu = 0.0
		_med.gpu = 0.0
	return _med.txt


## recomeço da corrida (Enter): carro no lugar, sujeira e câmeras zeradas,
## cercas e fardos de volta (o objetos_rx01 é montado de novo)
func recomecar(pos: Vector3, yaw: float) -> void:
	if objetos:
		objetos.queue_free()
		objetos = ObjetosRX01.new()
		objetos.name = "ObjetosNovo"
		add_child(objetos)
		objetos.montar()
		car.objetos = objetos
		objetos.carro = car
	car.reset_to(pos, yaw)
	car.limpar_sujeira()
	reset_camera()


func reset_camera() -> void:
	if cam_piloto:
		cam_piloto.car = car
		cam_piloto.reiniciar()
	orbita.reiniciar()
	if gcams.is_empty():
		_make_cameras()
	var s := cam_state()
	for g in gcams:
		if not g.mount:
			g.reset(s, terrain)
	cam_ready = true


## tudo do carro e o piloto à vista (introdução e câmera da queda)
func _mostrar_carro() -> void:
	car.model_root.visible = true
	if car.susp_vis:
		car.susp_vis.visible = true
	for w in car.wheels:
		if w.has("pivot"):
			w.pivot.visible = true
	if car.piloto:
		car.piloto.visible = true
		car.piloto.sem_cabeca = false
		car.piloto.so_fp(false)


func _update_camera(delta: float) -> void:
	if not cam_ready:
		reset_camera()
	if corrida and corrida.camera_intro(cam):
		_mostrar_carro()
		return
	# piloto no chão: a câmera da queda (0x3901c0 / 0x390298) no corpo dele;
	# de volta no carro, a normal ativada de novo (0x390350: reset)
	var sq: Dictionary = car.camera_queda() if car.has_method("camera_queda") else {}
	if not sq.is_empty():
		sq.ground_n = ground_normal(sq.tp.x, sq.tp.z)
		if cam_queda == null:
			cam_queda = GameCamera.load_set(CAM_XML, frota_jogo()[veh_idx].cams, "FollowOrbitNear")
			cam_queda.reset(sq, terrain)
			cam_queda.prender()
		cam_queda.update(delta, sq, terrain)
		_mostrar_carro()
		cam.near = 0.1
		cam_queda.apply(cam, sq.tp)
		return
	if cam_queda != null:
		cam_queda = null
		var s0 := cam_state()
		for g in gcams:
			if not g.mount:
				g.reset(s0, terrain)
	var s := cam_state(_algum_passo(delta))
	# as câmeras de órbita rodam sempre (como no jogo, trocar não dá tranco)
	for i in 2:
		gcams[i].update(delta, s, terrain)

	# MountOnFront fica dentro da carroceria (no ATV também: Z -0.2): o jogo não
	# desenha o veículo nela (xml 14837, On_Front mRenderVehicle="0"), rodas
	# junto (são peças do component map). Até nov/2026 as rodas ficavam e
	# apareciam na tela em 15 carros (Matheus)
	car.model_root.visible = cam_mode != 3
	if car.susp_vis:
		car.susp_vis.visible = cam_mode != 3
	for w in car.wheels:
		if w.has("pivot"):
			w.pivot.visible = cam_mode != 3
	# mRenderRider (xml 14837): 0 em On_Hood e On_Front. Na nossa câmera do
	# piloto ele aparece sem o capacete (braços e mãos no volante). Na do
	# guidão do ATV o jogo não mostra o piloto (vídeo do Matheus); com
	# "luvas_guidao" (NOSSO) aparecem só os antebraços e as mãos (malha_fp)
	if car.piloto:
		# piloto jogado (queda): fora do carro, aparece em todas as câmeras
		var caido: bool = car.has_method("piloto_fora") and car.piloto_fora()
		_luvas = cam_leve and cam_mode == 2 and LUVAS_GUIDAO and car.piloto.malha_fp != null and not caido
		car.piloto.visible = cam_mode <= 1 or cam_mode == 4 or _luvas or caido
		car.piloto.sem_cabeca = cam_mode == 4      # antes do so_fp (ele esconde o rabo)
		car.piloto.so_fp(_luvas)
		if not _luvas:
			car.luvas_olho = null
			_luvas_some = false
		elif _luvas_some:
			car.piloto.malha_fp.visible = false

	# borrão da câmera do piloto: apaga em qualquer outra câmera (antes ficava
	# congelado na tela ao trocar de câmera em alta, Matheus nov/2026)
	cam_piloto.atualizar_tela(cam_mode == 4)
	if cam_mode <= 1:
		cam.near = 0.1
		gcams[cam_mode].apply(cam, s.tp)
		if ORBITA:
			orbita.passo(delta)
			orbita.aplicar(cam, s.tp, terrain)
		if corrida:
			corrida.camera_descida(cam, car)
		return

	if cam_piloto.car != car:
		cam_piloto.car = car
		cam_piloto.reiniciar()
	if cam_mode == 4:
		# primeira pessoa (não é do jogo): nos olhos do piloto, com os efeitos
		# de velocidade e o olhar livre do camera_piloto.gd
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		var bx: Basis = car.get_global_transform_interpolated().basis.orthonormalized()
		cam_piloto.passo_quadro(delta, bx.transposed() * car.linear_velocity, car.angular_velocity.dot(bx.y))
		var fp: Transform3D = cam_piloto.transformada(bx, car.driver_eye(), car.FP_PITCH)
		if TREMIDA_PILOTO:
			if jit_piloto == null:
				jit_piloto = GameCamera.CameraJitter.carregar(CAM_XML, "MountOnHood")
			_passo_tremida(delta, jit_piloto, s)
			var d: Vector3 = GameCamera.CameraJitter.aplicar(-fp.basis.z, jit_piloto.n)
			fp.basis = Basis.looking_at(d, fp.basis.y)
		cam.global_transform = fp
		cam.fov = car.FP_FOV + cam_piloto.fov_extra
		cam.near = car.FP_NEAR
		return

	# corte de perto: 0.1 sem fonte; na do capô 0.2 (NOSSO, nov/2026): a
	# MountOnHood do Fireball (TruckCamSet_10, y 2.38 z 0.55) fica dentro do
	# teto da cabine (chapa a 3 cm) e tampava a tela; o que está a menos de
	# 20 cm da câmera é sempre chapa dentro dela
	cam.near = 0.2 if cam_mode == 2 else 0.1
	# MountOnHood / MountOnFront / MountOnHandlebars (construtor 0x38e580):
	# presa no veículo (0x382f60 modo 2), PosOffset no frame do modelo
	# (0x383020), Orientation em graus (0x380a88 / 0x61e390: a linha da
	# frente fica (0, -sen X, cos X), X > 0 OLHA PRA BAIXO; até dez/2026 o
	# sinal estava trocado), tremida (0x380348) e FOV = zoom fixo (0x380810).
	# NearClip e MaxSteerAngle o exe lê do XML (0x38d358, +0x24 / +0x28) mas
	# não passa pra câmera: o MaxSteerAngle não faz nada; o NearClip 0.28 do
	# guidão fica (sem ele o corte é o 0.1 sem fonte)
	var g = gcams[cam_mode]
	if g.p.has("NearClip"):
		cam.near = float(g.p.NearClip)
	_passo_tremida(delta, g.jit, s)
	var xf: Transform3D = car.get_global_transform_interpolated()
	var bb := xf.basis.orthonormalized()
	var pos: Vector3 = xf * (car.corpo(Vector3.ZERO) + g.pos_off)
	var o: Vector3 = g.p.get("orient", Vector3.ZERO)
	var olha := 0.0
	if cam_leve and cam_mode == 2 and GUIDAO_OLHA:
		# guidão do ATV (NOSSO, o Matheus pediu "pelo menos ver a estrada"):
		# empinou, olha mais pra baixo; bico pra baixo (endo), mais pra cima.
		# Fração do ângulo do bico com o chão, suavizada; a câmera fica no
		# lugar do jogo, só gira
		var a := asin(clampf(bb.z.dot(car.n_chao), -1.0, 1.0))
		_fp_compensa += (a * car.FP_COMPENSA_ATV - _fp_compensa) * (1.0 - exp(-delta / car.FP_COMPENSA_SUAVE))
		olha = _fp_compensa
	var fwd := bb.z.rotated(bb.x, deg_to_rad(o.x) + olha)
	var cima := bb.y
	cam.fov = g.fov_deg(g.p.FOV)
	var gl := Vector2.ZERO
	var base := Transform3D(Basis.looking_at(fwd, bb.y), pos)
	var cortes := PackedVector3Array()
	var sk := Transform3D()
	var tv := tan(deg_to_rad(cam.fov * 0.5))
	var tela := get_viewport().get_visible_rect().size
	var aspecto := tela.x / maxf(tela.y, 1.0)
	if _luvas:
		# luvas: a câmera sem o olhar livre e sem a tremida, no frame do carro
		# (o cotovelo vai pra fora da tela dela: piloto.antebraco_fixo)
		var fl := Vector3.BACK.rotated(Vector3.RIGHT, deg_to_rad(o.x) + olha)
		car.luvas_olho = Transform3D(Basis.looking_at(fl, Vector3.UP), car.corpo(Vector3.ZERO) + g.pos_off)
		car.luvas_olha = olha
		sk = car.piloto.skel.get_global_transform_interpolated()
		cortes = sk * car.piloto.cortes_fp()
	if _guidao_gira():
		# olhar livre (NOSSO): para antes da borda do corte das luvas entrar
		gl = guidao_livre.passo(delta, base, PackedVector3Array() if _luvas_some else cortes, tv, aspecto, cam.near)
		var bl: Basis = GuidaoLivre.girar(base.basis, gl)
		fwd = -bl.z
		cima = bl.y
	elif guidao_livre.livre != Vector2.ZERO:
		guidao_livre.reiniciar()
	if _luvas:
		# somem com a borda do corte na tela ou com o plano de perto fatiando
		# a malha (a coxa da moto no Rodeo passa pelo olho); já sumidas, só
		# voltam com folga
		var folga := GuidaoLivre.FOLGA if _luvas_some else 0.0
		var olho := Transform3D(GuidaoLivre.girar(base.basis.orthonormalized(), gl), base.origin)
		var tela_corte := GuidaoLivre.na_tela(gl, base, cortes, tv, aspecto, cam.near, folga)
		var fatia: bool = not tela_corte and car.piloto.fatia_fp(olho.affine_inverse() * sk, cam.near, tv * aspecto, tv, folga)
		_luvas_some = tela_corte or fatia
		_luvas_motivo = "corte na tela" if tela_corte else ("plano de perto fatia" if fatia else "")
		car.piloto.malha_fp.visible = not _luvas_some
	fwd = GameCamera.CameraJitter.aplicar(fwd, g.jit.n)
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.global_position = pos
	cam.look_at(pos + fwd * 10.0, cima)


## tremida das câmeras presas no passo de 1/60 do jogo
func _passo_tremida(delta: float, j, s: Dictionary) -> void:
	jit_acc += minf(delta, 0.25)
	while jit_acc >= GameCamera.STEP:
		jit_acc -= GameCamera.STEP
		j.passo(GameCamera.STEP, s.speed, s.chao, s.batida)


## tela de resultados: entra na sua chegada já com a tabela, refeita a cada
## 2 s; some se a corrida recomeçar ou parar
func _passo_resultados() -> void:
	if resultados == null:
		return
	var chegou: bool = corrida != null and corrida.estado == corrida.CHEGOU
	if not chegou:
		_resultado_visto = false
		if resultados.visible:
			resultados.esconder()
		return
	if not _resultado_visto and corrida.resultados_prontos():
		_resultado_visto = true
		# NOSSO (pedido do Matheus): já entra com a tabela; no jogo entra vazia
		# (0x4c1730 limpa as linhas) e a 1ª vez vem aos 3 s (relógio em -1)
		resultados.mostrar(corrida.tabela())
		_resultado_t = 0.0
	if resultados.visible and resultados.pagina == "resultados":
		_resultado_t += get_process_delta_time()
		if _resultado_t >= corrida.RESULTADO_PASSO:
			_resultado_t = 0.0
			resultados.linhas_de(corrida.tabela())


## Continue (Enter, Start ou A) nos resultados: a Race again (Restart /
## Exit, LAYER_FINISHED_RACE; no jogo as páginas cRecordsPage e
## cRaceFinishedPage vêm antes, ainda não portadas)
func _continuar_resultados() -> bool:
	if resultados == null or not resultados.visible or resultados.pagina != "resultados":
		return false
	resultados.abrir_menu("de_novo", ["RESTART", "EXIT"])   # 0x4cd270
	return true


## menu de pausa (Esc / Start na corrida): o jogo congela (get_tree().paused)
## e a tela (menu/resultados.gd, pagina "pausa") fica por cima. Opções do
## 0x462190: Resume, Respot (só correndo e abaixo de 40 mph, 0x4613a0),
## Restart e Quit (com o "ARE YOU SURE?", pagina "confirma"), Game options,
## Photographer. Devolve false fora da corrida.
var pausado := false


func abrir_pausa() -> bool:
	if pausado or resultados == null or corrida == null or resultados.visible:
		return false
	if not (corrida.estado in [corrida.CONTANDO, corrida.CORRENDO]):
		return false
	var ops := ["Resume"]
	if corrida.estado == corrida.CORRENDO and corrida.ia and corrida.ia.vigia_jogador \
			and corrida.ia.vigia_jogador.pode_botao(car):
		ops.append("Respot")
	ops += ["RESTART", "QUIT", "Game_options", "Photographer"]
	pausado = true
	resultados.abrir_menu("pausa", ops)
	get_tree().paused = true
	# o HUD some na pausa (o _process daqui para junto e não esconderia)
	if hud_jogo:
		hud_jogo.visible = false
	hud_basico.atualizar(0.0, car, false)
	return true


func fechar_pausa() -> void:
	pausado = false
	get_tree().paused = false
	if resultados:
		resultados.esconder()


## escolha numa tela com seletor (menu/resultados.gd)
func menu_acao(pagina: String, acao: String, op: String) -> void:
	if pagina == "pausa":
		if acao == "voltar":
			fechar_pausa()
			return
		match op:
			"Resume":
				fechar_pausa()
			"Respot":
				fechar_pausa()
				corrida.botao_repor()
			"RESTART", "QUIT":
				# pedem confirmação (0x4add68 casos 1 e 2 -> 0x4b0308)
				resultados.abrir_confirma(op, op, "SURE_RESTART" if op == "RESTART" else "SURE_QUIT")
			_:
				pass                       # Game options e Photographer: ainda não portados
	elif pagina == "confirma":
		if acao == "ok" and resultados.confirma.sim:
			fechar_pausa()
			if op == "RESTART":
				corrida.comecar()          # NOSSO: recomeça com a introdução (Enter pula)
			elif not voltar_menu():
				corrida.parar()            # Quit: os menus; sem o front-end, o treino livre (NOSSO)
		else:
			resultados.voltar_pausa()      # NO, ou Back
	elif pagina == "de_novo" and acao == "ok":
		resultados.esconder()
		if op == "RESTART":
			corrida.comecar()
		elif not voltar_menu():
			corrida.parar()                # Exit: os menus; sem o front-end, o treino livre (NOSSO)
