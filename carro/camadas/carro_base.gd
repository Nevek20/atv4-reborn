extends RigidBody3D
## Base do carro: as constantes, as variáveis de estado e os ajudantes
## pequenos que a física e a montagem usam. Só declarações: a lógica fica nas
## camadas de cima (lista no cabeçalho do car.gd).


const VehicleData := preload("res://carro/dados/vehicle_data.gd")
const Melhorias := preload("res://melhorias.gd")
const MPH := 0.44704
const G := 9.81
const RPM2RAD := TAU / 60.0
const MPH_G := 0.44694445     # mph do jogo (1609/3600)
const DEG := 0.017453294

var model_path := ""
var pontos_chassi := ""       # ATV (NOSSO, chassi_escolha): pontos do chassi escolhido na oficina
var corpo_fabrica := ""       # e o Body de fábrica: a origem do carro (model_offset) sai dele
# carroceria editada à mão (NOSSO, modelo_editado, modelo_editado.gd): o
# <modelo>_editado.obj do lado do modelo do jogo; "" = esse. corpo_editado =
# carregou a editada
var modelo_editado_path := ""
var corpo_editado := false
var malha_editada: ArrayMesh = null     # como saiu do arquivo (a sujeira refaz a camada por ela)
var data_files := ["res://data/vehicles/buggy_base.xml", "res://data/vehicles/buggy_10.xml"]
# arquivo de pontos do modelo (POINT 1.00): posição das rodas no modelo do jogo
var points_file := "res://data/vehicles/buggy_10_points.bin"
var points := {}              # pontos lidos do arquivo acima
var points_rot := {}          # matriz 3x3 de cada ponto (Basis: colunas = linhas do jogo)
# pasta do carro em assets/ com o pecas.json do tools/gerar_buggies.py:
# Position do component map -> .obj (Body, FrontLeftFrame, ...), rodas, rally
var asset_dir := ""
var pecas := {}
var livery_file := "pintura.png"   # gerada pelo gerar_pintura.py, ao lado do modelo
var suspension := true        # desenha balanças, freios e amortecedores
var susp_vis    # suspension_visual.gd
# rodas do jogo (componente Wheel, TYRE_GENERIC_* nos buggies de fábrica):
# modelo da frente e de trás (Models_4K, o que o jogo carrega na corrida). Já
# vêm com o aro (ALLOY) e o pneu (TYRE). Sem escala: o tamanho é o do modelo
var wheel_front_file := ""
var wheel_rear_file := ""
var vehicle_name := "Renegade (Buggy)"

# peças de fábrica (DefaultConfig do jogo). Cada número diz quanto o valor
# anda de _non_tuned até _fully_tuned. Vêm de data/vehicles.xml (DefaultConfig
# do veículo) + data/upgrades.xml (efeito de cada peça), ver
# VehicleData.factory_tuning. Os valores abaixo são os do Renegade (BUGGY_10),
# conferidos no save state: torque 0.81, final 0.61, massa e embreagem no máximo.
var vehicle_id := "BUGGY_10"
var som_pasta := ""            # pasta dos loops do motor, se não for a do id (o bônus)
# borrão de movimento nas rodas (NOSSO, carro/visual/roda_borrao.gd; BORRAO_RODAS=0 desliga)
var BORRAO_RODAS := OS.get_environment("BORRAO_RODAS") != "0" and Melhorias.ligada("borrao_rodas")
const RodaBorrao := preload("res://carro/visual/roda_borrao.gd")
const Paralama := preload("res://carro/visual/paralama.gd")
const ModeloEditado := preload("res://carro/visual/modelo_editado.gd")
var rodas_fantasma := true    # cópias pro borrão da forma das rodas (só o jogador; ia.gd desliga)
var pecas_escolhidas := {}   # peças compradas {slot: peça} (oficina, aba Upgrade; carro/dados/pecas.gd)
var tune_override := {}       # ex.: {"engine": 0.3} pra simular peças compradas
var TUNE_ENGINE := 0.81       # Internals L3 + Management L2 + Header L2 + Intake L3 + Exhaust L3
var TUNE_BRAKE := 0.9         # Brake_Level2
var TUNE_SUSP := 1.0          # Suspension_Level3: curso máximo
var TUNE_UNDERSTEER := 1.0    # Suspension_Level3
var TUNE_FINAL := 0.61        # GearboxLevel_Level3 = relação final custom (CustomTunings FinalDrive)
var TUNE_SHIFT := 1.0         # Clutch_Level2
var TUNE_MASS := 1.0          # BodyMass_Level2
var TUNE_SPRING := 0.5        # Shocks_Medium
var TUNE_DAMPING := 0.91      # Shocks_Medium
var TUNE_GEARS := [0.5, 0.5, 0.5, 0.5, 0.5]   # CustomTunings/GearRatioTuning
const REAR_DRIVE := true      # tração só atrás (o XML não diz; buggy de motor traseiro)

# aderência do chão (TireBehaviour do jogo, nota 0-10): terra com pneu de fábrica
# (DIRT_BUDGET) = 8. Os XMLs trazem cada valor pra atrito máximo (1.0) e mínimo
# (0.1); o jogo interpola entre os dois conforme o chão.
# atrito do chão: cada roda pega o do material embaixo dela pro pneu do carro
# (terrain.atrito, 0x20d568 -> corpo+0x750+12i); a média das rodas no chão é
# o 0x780. O Damping do material (+0x08, corpo+0x758+12i) é o arrasto do chão:
# a média (0x788) entra no 0x20e5e8. Sem terreno (teste no plano) vale o
# material de reserva: terra comum do RX_01 (COMMON_1, DIRT/COMMON).
# Hardness, Sink e Bounciness o jogo carrega mas nenhum código do buggy lê
# (docs/engenharia_reversa.md, Terreno).
var SURFACE_MU := 0.8          # pneu DIRT_BUDGET na terra comum do RX_01
var SURFACE_AMORT := 0.0       # Damping da terra comum (COMMON_1)
var pneu := "DIRT_BUDGET"      # classe do pneu (vehicles.xml DefaultConfig Tire)
# NOSSO (pedido do Matheus, nov/2026): o pneu de fábrica DIRT_BUDGET aparece
# com a roda TYRE_DIRT_BUDGET do jogo (cravos, a da tela de seleção); na
# corrida o jogo põe a TYRE_GENERIC sem cravos (RAM). Só visual
var DIRT_BUDGET_CRAVOS := Melhorias.ligada("pneu_cravos")
var mu_medio := 0.8            # 0x780: atrito médio das rodas no chão
var amort_medio := 0.0         # 0x788: Damping médio das rodas no chão
var TUNE_FRONT_BIAS := 0.5    # DefaultConfig/CustomTunings FrontBrakeBias

# geometria medida no modelo (o XML não traz a posição das rodas)
# posição das rodas no chute, só se faltar o arquivo de pontos do modelo
const WHEEL_X := 1.0
const WHEEL_Z := 1.75
const WHEEL_Y := 0.45         # altura do cubo com o carro parado

# volante: no jogo ele é parte da carroceria e NÃO gira. Girar é melhoria do
# remake (tools/volante.py acha o aro em cada carro e o gerar_buggies.py
# separa; centro e eixo vêm do pecas.json). VOLANTE_GIRA = false deixa igual
# ao jogo.
const VOLANTE_GIRA := true
var SW_CENTER := Vector3(-0.434, 1.351, 0.396)    # Renegade, se faltar no pecas.json
var SW_AXIS := Vector3(0.0, 0.684, -0.729)
const SW_TURNS := 2.6         # sem fonte no jogo (escolha do remake); com o piloto, o giro sai da animação dele
# melhoria nossa: as mãos do piloto ficam presas no aro (piloto.gd); o volante
# gira o quanto as mãos giram no STEER_LEFT do jogo (~50°), não SW_TURNS
const MAOS_NO_VOLANTE := true
# melhoria nossa: o volante do jogo (aro de 6 a 12 lados, raios tortos) vira um
# gerado, redondo e centralizado (volantes.gd: um estilo por carro), no mesmo
# centro, raio e inclinação. false = malha do jogo.
const VOLANTE_NOSSO := true
# melhoria nossa: volante trazido pro piloto ao longo do eixo dele (como um
# espaçador de cubo), em m, pra mão alcançar: no Chimera o aro fica a 80 cm do
# banco (braço 144% esticado) e no Lazarus a 71 cm (128%); nos outros 54-62 cm.
# A câmera do piloto vem junto (o olho é medido do centro do aro). AVANCO=x
# no ambiente testa um valor. Lazarus e Chimera saíram daqui (nov/2026):
# resolvidos pelo banco (BANCO_NOSSO)
const AVANCO_VOLANTE := {}
# melhoria nossa: piloto mais alto/pra frente que o ponto ARSE do jogo (só o
# desenho dele; a física não usa). No Chimera o ARSE fica 15 cm mais pra trás
# e 13 mais baixo que nos outros (em relação ao volante): só trazer o volante
# não chegava (134%), subir mais que uns 5 cm bate o capacete no teto (75 cm
# acima do banco). Com o banco + AVANCO_VOLANTE: Chimera 105%, Lazarus 101%
# (teste_volante; com o volante inteiro do tools/volante.py o aro do Lazarus
# ficou 2.4 cm mais alto e o banco foi mais 4 cm pra frente). BANCO=x,y,z no
# ambiente testa.
# Lazarus (nov/2026, "parece um anão", Matheus): cabine de Silverado, o aro
# ficava 50 cm acima do banco (ARSE + 6 cm; nos outros 25 carros 27 a 39) e o
# teto 62 cm acima da cabeça (trucks 33 a 56). Banco +21 cm: aro a 35 cm, teto a 47, braço 89%
# sem AVANCO_VOLANTE (o volante fica no lugar do modelo) e o olho da câmera do
# piloto volta pra dentro da cabeça (19 cm acima do osso; antes 39).
# tests/medir/medir_cabine.gd. Depois (Matheus: "Goliath, Chimera e TT baixinhos"):
# TT +10 cm (teto 56 -> 46 cm, braço 95%), Goliath +8 (aro 46 cm acima do
# banco, teto 45 -> 37, braço 73%), Chimera +15 e 20 pra frente sem o
# AVANCO_VOLANTE (aro 50 -> 35, teto 43 -> 32, braço 107 -> 92%); o olho da
# câmera do piloto fica 16 a 20 cm acima do osso da cabeça (antes 24 a 34)
const BANCO_NOSSO := {"TRUCK_12": Vector3(0.0, 0.15, 0.20), "LAZARUS": Vector3(0.0, 0.21, 0.09),
	"TRUCK_08": Vector3(0.0, 0.10, 0.0), "TRUCK_11": Vector3(0.0, 0.08, 0.0)}
# melhoria nossa: volante onde o modelo não tem (Shockwave e Punisher não têm
# interior: o tools/volante.py não acha aro nenhum). Posto onde ele fica nos
# outros trucks em relação ao banco (ARSE + 0.37 de altura e 0.46 pra frente,
# média dos 9 normais; eixo e raio típicos), com uma coluna nossa até o painel
const VOLANTE_SEM_MODELO := {
	"TRUCK_02": {"centro": [-0.475, 1.883, 0.523], "eixo": [0.0, 0.41, -0.912], "raio": 0.185},
	"TRUCK_05": {"centro": [-0.565, 1.706, 0.695], "eixo": [0.0, 0.41, -0.912], "raio": 0.185},
}
# melhoria nossa: eixo do volante NOSSO (o do jogo sai). Fireball: o aro do
# modelo é o mais deitado dos trucks (46° acima da horizontal; os outros 14 a
# 36°) e torto ~5° pro lado (x 0.059): com a mão a 65° do topo o pulso dobrava
# 28° / 42° (direita / esquerda) com o volante reto ("braço muito torto",
# Matheus, nov/2026). Reto e a 30° (como Goliath, Chimera e Lazarus): 20° /
# 27° e braço 90% esticado (era 101%); 36° dava 24° / 31°. O banco de lado
# quase não muda (cotovelo esquerdo na porta). VOL_EIXO=x,y,z testa
const VOLANTE_EIXO := {"TRUCK_10": Vector3(0.0, 0.5, -0.866)}
# melhoria nossa: braço mais aberto (cotovelo pelo menos x graus pra fora,
# folga y m da porta). Fireball (nov/2026, "abre um pouco mais o braço, sem
# varar a porta", Matheus): o IK deixava os cotovelos pra baixo (-2°); com 25°
# e 6 cm (manga ~5 cm) eles abrem 25° a 32° com o volante reto, pulso 29°/32°
const BRACO_ABERTO := {"TRUCK_10": Vector2(25.0, 0.06)}
# melhoria nossa (paralama_aberto): folga do corte do para-lama (m; quem não
# está aqui fica com a Paralama.MARGEM). Hurricane: em cima o arco do jogo
# deixa 7 a 8 cm do pneu parado e o corte atrás deixava 2,5 cm ("o 4 tá fino
# demais em comparação com o 1, puxar um pouco pra cima pra igualar", Matheus,
# dez/2026): o corte fica com a folga do topo
const PARALAMA_FOLGA := {"BUGGY_11": 0.07}
const COLUNA_RAIO := 0.025     # m (coluna nossa)
const COLUNA_MAX := 0.6        # m: até o painel, no máximo
var sw_coluna: MeshInstance3D
const Volantes := preload("res://carro/visual/volantes.gd")
var volante_estilo := ""      # "" = o do carro (Volantes.POR_CARRO); B no jogo troca
var sw_malha: MeshInstance3D
var sw_avanco := 0.0          # volante gerado avançado pro piloto pra coluna não atravessar o cubo
var sw_ponta_coluna := -INF   # ponta da coluna de direção da carroceria (m no eixo, + = pro piloto)
var rider_s := 0.0            # direção suavizada do piloto (rider+0x2d8 com sinal trocado: + = esquerda)
# piloto do jogo (piloto.gd, tools/piloto.py): sentado no ponto ARSE, braços pela rider_s
const PILOTO_DIR := "res://assets/piloto"
var piloto: Node3D = null
# melhoria nossa: som do motor com os loops do Engine Simulator de cada buggy
# (motor_som.gd, som/loops). O som do jogo (3 bancos pros 12) não foi portado
const SOM_MOTOR := true
var som: Node = null
# sons de pneu, suspensão e pouso do jogo (sfx_carro.gd, portados do exe com
# os samples do jogo em assets/sons: tools/sfx_jogo.py). false = sem eles
const SOM_PNEU := true
var sfx: Node = null
# fumaça do escapamento (melhoria nossa, fumaca.gd: o efeito ExhaustSmokeTrail
# que o jogo tem no XML e não usa, nos pontos EXHAUST). false = sem fumaça
const FUMACA := true
var fumaca: Node3D = null
# poeira dos pneus (porta do jogo: Setup/Dust.xml, 0x225108; poeira.gd): nuvens
# da cor do chão (DustColour) atrás das rodas de trás, pelo DustType do material
const POEIRA := true
var poeira: Node3D = null
# pedrinhas do pneu (porta do jogo: 0x3bb618, textura Sprites/dirt_rocks;
# pedras.gd): pedras e borrifos de terra das rodas de trás patinando na terra
const PEDRAS := true
var pedras: Node3D = null
# lasquinhas da batida (porta do jogo: 0x3bbd60, Particle_Debris.bantam na cor
# base da pintura; lascas.gd): o casco batendo no chão ou parede a >= 30 mph
const LASCAS := true
var lascas: Node3D = null
# oficina de pintura (carro/visual/pintura.gd): base, primária e secundária. {} = as
# de fábrica (pintura.png); o main põe as salvas do jogador antes do _ready
var cores_pintura := {}
var _pintura = null               # camadas (carro/visual/pintura.gd), na 1ª vez que precisa
var _mats_pintura: Array[StandardMaterial3D] = []   # materiais com a pintura ("white")
var livery_atual: Texture2D = null    # a pintura da carroceria (o para-lama do ATV, na suspensão, usa também)
# oficina (aba Piloto, carro/piloto/piloto_pintura.gd): roupa, capacete, óculos,
# luva, bota e as cores. {} = a textura do piloto.png (perfil padrão); o main
# põe as salvas do jogador antes do _ready (os rivais ficam no padrão)
var piloto_escolhas := {}
var _piloto_pintura = null
var piloto_sexo := "m"            # modelo carregado agora (piloto.json ou piloto_f.json)
# melhoria nossa: escapes no lugar dos pontos EXHAUST do jogo (que ele não
# usa). Storm (BUGGY_12), o único buggy sem ponto: medido no modelo, boca das
# duas ponteiras cromadas (peças de 46 faces na traseira, embaixo), viradas
# 27° pra fora. Só a fumaça e o escape tremendo usam (frame do jogo: [ponto, direção])
# (nov/2026, Matheus: "a do Renegade ta meio torta e a do Chimera pros lados")
# medidos no modelo com o tests/medir/medir_escapes.gd (a peça do cano ligada ao
# ponto, centro do anel da ponta e eixo entre os anéis): Renegade, o ponto do
# jogo fica 33 cm à frente e 11 cm acima da boca, o cano sobe 4.3°; Chimera,
# o cano é reto pra trás (a matriz do jogo apontava pro lado, pela curva que
# liga o abafador), boca no anel de trás
var escape_jogo := {}              # os EXHAUST do _points.bin trocados pelo ESCAPE_NOSSO (o motor_treme separa as peças por eles, como antes)
const BOCA_ANEL := 0.015           # m: ATV, vértices do fim da peça Exhaust que formam a boca (carro_modelo.boca_escape_peca)
const ESCAPE_NOSSO := {
	"BUGGY_10": [[Vector3(-0.605, 0.759, -3.053), Vector3(0.0, 0.0754, -0.997)],
		[Vector3(0.605, 0.759, -3.053), Vector3(0.0, 0.0754, -0.997)]],
	"BUGGY_12": [[Vector3(0.569, 0.644, -2.489), Vector3(0.45, 0.0, -0.89)],
		[Vector3(-0.580, 0.644, -2.489), Vector3(-0.45, 0.0, -0.89)]],
	"TRUCK_12": [[Vector3(0.559, 0.690, -2.190), Vector3(0.0, 0.0, -1.0)],
		[Vector3(-0.546, 0.695, -2.192), Vector3(0.0, 0.0, -1.0)]],
}
# melhoria nossa: pontos de luz no lugar dos do jogo (frame do jogo; troca
# todos os pontos que começam com o nome). Pedidos do Matheus (out/2026), lentes
# achadas com o print_tela PICK: ré nas DUAS lanternas do Shockwave e do
# Fireball (o jogo põe um ponto só, na direita; a esquerda é o espelho);
# Punisher: além das 2 luzes do teto, as lanternas grandes pintadas na
# pintura (vermelho em cima, laranja, branco da ré embaixo); Truggy: a ré do
# jogo fica no ar (perto de uma chapa escura), as de verdade são as caixinhas
# cinza do lado das de freio no teto (textura chassis_tri02); Hammerhead:
# as lanternas grandes dos lados (pedido dele)
# (nov/2026, prints do Matheus) Buccaneer e Herbst TT: o jogo põe a
# ré só na direita, a esquerda é o espelho; no Panther e no TT o ponto do
# jogo fica 6-10 cm atrás da lente (só um canto acendia): vai pro centro dela.
# Shockwave: a lente de freio desce até 1.30 m e o ponto do jogo está em
# 1.53 (raio 15 cm cortava a ponta de baixo): mais um ponto embaixo em cada
const LUZES_NOSSAS := {
	# dez/2026 (prints do Matheus; mapa da lente por cor, tests/_mapa_lente):
	# Mosquito: a ré é o hexágono branco (pintura + light_64 no miolo, cinza
	# 0.15) e o ponto do jogo fica na borda dele: com 12 cm a lataria branca
	# do lado acendia. Ponto no meio do hexágono (MASCARA_CARRO: raio 5.5 cm)
	"BUGGY_01": {"REVERSE_LIGHT": [Vector3(-0.805, 1.09, -2.014)]},
	# Storm: a parte branca da ré (em cima, do lado de dentro) existe nas 2
	# lanternas e o jogo só pôs o ponto na direita: a esquerda é o espelho
	"BUGGY_12": {"REVERSE_LIGHT": [Vector3(0.828, 1.12, -2.449), Vector3(-0.835, 1.125, -2.453)]},
	# Lazarus: a lente vermelha vai de y 1.24 a 1.70 e o ponto do jogo (1.56)
	# com 15 cm não pegava a parte de baixo: mais um ponto embaixo de cada
	# lado. Ré = o retângulo cinza do lado de dentro, no meio (x 0.97-1.06,
	# y 1.33-1.40, brilho 0.10: não passava do limite e acendia a pintura
	# branca da caçamba do lado); o jogo só tem a da direita, a esquerda é o
	# espelho (x -1.09 a -1.01)
	"LAZARUS": {"BRAKE_LIGHT": [Vector3(-1.022, 1.553, -3.637), Vector3(1.014, 1.567, -3.634),
			Vector3(-1.06, 1.29, -3.637), Vector3(1.06, 1.29, -3.634)],
		"REVERSE_LIGHT": [Vector3(1.015, 1.365, -3.632), Vector3(-1.05, 1.36, -3.637)]},
	"TRUCK_01": {"REVERSE_LIGHT": [Vector3(0.783, 0.755, -1.938), Vector3(-0.770, 0.755, -1.938)]},
	"TRUCK_02": {"REVERSE_LIGHT": [Vector3(0.94, 1.71, -3.03), Vector3(-0.94, 1.71, -3.03)],
		"BRAKE_LIGHT": [Vector3(-0.957, 1.533, -3.029), Vector3(0.953, 1.529, -3.027),
			Vector3(-0.957, 1.38, -3.0), Vector3(0.953, 1.38, -3.0)]},
	# Panther: a lente da esquerda é a mesma, mas o jogo pinta de âmbar (cor do
	# vértice 0.37, 0.22, 0.04): não é ré, fica só a da direita (no centro)
	"TRUCK_06": {"REVERSE_LIGHT": [Vector3(0.706, 1.696, -2.308)]},
	# Herbst TT: + os 2 faróis desenhados na pintura do bico (NOSSO, o Matheus
	# pediu dez/2026; em triângulos grandes: luzes.gd tipo "farol")
	"TRUCK_08": {"REVERSE_LIGHT": [Vector3(0.615, 2.235, -1.452), Vector3(-0.625, 2.235, -1.452)],
		"HEAD_LIGHT": [Vector3(-0.55, 1.425, 2.928), Vector3(0.575, 1.425, 2.927)]},
	"TRUCK_05": {"BRAKE_LIGHT": [Vector3(-0.55, 2.39, -1.00), Vector3(0.55, 2.39, -1.00),
			Vector3(-0.98, 1.53, -3.19), Vector3(0.98, 1.53, -3.19)],
		"REVERSE_LIGHT": [Vector3(-0.98, 1.34, -3.19), Vector3(0.98, 1.34, -3.19)]},
	"TRUCK_07": {"REVERSE_LIGHT": [Vector3(-0.56, 2.41, -0.34), Vector3(0.52, 2.41, -0.34)]},
	"TRUCK_10": {"REVERSE_LIGHT": [Vector3(0.99, 1.07, -3.18), Vector3(-0.99, 1.07, -3.18)]},
	# Hammerhead: além das 2 do teto, as lanternas grandes dos lados (2 bolhas
	# vermelhas cada, chassis_tri02), achadas com o PICK
	"TRUCK_09": {"BRAKE_LIGHT": [Vector3(-0.56, 2.13, -0.88), Vector3(0.62, 2.13, -0.88),
			Vector3(-0.95, 1.39, -3.19), Vector3(0.95, 1.39, -3.19),
			Vector3(-0.95, 1.19, -3.23), Vector3(0.95, 1.19, -3.23)]},
	# motos (o .pts não tem ponto de luz): a lente vermelha na ponta do
	# paralama de trás (peça Fairing, textura MXBike_Engine; a da Vandal é
	# outra, facetada; luzes.gd procura na carenagem da moto). O Matheus: em
	# todas que têm a lente. A Avenger não tem lente. A Phoenix tem a
	# lanterna só pintada na carenagem (x -0.10 a 0.05, y 1.00 a 1.08, z
	# -1.073); primeiro ele não quis, depois pediu (dez/2026): o ponto no
	# meio, raio 9 cm (MASCARA_CARRO; o vermelho dos lados fica a 11 cm)
	"BIKE_08": {"BRAKE_LIGHT": [Vector3(-0.025, 1.04, -1.073)]},
	"BIKE_01": {"BRAKE_LIGHT": [Vector3(-0.005, 0.922, -1.001)]},
	"BIKE_02": {"BRAKE_LIGHT": [Vector3(-0.005, 0.895, -0.942)]},
	"BIKE_03": {"BRAKE_LIGHT": [Vector3(-0.005, 0.98, -0.9)]},
	"BIKE_04": {"BRAKE_LIGHT": [Vector3(0.0, 0.972, -0.934)]},
	"BIKE_05": {"BRAKE_LIGHT": [Vector3(-0.007, 0.926, -1.001)]},
	"BIKE_06": {"BRAKE_LIGHT": [Vector3(-0.004, 0.949, -0.993)]},
	"BIKE_07": {"BRAKE_LIGHT": [Vector3(-0.005, 0.974, -1.061)]},
	"BIKE_10": {"BRAKE_LIGHT": [Vector3(-0.005, 0.976, -1.078)]},
}
# motor e escape tremendo (melhoria nossa, motor_treme.gd: peças soltas da
# carroceria no cofre do motor; vibração pela rotação e balanço pela carga)
const MOTOR_TREME := true
var motor_treme: Node3D = null
# motor animado (melhoria nossa, motor_anima.gd): ventoinhas dos radiadores
# girando (elétricas) e polias e correia 3D por cima das polias desenhadas
const MOTOR_ANIMA := true
var motor_anima: Node = null
# trucks (lote 4, out/2026): o motor fica embaixo do capô; ventoinhas à mostra
# no Punisher (os 2 radiadores na caçamba) e (nov/2026, Matheus) no Panther,
# Truggy, TT, Hammerhead e Lazarus (3 em cima dos estepes, textura
# preRunnerTruck_fan). Nos trucks elas têm raio de 27 a 31 cm
# (motor_anima.RAIO_MAX_TRUCK); conferido com print_tela VENTOINHA_COR=1
# amortecedor da frente telescópico (melhoria nossa, nov/2026, pedido do
# Matheus; suspension_visual.gd _telescopio): nos trucks com a mola e o
# amortecedor dentro da malha da balança (LeftFrame/RightFrame) o jogo gira
# tudo junto e no curso máximo a ponta sai pelo capô (igual no jogo)
const TELESCOPIO := ["TRUCK_09"]
# balança da frente deslocada só no desenho (melhoria nossa, nov/2026): no
# Fireball a RightFrame e o A_FRAME_RIGHT do jogo estão ~11 cm mais pra fora
# que o espelho da esquerda (pivô x 0.288 x -0.179, malha 0.177..1.072 x
# -0.939..-0.065; as rodas são simétricas, ±1.00) e a ponta da balança sai
# pela face da roda, igual no jogo. Mesmo espelhada, a ponta das duas ainda
# aparecia: o eixo da direção fica em x 0.73 e a ponta vai até 0.94, então
# com o volante virado ela sai do lado do cubo. As 2 vão mais 10 cm pra
# dentro (limpo no volante todo virado pros 2 lados e ainda encosta no
# cubo). Frame do jogo, m (esquerda = x < 0)
const BALANCA_DESLOCA := {"TRUCK_10": {"LeftFrame": Vector3(0.10, 0.0, 0.0),
	"RightFrame": Vector3(-0.209, 0.0, 0.0)}}
const ANIMA_TRUCKS := ["TRUCK_05", "TRUCK_06", "TRUCK_07", "TRUCK_08", "TRUCK_09", "LAZARUS"]
# lanterna de freio e luz de ré acesas (melhoria nossa, luzes.gd: a lente da
# cor da luz acende e ganha um halo nosso; o jogo põe só um halo laranja com
# raios nos pontos BRAKE_LIGHT/REVERSE_LIGHT, VehicleHaloMap.xml)
const LUZ_FREIO := true
var luzes: Node = null
# farol aceso (melhoria nossa, farol.gd): lente e brilho como a lanterna de
# freio, nas lâmpadas do modelo (Hurricane, Storm); H liga e desliga
const FAROL := true
var farol: Node = null
var body_mi: MeshInstance3D = null
var pecas_corpo := {}                       # ATV: peças presas na carroceria (Fairing, Exhaust, Nerfbar) -> MeshInstance3D
var faltando := PackedStringArray()        # arquivos do pecas.json que não carregaram (o HUD avisa; teste_moto e teste_atv falham)
var parachoque_mi: MeshInstance3D = null   # para-choque comprado (carro_modelo._load_acessorios)
var luzes_mi: MeshInstance3D = null        # barra de luz do teto comprada (idem)
var acessorios := {}                        # slot (Bumper, Lighting, HandGuard, SkidPlate) -> malha comprada
# sujeira do jogo (0x223e68, _sujeira_passo) e desenho dela (sujeira.gd, com a
# textura GEN_DIRT_DIRT em assets/efeitos: tools/fx_jogo.py). false = carro limpo
const SUJEIRA := true
# painel funcional (melhoria nossa, painel.gd): ponteiros, marcha e luz de troca
const PAINEL := true
var painel: Node3D = null
var painel_moto: Node3D = null   # ATV e moto de trilha: painel de moto no guidão (melhoria nossa, painel_moto.gd)
# motos com painel de verdade (o Matheus: "se a moto na vida real tiver, coloca
# um basiquinho quadrado q nem dos ATV"): Vandal = DR-Z400E e Raider = CRF450X
# (trip meter de fábrica), Avenger = XR650R (trip meter) e Guv'nor = XR650L
# (velocímetro). A Phoenix (KLR650) já tem os 2 relógios no modelo do jogo; as
# de motocross (YZ125, YZ250, KX250F, CRF450R, KTM 450 SX) não têm painel.
# Ponto onde a borda de baixo dele senta (frame do jogo, malha do guidão): o
# topo da máscara do farol, do lado do piloto (como o trip meter de verdade),
# ou o protetor da barra (topo em y 1.199, z 0.391) se a máscara é mais baixa
const PAINEL_MOTOS := {
	"BIKE_04": Vector3(0.0, 1.255, 0.362),   # máscara: borda de cima reta em y 1.255, z 0.372
	"BIKE_07": Vector3(0.0, 1.236, 0.392),   # máscara: borda em y 1.236, z 0.404
	"BIKE_09": Vector3(0.0, 1.199, 0.385),   # máscara baixa (1.190): no protetor da barra
	"BIKE_10": Vector3(0.0, 1.234, 0.392),   # máscara: borda em y 1.234, z 0.404
}
var acelerador: Node3D = null    # ATV: alavanca do acelerador e o polegar (melhoria nossa, acelerador.gd)
var comandos_moto: Node3D = null # moto: manopla, manetes e pedais, com a mão e os pés (melhoria nossa, comandos_moto.gd)
var suspensao_moto = null        # moto: garfo no eixo de direção e amortecedor na balança (melhoria nossa, suspensao_moto.gd)
# motos antigas (bônus) sem corrente no modelo (corrente_anima, NOSSO): a
# corrente da malha da balança da moto de hoje com o mesmo ARM_PIVOT e o
# mesmo AXLE_ANCHOR (pasta dela), que dá a volta na mesma coroa da roda
const CORRENTE_DE := {"BIKE_BONUS_01": "bike_01", "BIKE_BONUS_02": "bike_08"}
# motos antigas (bônus) nos pedais (comandos_moto, NOSSO): paradas no chão
# elas ficam mais empinadas (3.2° e 3.7°; as 10 de hoje 0.8° a 2.2°) e o
# piloto do jogo inclina junto (estado 2 do 0x186940): a bota fica 7 e 9.5 mm
# mais baixa que no meio das 10 (teste_comandos_moto). Os pedais descem junto
# (além do ARSE da Cyclone, 10 cm pra trás)
const PEDAIS_DESLOC := {"BIKE_BONUS_01": Vector3(0.0, -0.007, 0.0), "BIKE_BONUS_02": Vector3(0.0, -0.0095, 0.0)}
# motos antigas (bônus): o HAND_RIGHT do .pts delas é o mesmo das 10 de hoje
# (0.32, 1.234, 0.278), mas a manopla fica 5.3 e 4.5 cm mais baixa: a mão
# ficava no ar em cima dela. NOSSO: o ponto da mão = centro da manopla
# direita + (HAND_RIGHT - centro da manopla) da moto de hoje com o mesmo
# pivô (Racoon e Phoenix: 0.012, 0.047 e -0.011 / 0.012, 0.046 e -0.019)
const MAO_NOSSA := {"BIKE_BONUS_01": Vector3(0.319, 1.181, 0.248), "BIKE_BONUS_02": Vector3(0.32, 1.189, 0.287)}
# bolha da carenagem transparente (melhoria nossa, defletor.gd): [peça, texel
# da cor chapada dela na pintura (px), y mínimo do centro do triângulo no frame
# da malha (a mesma cor pinta a máscara embaixo do painel)]
const DEFLETORES := {"BIKE_08": ["Fairing", Vector2i(126, 202), 1.14]}   # Phoenix (KLR650)
var defletor_mi: MeshInstance3D = null
var sujeira_nivel := 0.0      # objeto da sujeira (veículo+0xa80) +0xc0, 0..1
var sujeira = null
var brilho = null              # carro/visual/brilho.gd: brilho do sol na pintura (0x22ace8)
# lama das rodas (0x224418/0x2242d0, mesmo objeto +0x10..+0x4c): vira a
# paleta da UNI_TyreOverlay (0x224148). Alvo = DustColour do chão com alfa
# WheelDirtAlpha (0 no asfalto: a lama some aos poucos)
var roda_de := Color(0, 0, 0, 0)        # +0x10 cor de onde saiu
var roda_para := Color(0, 0, 0, 0)      # +0x20 alvo
var roda_cor := Color(0, 0, 0, 0)       # +0x30 cor de agora
var roda_mat := -1                      # +0x40 material do chão da FL
var roda_t := 0.0                       # +0x44 quanto já foi (0..1)
var roda_taxa := 0.0                    # +0x48 WheelDirtRate suavizada
var roda_taxa_alvo := 0.0               # +0x4c
var som_carga := 0.0          # carga do motor pro som: acelerador x limitador x troca
var DRIVER_EYE := Vector3(-0.434, 1.78, -0.12)   # Renegade; nos outros vem do ponto ARSE
const EYE_FROM_ARSE := Vector3(0.047, 0.78, -0.169)   # medido no Renegade (ARSE -> olho)
const MAX_STEER := 1.0        # steer já é normalizado (-1..1)
# o pingu2obj acerta o giro dos triângulos pelas normais do jogo, então a face
# de trás pode ser descartada (painéis de duas faces não piscam mais).
# Modelos gerados com o pingu2obj antigo precisam de CULL_DISABLED.
const MODEL_CULL := BaseMaterial3D.CULL_BACK
# recorte do alfa das texturas do jogo: o PS2 só descarta o alfa ~0. As
# GEN_Components dos ATVs têm o alfa = brilho (72..218 de 255 no motor, nos
# tubos e nas balanças) e 0 só no fundo da coroa, dos discos e das grades: no
# jogo o motor é inteiro. Com o corte em 0.5 o motor saía "corroído". A
# borda dos furos tem alfa 20 (escura, 93% encostada num 0: os "pixels
# pretos" na coroa) e o menor alfa fora de borda é 48: o corte fica entre os
# 2 (o limite do teste de alfa do PS2 não está no .pingu). As furadas dos
# buggies (mesh_grey, treliça, grade do Lazarus) são 0 ou 254: não mudam
const ALFA_CORTE := 0.1
# cor do vértice do jogo: o PS2 multiplica a textura por ela (sombra "assada"
# no modelo e a cor das lanternas: vidro claro na textura x vértice vermelho).
# 0x80 = 1.0, vai até 2.0. pecas.json "cor_vertice" 2 = pingu2obj novo, que
# guarda codificada (docs/assets.md); sem ela = antigo, cortada em 1.0.
# false = só a textura (como era até out/2026: lanterna branca)
const COR_VERTICE := true
const COR_K_SRGB := 255.0 / 128.0   # no albedo (sRGB) vira o COR_K do pingu2obj
# carroceria fechada (melhoria nossa: só a nossa câmera do piloto fica dentro
# dela). A casca do jogo só tem a face de fora e de dentro do Storm via-se a
# estrada pelas chapas. _face_de_dentro dá a face de dentro às chapas que não
# têm (as de 2 faces já modeladas ficam, senão piscam): na pintura ("white")
# vira FORRO (de dentro não se vê a pintura de fora espelhada), no resto a
# mesma textura.
# Trucks (lote 2): olhando pro lado da câmera do piloto, Shockwave, Jericho,
# Fireball, Goliath, Chimera e Lazarus mostravam o chão onde devia estar a
# porta; vale pros 13 (nos abertos só aparece a chapa por dentro, que é o certo)
const CABINE_FECHADA := ["BUGGY_12", "TRUCK_01", "TRUCK_02", "TRUCK_03", "TRUCK_04", "TRUCK_05",
	"TRUCK_06", "TRUCK_07", "TRUCK_08", "TRUCK_09", "TRUCK_10", "TRUCK_11", "TRUCK_12", "LAZARUS"]
const FORRO := Color(0.16, 0.16, 0.17)
# vidro das janelas (só o Lazarus): alfa da Dakar_window_8 do jogo (0x1B/0x80)
const VIDRO_ALFA := 27.0 / 128.0
# estepes NOSSOS (Matheus, nov/2026): o modelo do Lazarus tem SpareWheel01Centre
# e SpareWheel02Centre lado a lado na caçamba, mas o mapa do Jericho
# (TruckCompMap_B1) só põe roda no 01 e sobrava o buraco do 2º
const ESTEPES_NOSSOS := {"LAZARUS": ["SpareWheel01", "SpareWheel02"]}

# O jogo é mão esquerda (x direita, y cima, z frente; esquerda do jogo = x < 0
# no modelo) e o Godot é mão direita. Tudo que vem do jogo em frame do modelo
# (malhas, pontos, peças, volante, olho) fica em frame do JOGO embaixo do nó
# espelho (escala (-1, 1, 1) na origem do corpo). A física roda no frame do
# Godot (+X = esquerda): ponto do jogo entra nela por corpo(). Nunca converter
# a mesma coisa nos dois lugares.
const ESPELHO := Vector3(-1.0, 1.0, 1.0)
var espelho: Node3D             # filhos em frame do jogo (model_root, susp_vis, rodas)
var model_root: Node3D
var model_offset := Vector3.ZERO  # origem do modelo no frame do JOGO (dentro do espelho)
var sw_pivot: Node3D

# ---- parâmetros carregados do XML ----
var P := {}
var wheels: Array = []
var drive_curve: Dictionary
var fric_curve: Dictionary
var steer_curve: Dictionary
var pl_curva: Dictionary          # PreLoad/Force_vs_speed (mph -> kN, x ForceScale)
var ss_inc_curve: Dictionary
var ss_dec_zero: Dictionary
var ss_dec_full: Dictionary
var ss_inc_min: Dictionary
var ss_dec_zero_min: Dictionary
var ss_dec_full_min: Dictionary
var rate_inc_max: Dictionary
var rate_inc_min: Dictionary
var rate_dec_max: Dictionary
var rate_dec_min: Dictionary
var ps_rate: Dictionary
var ps_scale: Dictionary
var rtc_th: Dictionary        # RecoveryTorqueCutting (0x2120c0): ângulo onde começa,
var rtc_max: Dictionary       # onde corta tudo e quanto corta, pela velocidade
var rtc_cut: Dictionary
var mu_t := 1.0               # 0 = atrito mínimo do XML, 1 = máximo
var gears := PackedFloat32Array()
## física em C++ (fisica_cpp/, bin/atv4_fisica.gdextension): motor e câmbio
## por enquanto. null = sem a biblioteca ou ATV4_CPP=0 (tudo no GDScript).
var cpp: RefCounted = null
static var usar_cpp := ClassDB.class_exists("FisicaCarro") and OS.get_environment("ATV4_CPP") != "0"
## a biblioteca carregou? (F2 mostra; F3 liga/desliga o usar_cpp na hora)
static func cpp_carregou() -> bool:
	return ClassDB.class_exists("FisicaCarro")

# ---- estado ----
var steer := 0.0              # direção (-1..1), + = esquerda
var throttle := 0.0
var brake_in := 0.0
var gear := 1                 # -1 = ré, 0 = neutro
var rpm := 1000.0
var clutch := 1.0
var shift_timer := 0.0
var shift_to := 1
var manual := false
var limiter := false
var cstate := 0               # embreagem (0x314): 0 aberta, 1 engatando, 2 abrindo, 3 travada
var shift_flag := false       # troca em andamento: acelerador cai junto com a embreagem
var slip_sign := 0.0          # sinal da diferença de giro quando começou a engatar
var lim_k := 1.0              # fator do limitador de giro (rampa)
var eng_torque := 0.0         # torque líquido do motor (N·m)
var clutch_t := 0.0           # torque passando pela embreagem (N·m)
var want_rev := false         # pedido de ré (o câmbio abre, engata a ré e fecha)
var reverse_hold := 0.0
# pedais crus depois do 0x202df0 (corpo+0x37c / +0x38c); o throttle e o
# brake_in são os suavizados (+0x380 / +0x390). O câmbio e o "preso" leem o cru.
var steer_cx := 0.0            # direção crua (corpo+0x36c)
var thr_cx := 0.0
var brk_cx := 0.0
var rev_timer := 0.0          # veículo+0xb2c: espera do freio virar ré quando vinha andando
var ar_libera := false        # veículo+0xb30: soltou o acelerador nesse voo
# botão da embreagem (corpo+0x384 cru / +0x388 suavizado, InputRates/Clutch).
# O jogo não tem freio de mão: segurar abre a embreagem (0x20c558) e dar um
# toque virando e acelerando faz a "Clutch Turn" (powerslide, 0x214610)
var emb_in := 0.0
# freio que o piloto aperta (o botão, 0..1), sem o freio que o jogo segura
# parado (0x202df0) e zero de ré (o botão vira acelerador): só pro visual, a
# manete e o pedal da moto (comandos_moto, NOSSO)
var freio_mao := 0.0
# powerslide (0x214610): estado corpo+0x74c (0 nada, 1 crescendo, 2 ativo,
# 3 sumindo), quantidade 0x744, escala pela velocidade 0x748 e a embreagem do
# passo anterior 0x740
var ps_estado := 0
var ps_qtd := 0.0
var ps_esc := 0.0
var ps_emb_ant := 0.0
# corpo+0x540: o corte de recuperação (0x2120c0) subiu a patinada neste passo;
# aí a roda dentro da elipse não devolve a patinada (0x2101e0)
var rtc_patinou := false
var air_time := 0.0
var air_lat_state := 0        # empurrão lateral no ar (0x6f4): 0 nada, 1 direita, 2 esquerda
var air_lat_timer := 0.0
var air_lat_scale := 1.0
# inclinação do piloto (corpo+0x374 cru / +0x378 suavizado, InputRates/Pitch,
# o mesmo 0x241220 da direção): + = pra frente, - = pra trás. Todos os carros
# recebem, mas nos buggies e trucks os blocos que leem ela são 0 no XML
var lean := 0.0
var lean_cx := 0.0
var flip_tras := 0            # 0x4f0: Flip pra trás (0..3, 3 = armado)
var flip_frente := 0          # 0x4f4: Flip pra frente
# empinar / endo (0x213c00) e as escalas pelo ângulo com o chão (0x213fc8)
var esc_rolagem := 1.0        # 0x78c: some deitado de lado (empinar e peso pra frente)
var esc_dir := 1.0            # 0x790: escala da derrapagem empinado / no endo
var esc_moto := 1.0           # 0x794: rolagem da moto empinada (moto)
var bb_alvo := 0.0            # alvo de rolagem da moto (graus, 0x2138e8; diagnóstico)
var base_chao := Basis()      # esquerda, normal e frente do chão no último passo
var empinando := false        # 0x700: sem a resistência angular X neste passo
var acel_frente := 0.0        # 0x704: aceleração pra frente no chão (m/s²)
var _v_passo := Vector3.ZERO  # velocidade do passo anterior (pro 0x704)
var giro_local := Vector3.ZERO # giro no frame do corpo logo depois da resistência (o da RAM, rad/s)
# Bicycling (0x214af8): andar em 2 rodas com o botão virando forte
var bici := false             # 0x730
# PreLoad (0x213438, só ATV e moto): numa subida puxa e empurra o analógico e o
# veículo pula mais. O HUD (PRELOAD_BAR) lê pl_ok e pl_solta
var pl_estado := 0            # 0x6d0: 0 nada, 1 puxando, 2 empurrando
var pl_ok := false            # 0x6d4: subida, rápido e no chão (barra azul)
var pl_grav := 1.0            # 0x6d8: escala da gravidade depois de soltar
var pl_solta := 0.0           # 0x6dc: quanto soltou (0..1; barra vermelha)
var pl_t := 0.0               # 0x6e0: tempo empurrando
var pl_min := 0.0             # 0x6e4: inclinação mais pra trás
var pl_max := 0.0             # 0x6e8: inclinação mais pra frente
var pl_espera := 0.0          # 0x6ec: Wait_time depois de soltar
var pl_pendente := 0.0        # 0x6f0: carga pedida de fora (a IA do jogo, 0x350460)
# manobras do piloto (ATV e moto; carro/fisica/manobras.gd = piloto+0x2dc e o leitor de
# botões 0x396f00) e o piloto em cima (piloto+0x2b8 / veículo+0xa78)
const Manobras := preload("res://carro/fisica/manobras.gd")
signal caiu(motivo: int)      # 0x159978: o piloto caiu (1 tombou, 2 batida / pouso, 3 manobra)
# 0x1833d8: caído há mais de mCrashTimeBoredomThreshold (2 s) pede a reposição
# (0x15bd28) a cada passo; quem repõe é o main (jogador) ou a IA (rivais)
signal repor_queda
const Queda := preload("res://carro/fisica/queda.gd")
var queda = null              # carro/fisica/queda.gd (0x201f30), ATV e moto
var caido_t := 0.0            # piloto+0x2e0: tempo no chão
var motivo_queda := 0
var piloto_corpo: RigidBody3D = null   # piloto+0x60: o corpo do piloto jogado (nó do crash, 0x195760)
const Ragdoll := preload("res://carro/fisica/ragdoll.gd")
var ragdoll = null            # carro/fisica/ragdoll.gd: o piloto caído no ragdoll (0x196298)
var rival_ia := false         # pista/ia.gd: rival (ragdoll só com menos de 2 ativos, 0x196200)
var quedas_n := 0             # semente do sorteio do ragdoll (fixa por carro e queda)
var manobras = null
var n_reset := 0               # reset_to conta: a manobra da IA (pista/ia_manobra.gd) zera junto (0x3511a0)
var manobra_anim = null       # carro/piloto/manobra_anima.gd: o piloto animando a manobra (nó 0x191de8)
var piloto_no_carro := true
var manobra_pedido := -1      # testes: o último pedido do leitor de botões
var bici_t := 0.0             # 0x734
var bici_lado := 0.0          # 0x738 (+1 = lado esquerdo pra cima, no nosso frame)
var bici_rampa := 0.0         # 0x73c
var bici_btn_ant := false     # 0x72c
# estado do piloto do ATV (rider+0x2d8, 0x186670), nos sinais do jogo: d
# direção (+ = direita), r rolagem (y do eixo da direita), i inclinação, ar e
# vel em 0..1 (carro_cabine._estado_piloto_atv)
var piloto_atv := {"d": 0.0, "r": 0.0, "i": 0.0, "ar": 0.0, "vel": 0.0}
# estado do piloto da moto (rider+0x2d8, 0x186940; os índices do jogo em
# piloto.gd ESTADO_MOTO; carro_cabine._estado_piloto_moto) e a mola do corpo
# (rider+0x310, 0x1a8820: x e u no frame do corpo do jogo, u guardado no
# mundo, p = o ARSE no passo anterior; out = o 0x1a8a98)
var piloto_moto := PackedFloat32Array()
# prints e testes: índices do piloto_moto presos num valor depois da conta do
# quadro ({7: 0.0} = pés nas pedaleiras parado; travar no script do teste não
# serve: o carro soma 1.9 x dt no 7 antes da pose)
var piloto_moto_fixo := {}
var mola_moto := {"x": Vector3.ZERO, "u": Vector3.ZERO, "p": Vector3.ZERO, "ok": false, "out": Vector3.ZERO}
# câmera do guidão com as luvas (NOSSO): o main põe a câmera sem o olhar
# livre (frame do carro) e o cotovelo vai pra essa direção dela, fora da tela
# (piloto.antebraco_fixo); null = pose do jogo
var luvas_olho = null
# pra fora e pra baixo, na câmera (tests/teste_braco_guidao.gd: 55, 60 deixa
# a tela limpa em todas as poses e o maior olhar livre; a pose parada do jogo
# põe o cotovelo em 54, 49)
var COTOVELO_LADO := deg_to_rad(55.0)
var COTOVELO_CIMA := deg_to_rad(60.0)
# empinando a câmera olha pra baixo (luvas_olha, o guidao_olha do main) e a
# borda do corte entrava na tela (o Matheus dez/2026: "empinando muito as
# mãos somem"; moto a 67°, ATV a 50°): o lado abre junto, COTOVELO_OLHA x o
# olhar (só pra baixo). Um lado fixo maior não servia pra todos (o Hawk pedia
# 62, a Cyclone 60) e mudava a pose aprovada parado. teste_luvas_empina
const COTOVELO_OLHA := 0.5
var luvas_olha := 0.0            # rad, + = a câmera do guidão olhando mais pra baixo
var sideslip := 0.0          # rad, + = bico à direita da trajetória (0x6c0 do jogo com sinal trocado)
var grounded := 0

# tremida das rodas no chão (0x202760, só visual). A cada passo de física do
# jogo (50 Hz no PAL) cada roda no chão sorteia um deslocamento do curso:
# amp = min(1, WheelJitter * 0.06392613 * v) e tremida = amp * (U*0.075 - 0.0375),
# com v a velocidade no plano do chão (m/s) e U do gerador do piloto
# (x = x*31415821 + 1 mod 2^30). A traseira direita do jogo copia a esquerda.
# WheelJitter vem do Materials.xml da pista, pelo material do chão embaixo de
# cada roda (W+0x140, terrain.gd): 0.3 na terra/cascalho do RX_01, 0 no asfalto.
# No ar a roda fica com o último material (o jogo não mexe no W+0x140).
const JIT_K := 0.06392613     # 2.2374146 / 35: amplitude cheia a 35 mph com WheelJitter 1
# medidor de CPU por parte do passo (PERF_CARRO=1; tests/medir/medir_cpu.gd imprime)
static var perf_on: bool = OS.has_environment("PERF_CARRO")
static var perf := {}


static func _pf(nome: String, t0: int) -> int:
	var t := Time.get_ticks_usec()
	perf[nome] = perf.get(nome, 0) + (t - t0)
	return t


const JIT_HZ := 50.0          # passo de física do PAL (FUN_00172778)
var surface_jitter := 0.3     # sem terreno (teste no plano): terra (Material_1 DIRT/COMMON)
var terrain = null            # terrain.gd (main.gd põe): material do chão por roda
var objetos = null            # objetos_rx01.gd (main.gd põe): caixas de água
## água (0x201c20, por quadro): veículo+0xae8 = a água da última roda testada
## (null = fora) e veículo+0xaec+4i = profundidade de cada roda (superfície -
## fundo da roda; > 0 = dentro). Usada no arrasto, na lama, no espirro e no som
var agua = null
var agua_prof := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
## registro da água (DAT_007f4bf8+0x20, igual no RX01 e no Hinter Valley):
## DustColour 0, DustType Water, WheelDirtAlpha 0, WheelDirtRate 30
const AGUA_REG := {"DustColour": Color(0, 0, 0, 0), "DustType": "Water",
	"WheelDirtAlpha": 0.0, "WheelDirtRate": 30.0}
var jit_seed := 0
var jit_acc := 0.0
var spd_ground := 0.0         # corpo+0x440: velocidade no plano do chão (m/s)
var n_chao := Vector3.UP      # corpo+0x3f0: normal do chão (rodas no chão; no ar a de cima), pra IA
# catchup aplicado na física (0x353408; só os rivais, o jogador fica em 1 na RAM)
var mult_pot := 1.0          # corpo+0x720: x torque do motor (0x2113e0 rodas, 0x20c7a8 embreagem)
var mult_sub := 1.0          # corpo+0x724: x subesterço (0x20ede8 direção, 0x214328 IA)
var jit_order := []           # índices das rodas na ordem do jogo: FL, RL, FR, RR
var jitter_chao := 0.0        # veículo+0xac0: média do WheelJitter embaixo de FL, RL, FR no chão (câmera)
# batida (0x215140): a cada passo o jogo guarda os contatos do casco por
# |contato+0x64| = velocidade do ponto na normal (m/s) e a câmera lê o maior
# (camera_jitter.gd). Aqui o solver do Godot já tirou essa velocidade quando o
# contato aparece, então vale a velocidade do ponto ANTES do passo que achou o
# contato. No save state da batida (crash_Storm): parede de pedra, outro corpo
# nenhum, 4.86 m/s num registro velho e 0.08 m/s encostado.
var batida := 0.0             # corpo+0x7a0: maior velocidade de contato do último passo (m/s)
var contatos := 0             # corpo+0x5a4: contatos do casco no último passo (pista/truques.gd)
var fantasma := false         # veículo+0xb28 = 0: sem batida com outro carro (reposição, pista/repor_carro.gd)
# o contato com o mundo fixo mais forte do passo, pro som da batida (0x36e7a8):
# {vn, r (ponto - centro), mat}; vazio sem contato
var contato_som := {}
# o contato mais forte do casco no passo (registro corpo+0x7a0 + corpo+0x860
# x 0x40, o que a queda do piloto lê): {vn, n (saindo do que foi batido),
# r (ponto - centro), outro (null = chão e parede), carro}; vazio sem contato
var contato_forte := {}
var batida_max := 0.0         # testes
var _v_antes := Vector3.ZERO
var _w_antes := Vector3.ZERO
var _v_prev := Vector3.ZERO   # corpo+0x00 / +0x10: velocidade e giro no começo do último passo
var _w_prev := Vector3.ZERO

# melhoria nossa: o volante treme (as mãos vão junto pela IK). No jogo ele não
# treme; a força vem do que o jogo usa pra sacudir o CONTROLE e pro som:
#   vibracao (0x202ab8, motor pequeno do controle, só com roda no chão):
#     0.07 x U(0.1, 0.9) x (1.5 |v lateral| + 15 se patinando abaixo de 20 mph
#     + 0.3356 |v| se alguma roda travada), + 0.07 x 0.25 |v| em 10% dos passos
#   pancada: pouso depois de mais de 0.1 s no ar (0x370df0: 0.5 + 0.5 min(1, t))
#     e suspensão afundando rápido acima de 20 mph (0x36e498/0x36e2d8, limites
#     Small/Large do "Buggy" no SoundDatabase.xml)
#   terra: a tremida do curso das rodas da frente (0x202760), uma contra a outra
# Os graus são escolha nossa. VOLANTE_TREME = false deixa parado.
const VOLANTE_TREME := true
const TREME_GRAUS := 2.5          # giro com vibracao 1
const TREME_PANCADA_GRAUS := 6.0  # tranco com pancada 1
const TREME_TERRA := 60.0         # graus por metro de diferença no curso das rodas da frente
const TREME_SUAVE := 0.015        # s: o volante segue o sorteio com essa constante
const PANCADA_SOLTA := 0.15       # s: o tranco some com essa constante
const SUSP_ESCALA := 3.4375       # SuspensionScale (SoundDatabase.xml, Model, igual nos 12 buggies)
const SUSP_PEQUENA := 0.4945      # Suspension "Buggy": Small Threshold
const SUSP_GRANDE := 0.6563       # Large Threshold
const SUSP_VEL := 8.938889        # 20 mph: abaixo disso o 0x36e498 não toca a suspensão
var vibracao := 0.0
var pancada := 0.0
var treme := 0.0                  # rad somados ao giro do volante
var _treme_alvo := 0.0
var susp_taxa := 0.0              # dono do som +0x178: d(suspensão)/dt filtrado de FL e RL
var _susp_ant := [0.0, 0.0]       # roda do som +0x164 de FL e RL
var _susp_acima := [false, false]
var ar_som := 0.0                 # tempo no ar contado pelo som (0x370df0)
var pouso := 0.0                  # > 0 no passo em que pousou: volume do pouso (0x370df0)

var stf_blend := 0.0          # 0x474: quanto da força pra frente veio da derrapagem
var drive_slip := 0.0         # maior patinada (0x610) das rodas de tração (HUD e testes)
# giro das rodas por torque (0x2113e0 + 0x2484c8). Cada roda tem giro w.omega
# (W+0x48, rad/s), ângulo w.spin (W+0x4c) e inércia w.inercia (W+0x3c = Mass x
# raio² / 2). No chão o giro segue a velocidade prevista do carro x (1 + 0x610);
# a patinada medida w.sr (0x600 = giro x raio / v - 1, 0x20df58) é a que o ABS,
# a trava e a embreagem forçada leem. O giro do motor vem do w.omega.
const GIRO_LIVRE := PI        # DAT_005506c4 = 180°/s²: o que a roda solta perde no ar
var v_ref := 0.0              # 0x211e48: velocidade pra frente prevista no fim do passo
var preso := false            # 0x890: acelerando parado sem sair do lugar
var preso_t := 0.0            # 0x894
var preso_pos := Vector3.ZERO # 0x870
var pos_ant := Vector3.ZERO   # 0x880: posição antes do último passo
# roda travando (0x210908, globais 0x5506a4..b4): acima de 2 mph, roda sem ABS
# segurando com patinada abaixo de -0.25 tem a força virada contra o deslize
# do contato (rampa linear até -1, aí fica toda contra). Nos buggies o ABS
# (Enable_ABS) solta o freio em -0.2, então o pedal não chega a travar.
const TRAVA_MPH := 2.0
const TRAVA_INI := -0.25
const TRAVA_FIM := -1.0
var test_input = null         # {thr, brk, steer} pra testes automáticos
var som_3d := false           # rival da IA (pista/ia.gd): motor e pneus em som 3D preso no carro
# rival longe da câmera (pista/ia.gd põe a cada passo; NOSSO, só CPU): sem
# braços do piloto nem suspensão visual (longe_vis) e sem o som de pneu e
# suspensão (longe_som: além do alcance do som 3D). A física não muda.
var longe_vis := false
var longe_som := false
var direcao_direta := false   # rival da IA: a direção vai direto (na RAM os rivais têm cru = suavizado)
var _contato_carro := {}      # batida com outro carro neste passo (carro/fisica/batida_carros.gd)
var outros_carros: Array = []  # RIDs dos outros carros: as rodas não pisam neles (batida_carros.separar)


## batida com outro carro: entra no som (patch Vehicle), na tremida da
## câmera e na queda do piloto do próximo _batida_passo (n saindo do outro)
func contato_carro(vn: float, r: Vector3, n := Vector3.UP, outro = null) -> void:
	if _contato_carro.is_empty() or vn > _contato_carro.vn:
		_contato_carro = {"vn": vn, "r": r, "mat": false, "n": n, "outro": outro, "carro": true}
# largada da corrida (pista/corrida.gd): o jogador acelera com o carro preso
# (embreagem aberta, freio ignorado: segurar o freio parado engataria a ré).
# É a espera 0x205210 (veículo+0xb38 = 1, corpo+0x5ac = 1)
var largada_presa := false
# espera do portão (CL01, 0x205230: veículo+0xb38 = 1, corpo+0x5b4 = 1,
# 0x5ac = 0): o carro anda (bate no portão e volta), mas a 0xb38 não deixa
# engatar a ré (0x202df0 conta como andando), trocar marcha nem usar o botão
# da embreagem (0x241128 com false), e o 0x5b4 desliga empinar / endo
# (0x213c00 volta antes, sem as escalas do 0x213fc8) e a direção (0x20ede8
# zera a curvatura 0x6c8, as rodas 0x3c0 e a direção do piloto 0x3c4; o peso
# do piloto pro lado, 0x20e160 com a 0x370, continua: ele só inclina). O
# 0x5b4 também pula o limite da ré (0x20c278, 0x20e8d8): sem efeito aqui
# (sem ré e o batente volta a 15 mph, abaixo dos 25 / 30 mph do
# ReverseSpeedLimit): não portado
var largada_trava := false
# false desliga TUDO que passa pelo _tem neste carro (melhorias e também
# poeira, pedras, lascas, sujeira: os testes usam pra um carro "leve"). O
# modo fiel (só as melhorias NOSSAS, o resto fica) é o melhorias.gd
var melhorias := true
# melhorias desligadas só neste carro (nomes de _tem). Nos trucks main.gd e
# print_tela põem PENDENTES_TRUCK: cada uma sai daqui quando for ligada e
# conferida neles (lote 1, out/2026: luzes, farol e fumaça; o som do motor
# veio antes, com os 13 motores dos trucks; lote 2: volante e mãos)
var desligadas := []
const PENDENTES_TRUCK := []


## TEMPO_CARGA=1: quanto cada etapa da carga do carro leva (ms)
var _t_carga := 0
func _marca(etapa: String) -> void:
	if OS.get_environment("TEMPO_CARGA") != "1":
		return
	var t := Time.get_ticks_msec()
	print("  carga %-18s %6d ms" % [etapa, t - _t_carga])
	_t_carga = t


## parte ligada neste carro (melhoria NOSSA: também pelo melhorias.gd)
## pasta do carro (pintura, camadas, resgatadas): a do pecas.json. Não é a
## do model_path: com o chassi escolhido (ATV) o Body vem de chassis_atv/
func pasta_carro() -> String:
	return asset_dir if asset_dir != "" else model_path.get_base_dir()


func _tem(nome: String) -> bool:
	return melhorias and not (nome in desligadas) and Melhorias.ligada(nome)


## direção que as rodas e o piloto mostram (0x20ede8: corpo+0x3c0 / 0x3c4
## seguem a 0x370, e ficam 0 na espera do portão, a 0x5b4)
func direcao_vis() -> float:
	return 0.0 if largada_trava else steer


## chave do carro nas tabelas por carro: o vehicle_id, menos nos bônus (o
## Lazarus usa o id do Jericho, TRUCK_04, e as motos antigas o da Racoon e
## da Trailhog, BIKE_01 e 03, pras peças de fábrica)
func chave() -> String:
	if asset_dir.ends_with("truck_bonus"):
		return "LAZARUS"
	if asset_dir.get_file().begins_with("bike_bonus"):
		return asset_dir.get_file().to_upper()      # BIKE_BONUS_01 e 02
	return vehicle_id


## ponto do modelo do jogo -> frame do corpo no Godot (física, câmera)
func corpo(p: Vector3) -> Vector3:
	return (p + model_offset) * ESPELHO


## frame do corpo no Godot -> ponto do modelo do jogo
func jogo(q: Vector3) -> Vector3:
	return q * ESPELHO - model_offset


# câmera de primeira pessoa (não existe no jogo; é do remake). O olho fica
# centralizado atrás do volante de cada carro (pecas.json, tools/volante.py):
# FP_UP acima e FP_BACK atrás do centro do aro. Sem volante, usa o banco
# (ponto ARSE + EYE_FROM_ARSE, medido no Renegade).
# Calibrado pelos prints dos 12 carros contra a referência do Matheus (cockpit
# do Dirt Rally 2.0: horizonte perto do meio, volante cortado embaixo, muita
# estrada pelo para-brisa)
# Os valores abaixo são o padrão; cada carro tem os seus em main.gd VEHICLES "fp".
var FP_FOV := 65.0            # graus na vertical (KEEP_HEIGHT), igual em todos
var FP_PITCH := 0.10          # quanto olha pra baixo (componente -y da direção, ~6°)
var FP_NEAR := 0.05
var FP_UP := 0.35             # olho acima do centro do volante (m)
var FP_BACK := 0.50           # olho atrás do centro do volante (m)
var FP_VOLANTE := true        # olho pelo volante (false = pelo banco)
# ATV (NOSSO, dez/2026, o Matheus mandou a foto de uma câmera de capacete
# num quadriciclo): olho FP_UP acima e FP_BACK atrás do meio das manoplas
# (HAND_RIGHT / HAND_LEFT do .pts), inclinação 0.19 (~11° pra baixo); as
# medidas de cada ATV são dele (main.ATVS "fp")
# empinou (bico pra cima em relação ao chão) a câmera olha mais pra baixo,
# bico pra baixo olha mais pra cima: essa fração do ângulo (NOSSO, o Matheus
# pediu "nada exagerado, só pra se achar no caminho")
const FP_COMPENSA_ATV := 0.4
const FP_COMPENSA_SUAVE := 0.15   # s
# quanto o olho do ATV acompanha a cabeça do piloto (NOSSO): pra frente
# inclinado 0.53 m x 0.35 = 18 cm (o guidão continua na tela)
const OLHO_SEGUE_CABECA := 0.35


func forward() -> Vector3:
	return global_transform.basis.z


## sinal do jogo: 0 conta como +
static func _sinal(x: float) -> float:
	return -1.0 if x < 0.0 else 1.0


## o piloto está fora do carro (corpo do crash ou ragdoll)
func piloto_fora() -> bool:
	return piloto_corpo != null or ragdoll != null
