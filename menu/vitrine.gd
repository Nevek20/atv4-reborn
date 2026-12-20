extends SubViewport
## O render 3D do front-end (cDOPinguRenderer, gerente 0x3d8640): o veículo na
## pré-corrida pela cena PRE_RACE do Setup/GARAGE.xml (data/garage.xml, pelo
## tools/fex_jogo.py; leitor 0x3da080), e o pneu (NOSSO).
##
## Do jogo:
##   - cena por classe (Version ATV / Bike / Buggy / Truck; 0x3d9b68): o
##     veículo em (VehiclePosX, 0, VehiclePosZ), só ele (0x3d8188 com o bit 1:
##     sem piloto);
##   - câmera (0x3dab10 / 0x3db698): em (Radius sen(pi P), Height,
##     Radius cos(pi P)) em volta da origem, olhando na direção (0, LookY, 0)
##     - Ry(LookX) (pos - (0, LookY, 0)): sem LookX, pra (0, 2 LookY, 0) (RAM
##     do save state 07; LookX em radianos); a pré-corrida começa no keyframe Intro e vai pro Default
##     em TransitionTime com sen((1 - resta) pi/2) (0x3daa00 / 0x3dad70);
##   - giro manual (AllowManualX, 0x3dad70): velocidade += entrada x dt (x3
##     invertendo), presa em +-0.3, sem entrada volta pra 0 a 0.5/s; o ângulo
##     anda velocidade x 0.05 por quadro e dá a volta em +-1;
##   - luzes (0x3d8640): ambiente LightAmbient, uma de (sen(2 pi LightPos),
##     LightHeight, cos(2 pi LightPos)) pro LightTarget com LightBrightness e
##     outra da câmera pro LightTarget com CameraLightBrightness;
##   - onde fica (0x3d8640): o próprio ID_NEW_PINGURENDERER da LAYER_FIXED com
##     o retângulo trocado por (RenderPos - RenderScale, 2 x RenderScale) na
##     tela (RAM do save state 07: [-0.114, -0.941, 1.216, 2.0] com a cena do
##     ATV); câmera com zoom 1 (0x2e0c40) e o aspecto (alt/larg)/(4/3): a
##     meia-largura fica 0.5 (0x64eec8; a vertical abre no retângulo alto);
##   - aparece e some a 3/s.
##   - o veículo fica com a origem do modelo em y = HeightAboveGround da
##     tabela Vehicles (0x3dc0d0 acha a linha, 0x3dc3d0 põe no Y).
## Luz de estúdio (NOSSO, melhoria vitrine_luz; o Matheus pediu: "a
## iluminação dos veículos estão esquisitas, pode fazer algo bonito?"): os
## números do GARAGE.xml são da conta do PS2 (luz por vértice); no Godot
## saíam chapados, sem volume. Fica a direção da luz do jogo, com sombra
## macia, uma luz de contorno atrás do veículo, o reflexo de um céu de
## estúdio (o ambiente é o do jogo), tonemap filmic, MSAA 4x, verniz na
## pintura e a sombra no chão.
## No modo fiel volta a do jogo.
## Piloto (classe da garagem 0x3de5c0, por quadro 0x3dedc0; bit 2 do 0x3d8188):
##   - MALE_HIGH / FEMALE_HIGH pelo sexo do perfil, textura montada pelas
##     escolhas (heap "GarageRider", 0x3de070; a roupa pronta Fury no lugar);
##   - em (RiderPosX, RiderPosY, RiderPosZ) da cena girado 2 pi RiderRot em
##     volta de y (0x3d8640 -> 0x3de228);
##   - IDLE_LOOP em volta; a cada 5ª volta o IDLE_CHECK_GLOVES (o tempo passa
##     da duração: tira a duração e conta uma volta; o IDLE_CHECK_BOOTS ele
##     carrega e nunca toca);
##   - rabo de cavalo só na piloto, com o passo preso em 3 quadros (3 / fps).
##   - a cena GARAGE desenha veículo e piloto (0x3e01b0: bits 3), a RIDER só o
##     piloto (0x3f0560, 0x3edcd8 no Paint Shop do piloto: bit 2).
## NOSSO: o carro é o do jogo montado pelo car.gd (pintura e peças da oficina),
## assentado na física num chão invisível com o giro travado (no jogo a pose
## das rodas vem da tabela Vehicles: FrontSuspension, RearSuspension e os
## deslocamentos, 0x221f00); teclado e mouse giram; o pneu 3D girando (no jogo
## é a foto ID_TIRE_SPRITE, que fica no modo fiel).

const GARAGE := "res://data/garage.xml"
const Main := preload("res://main.gd")
const Car := preload("res://carro/car.gd")
const Pecas := preload("res://carro/dados/pecas.gd")
const Pintura := preload("res://carro/visual/pintura.gd")
const Melhorias := preload("res://melhorias.gd")
const Piloto := preload("res://carro/piloto/piloto.gd")
const PilotoPintura := preload("res://carro/piloto/piloto_pintura.gd")
const PILOTO_DIR := "res://assets/piloto"
const GLOVES_CADA := 5           # 0x3dedc0: volta % 5 == 0 (e > 0) = IDLE_CHECK_GLOVES
const RABO_QUADROS := 3.0        # 0x3dedc0: o rabo anda no máximo 3 / fps por chamada
const FPS_JOGO := 50.0           # PAL
# luz de estúdio (vitrine_luz, NOSSO): energia em cima da do GARAGE.xml
const ESTUDIO_CHAVE := Color(1.0, 0.95, 0.88)   # a luz do jogo, morna
const ESTUDIO_CHAVE_K := 1.4
const ESTUDIO_CAM_K := 0.35                      # a da câmera vira só um preenchimento
const ESTUDIO_CONTORNO := Color(1.0, 0.98, 0.95) # atrás do veículo (fria deixava pneu e branco azuis)
const ESTUDIO_CONTORNO_E := 0.45
const ESTUDIO_AMB_E := 1.0                       # x o LightAmbient do jogo
const ESTUDIO_SOMBRA_A := 0.65                   # a sombra do chão no meio
# câmera do render: zoom 1 (0x2e0c40) e o aspecto (alt/larg do retângulo)/(4/3):
# a meia-largura fica 0.5 / zoom (na tela 4:3 a meia-altura dá os 0.375 da
# câmera da corrida); no retângulo alto da cena a vertical abre (~63° no ATV)
const MEIA_LARGURA := 0.5
const FADE := 3.0                # alfa do render por segundo (0x3d8640)
const QUADRO := 0.02             # o giro anda por quadro (PAL, 50 Hz)
const GIRO_MAX := 0.3            # 0x3dad70
const GIRO_PASSO := 0.05
const GIRO_SOLTA := 0.5
const GIRO_INVERTE := 3.0
const ASSENTA := 1.2             # s de física escondido até o carro assentar (NOSSO)
# o que o carro da vitrine não precisa (sem piloto: a cena PRE_RACE só tem o veículo)
const DESLIGAR := ["piloto", "som_motor", "poeira", "pedras", "lascas", "fumaca", "motor_treme", "motor_anima",
	"volante_treme", "luzes", "farol", "farol_atv", "re_lanterna",
	"sujeira"]   # na garagem o veículo é limpo e montar as camadas custava até 78 ms
const CACHE_MAX := 3             # carros montados que ficam guardados (NOSSO: ir e voltar não remonta)

static var _cenas := {}          # "PRE_RACE/Buggy" -> cena
static var _veiculos := {}       # "BUGGY_01" -> a linha da tabela Vehicles (pose do menu)

var cena := {}
var classe := ""
var alfa := 0.0
var mostrar := false
var giro := 0.0                  # entrada do jogador (-1..1; + = direita)
var vel_giro := 0.0              # 0x3a da câmera
var cam: Camera3D
var _sol: DirectionalLight3D
var _luz_cam: DirectionalLight3D
var _contorno: DirectionalLight3D               # luz de contorno (vitrine_luz)
var _sombra: MeshInstance3D                     # sombra no chão (vitrine_luz)
var _ceu: Sky
var _amb: Environment
var _cam := {}                   # h, lx, ly, r, p de agora
var _de := {}                    # o keyframe do começo da transição
var _para := {}                  # o keyframe de destino (Default)
var _kf_nome := "Default"        # nome do keyframe de destino (a garagem usa outros)
var _resta := 0.0                # transição (TransitionTime -> 0)
var _quadro := 0.0
var carro = null                 # car.gd montado (vitrine)
## carros já montados, guardados escondidos (NOSSO): trocar de veículo
## custava 70 a 150 ms de tela congelada; voltar num que já foi montado é
## de graça. remontar() joga fora (peça ou pintura nova)
var _cache: Array = []           # [{chave, no}], o último usado no fim
## o carro pedido mas ainda não montado: monta no quadro SEGUINTE, pra tela
## de carregamento aparecer antes da travada (o Matheus: "congelar é mt ruim")
var _pedido = null
var carregando := false          # o front-end desenha a tela de carregamento
var _assenta := 0.0
var _centro := Vector3.ZERO      # a origem da cena (o veículo está em VehiclePos dela)
var _hag := 0.0                  # HeightAboveGround do veículo (0x3dc3d0: o Y dele na cena)
var pneu: MeshInstance3D = null
var _pneu_de := ""
var modo := "veiculo"            # "veiculo", "piloto" (só ele) ou "pneu"
var com_piloto := false          # a cena desenha o piloto (GARAGE: com o veículo; RIDER: só ele)
var piloto_no: Node3D = null     # em RiderPos, girado, com o x espelhado (frame do jogo)
var piloto = null                # carro/piloto/piloto.gd
var _pp: RefCounted = null       # piloto_pintura.gd
var _pil_sexo := ""
var _pil_esc = null              # escolhas já pintadas
## cor que o Paint Shop está pré-visualizando (NOSSO): fica guardada aqui pra
## valer também quando o carro monta depois (mexer na cor enquanto ele ainda
## estava montando não pegava; o Matheus: "mudar a cor do veiculo n funciona")
var cores_previa = null
var _pil_t := 0.0                # 0x3dedc0: tempo do clipe (+0x34)
var _pil_voltas := 0             # voltas do clipe (+0x48)
var _pil_clipe := ""             # o clipe de agora (+0x18)
## quadros que o SubViewport já desenhou desde que ligou (NOSSO): o Godot não
## limpa a textura do render ao criar nem ao mudar de tamanho, e o que estava
## na memória de vídeo aparecia por um quadro (o Matheus: "quando nada fica
## selecionado, fica essa textura bugada"). Só desenha com >= QUADROS_PRONTO
var _quadros := 0
const QUADROS_PRONTO := 1


func _ready() -> void:
	own_world_3d = true
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	cam = Camera3D.new()
	# a câmera da vitrine anda no _process (a transição e o giro do menu): sem
	# a interpolação da física (o Godot avisava a cada quadro no log)
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = rad_to_deg(2.0 * atan(MEIA_LARGURA))
	cam.near = 0.05
	cam.far = 1000.0                 # 0x64eec8: 1000
	add_child(cam)
	var we := WorldEnvironment.new()
	_amb = Environment.new()
	_amb.background_mode = Environment.BG_CLEAR_COLOR
	_amb.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_amb.tonemap_mode = Environment.TONE_MAPPER_LINEAR   # o PS2 não tem tonemap
	we.environment = _amb
	add_child(we)
	_sol = DirectionalLight3D.new()
	add_child(_sol)
	_luz_cam = DirectionalLight3D.new()
	add_child(_luz_cam)
	_contorno = DirectionalLight3D.new()
	_contorno.light_energy = 0.0
	_contorno.light_cull_mask = 0xFFFFF & ~(1 << (CAMADA_RODA - 1))
	add_child(_contorno)
	_sombra = MeshInstance3D.new()
	_sombra.visible = false
	add_child(_sombra)
	# chão invisível pro carro assentar (NOSSO)
	var chao := StaticBody3D.new()
	chao.collision_layer = 0xFFFFFFFF
	chao.collision_mask = 0xFFFFFFFF
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(60, 1, 60)
	cs.shape = bx
	cs.position = Vector3(0, -0.5, 0)
	chao.add_child(cs)
	add_child(chao)


## as cenas do GARAGE.xml: {"NOME/Version": {atributos (float), tempo, kf: {nome: {...}}}}
static func cenas() -> Dictionary:
	if not _cenas.is_empty() or not FileAccess.file_exists(GARAGE):
		return _cenas
	var x := XMLParser.new()
	if x.open(GARAGE) != OK:
		return _cenas
	var atual := {}
	while x.read() == OK:
		if x.get_node_type() != XMLParser.NODE_ELEMENT:
			continue
		var n := x.get_node_name()
		var at := {}
		for i in x.get_attribute_count():
			at[x.get_attribute_name(i)] = x.get_attribute_value(i)
		match n:
			"Vehicle":
				var lv := {}
				for k in at:
					lv[k] = float(at[k]) if String(at[k]).is_valid_float() else at[k]
				_veiculos[String(at.get("Name", "")).to_upper()] = lv
			"Scene":
				atual = {"kf": {}, "tempo": 1.0}
				for k in at:
					atual[k] = float(at[k]) if String(at[k]).is_valid_float() else at[k]
				_cenas["%s/%s" % [at.get("Name", ""), at.get("Version", "")]] = atual
			"Camera":
				if not atual.is_empty():
					atual.tempo = float(at.get("TransitionTime", "1"))
			"KeyFrame":
				if not atual.is_empty():
					atual.kf[at.get("Name", "")] = {"h": float(at.get("Height", "0")), "lx": float(at.get("LookX", "0")),
						"ly": float(at.get("LookY", "0")), "r": float(at.get("Radius", "1")),
						"p": float(at.get("PivotAngle", "0")), "mx": at.get("AllowManualX", "false") == "true",
						"my": at.get("AllowManualY", "false") == "true"}
	return _cenas


## o retângulo do render na tela (NDC, filho da LAYER_FIXED): [x, y, w, h]
## (0x3d8640: RenderPos - RenderScale, 2 x RenderScale)
func retangulo() -> Array:
	if cena.is_empty():
		return [-1, -1, 2, 2]
	var px := float(cena.get("RenderPosX", 0.0))
	var py := float(cena.get("RenderPosY", 0.0))
	var sx := float(cena.get("RenderScaleX", 1.0))
	var sy := float(cena.get("RenderScaleY", 1.0))
	return [px - sx, py - sy, 2.0 * sx, 2.0 * sy]


## mostra o veículo v da classe (PRE_RACE/<classe>), Intro -> Default; monta o
## carro de novo só se mudou
## cena_nome / quadro: a pré-corrida usa PRE_RACE (Intro -> Default); a
## garagem usa as cenas GARAGE (quadros Vehicle e Rider) e VEHICLE (Default
## e ChangeVehicle) do mesmo GARAGE.xml
func veiculo(v: Dictionary, cl: String, cena_nome := "PRE_RACE", quadro := "Default", pil = null) -> void:
	var modo_antes := modo
	modo = "veiculo"
	_kf_nome = quadro
	com_piloto = pil != null
	if com_piloto:
		_montar_piloto(pil)
	var c: Dictionary = cenas().get(cena_nome + "/" + cl, {})
	if c.is_empty():
		return
	var novo := carro == null or not is_instance_valid(carro) or String(carro.get_meta("veh_dir", "")) != String(v.get("dir", "")) \
		or cl != classe
	# só o keyframe mudou (a garagem trocando de tela, 0x3db4e8): a câmera vai
	# de onde está pro novo, sem apagar o render
	var so_quadro := not novo and mostrar and modo_antes == "veiculo" and cena == c
	cena = c
	classe = cl
	_luzes()
	var cam_antes := _cam.duplicate()
	_comecar_camera()
	if so_quadro and not cam_antes.is_empty():
		_de = cam_antes
		_cam = cam_antes.duplicate()
	if novo:
		_pedir_carro(v)
	elif carro and is_instance_valid(carro):
		carro.visible = true
	if pneu:
		pneu.visible = false
	mostrar = true
	if not so_quadro:
		alfa = 0.0                    # 0x3d8188: o render começa apagado


## só o piloto (cena RIDER, Version ""): esc = as escolhas do perfil
## (PilotoPintura.salvas); troca de keyframe com a mesma cena vai de onde
## a câmera está, sem apagar
func piloto_cena(cena_nome: String, quadro: String, esc: Dictionary) -> void:
	var c: Dictionary = cenas().get(cena_nome + "/", {})
	if c.is_empty() or not _montar_piloto(esc):
		esconder()
		return
	var so_quadro := mostrar and modo == "piloto" and cena == c
	modo = "piloto"
	com_piloto = true
	_kf_nome = quadro
	cena = c
	classe = ""
	if carro and is_instance_valid(carro):
		carro.visible = false
	if pneu:
		pneu.visible = false
	_centro = Vector3.ZERO
	_luzes()
	var cam_antes := _cam.duplicate()
	_comecar_camera()
	if so_quadro and not cam_antes.is_empty():
		_de = cam_antes
		_cam = cam_antes.duplicate()
	mostrar = true
	if not so_quadro:
		alfa = 0.0
	_ligar_render()


## monta o piloto (sexo novo = outro modelo) e pinta com as escolhas
## (só se mudaram); false sem os assets (tools/piloto.py)
func _montar_piloto(esc: Dictionary) -> bool:
	if _pp == null:
		_pp = PilotoPintura.carregar()
	var sexo := "m"
	if _pp and String(_pp.completo(esc).get("sexo", "m")) == "f" and FileAccess.file_exists(PILOTO_DIR.path_join("piloto_f.json")):
		sexo = "f"
	if piloto == null or not is_instance_valid(piloto) or sexo != _pil_sexo:
		if piloto_no and is_instance_valid(piloto_no):
			piloto_no.queue_free()
		piloto_no = null
		piloto = null
		var p = Piloto.new()
		if not p.carregar(PILOTO_DIR, BaseMaterial3D.CULL_BACK, "piloto_f.json" if sexo == "f" else "piloto.json") \
				or not p.carregar_menu(PILOTO_DIR):
			p.free()
			return false
		piloto_no = Node3D.new()
		piloto_no.name = "Piloto"
		add_child(piloto_no)
		piloto_no.add_child(p)
		piloto = p
		_pil_sexo = sexo
		_pil_esc = null
		_pil_t = 0.0
		_pil_voltas = 0
		_pil_clipe = ""
		_piloto_passo(0.0)
		if piloto.rabo:
			piloto.rabo.assentar()        # em pé: o pescoço não é o do sentado
		if modo in ["veiculo", "piloto"]:
			_luzes()
	piloto_escolhas(esc)
	return true


## repinta o piloto (a roupa pronta, se escolhida, no lugar da montada);
## sexo novo monta de novo
func piloto_escolhas(esc: Dictionary) -> void:
	if piloto == null or not is_instance_valid(piloto) or _pp == null:
		return
	if _pil_esc != null and esc == _pil_esc:
		return
	var sexo := "f" if String(_pp.completo(esc).get("sexo", "m")) == "f" and FileAccess.file_exists(PILOTO_DIR.path_join("piloto_f.json")) else "m"
	if sexo != _pil_sexo:
		_montar_piloto(esc)
		return
	_pil_esc = esc.duplicate(true)
	var r := String(esc.get("resgatada", ""))
	var pronta: Texture2D = PilotoPintura.textura_resgatada(r) if r != "" else null
	piloto.pintar(pronta if pronta else ImageTexture.create_from_image(_pp.montar(esc)))


## 0x3dedc0: o tempo passa da duração do clipe de agora = tira a duração e
## conta uma volta; volta 0 ou que não é múltiplo de 5 = IDLE_LOOP, senão o
## IDLE_CHECK_GLOVES. O rabo anda com o passo preso em 3 quadros
func _piloto_passo(dt: float) -> void:
	if piloto == null or not is_instance_valid(piloto):
		return
	_pil_t += dt
	if _pil_clipe != "":
		var d: float = piloto.dur_menu(_pil_clipe)
		if _pil_t > d:
			_pil_t -= d
			_pil_voltas += 1
	_pil_clipe = "IDLE_CHECK_GLOVES" if _pil_voltas != 0 and _pil_voltas % GLOVES_CADA == 0 \
		and piloto.tem_menu("IDLE_CHECK_GLOVES") else "IDLE_LOOP"
	piloto.pose_menu(_pil_clipe, _pil_t)
	if piloto.rabo and dt > 0.0:
		# a garagem chama só as restrições do rabo (0x1a9db0); a gravidade
		# parada e sem vento é a do 0x1886f8 da corrida (NOSSO até a RAM)
		piloto.rabo.avancar(minf(dt, RABO_QUADROS / FPS_JOGO), 0.0, false)


## o Paint Shop está mostrando esta cor sem gravar (null = volta pra gravada)
func previa(cores) -> void:
	cores_previa = cores.duplicate() if cores is Dictionary else null
	if carro and is_instance_valid(carro):
		carro.pintar(cores_previa if cores_previa is Dictionary else Pintura.salvas(carro.chave()))


## a garagem trocou uma peça: o próximo veiculo() monta o carro de novo
func remontar() -> void:
	for e in _cache:
		if is_instance_valid(e.no):
			e.no.queue_free()
	_cache.clear()
	if carro and is_instance_valid(carro):
		carro.queue_free()
	carro = null
	_pedido = null
	carregando = false


## chave do carro no cache: o veículo e a classe (peça e pintura jogam o
## cache fora pelo remontar())
static func _chave_cache(v: Dictionary, cl: String) -> String:
	return "%s|%s" % [String(v.get("dir", "")), cl]


## pede o carro: o que já está montado volta na hora; o resto monta no quadro
## seguinte, com a tela de carregamento no ar
func _pedir_carro(v: Dictionary) -> void:
	var ch := _chave_cache(v, classe)
	for i in _cache.size():
		if String(_cache[i].chave) == ch and is_instance_valid(_cache[i].no):
			var guardado = _cache[i].no
			_cache.remove_at(i)
			_cache.append({"chave": ch, "no": guardado})
			_usar_carro(guardado)
			return
	_guardar_carro()
	carro = null
	_pedido = v.duplicate()
	carregando = true
	_ligar_render()


## põe no ar um carro que já estava montado (nada a fazer: já assentou)
func _usar_carro(c) -> void:
	carro = c
	_em_silhueta = false
	c.visible = true
	c.set_process(true)
	_assenta = 0.0
	_pedido = null
	carregando = false
	cenas()
	_hag = float(_veiculos.get(String(c.get_meta("veh_id", "")).to_upper(), {}).get("HeightAboveGround", 0.0))
	if cores_previa is Dictionary:
		c.pintar(cores_previa)
	_acertar_centro()
	_ligar_render()


## guarda o carro de agora no cache (escondido e parado)
func _guardar_carro() -> void:
	if carro == null or not is_instance_valid(carro):
		return
	carro.visible = false
	carro.set_process(false)
	while _cache.size() > CACHE_MAX:
		var velho = _cache.pop_front()
		if is_instance_valid(velho.no):
			velho.no.queue_free()


## o carro do jogo, sem piloto, som e efeitos (DESLIGAR); assenta no chão
## travado no giro antes de aparecer
func _montar_carro(v: Dictionary) -> void:
	_em_silhueta = false
	var c = Car.new()
	Main.configurar(c, v)
	c.desligadas = c.desligadas + DESLIGAR
	c.cores_pintura = cores_previa if cores_previa is Dictionary else Pintura.salvas(c.chave())
	c.pecas_escolhidas = Pecas.salvas(c.chave())          # as peças compradas
	c.som_3d = true                     # sem ouvinte nesta tela: mudo
	c.rodas_fantasma = false
	c.test_input = {"thr": 0.0, "brk": 0.0, "steer": 0.0, "lean": 0.0}
	c.set_meta("veh_dir", String(v.get("dir", "")))
	c.set_meta("veh_id", String(v.get("id", "")))
	cenas()
	_hag = float(_veiculos.get(String(v.get("id", "")).to_upper(), {}).get("HeightAboveGround", 0.0))
	add_child(c)
	# só desce e sobe: em pé (a moto sem piloto tomba) e sem andar
	c.axis_lock_angular_x = true
	c.axis_lock_angular_y = true
	c.axis_lock_angular_z = true
	c.axis_lock_linear_x = true
	c.axis_lock_linear_z = true
	var pos := Vector3(-float(cena.get("VehiclePosX", 0.0)), 0.6, float(cena.get("VehiclePosZ", 0.0)))
	c.reset_to(pos, 0.0)
	carro = c
	_cache.append({"chave": _chave_cache(v, classe), "no": c})
	_assenta = ASSENTA
	_ligar_render()


## pneu 3D (NOSSO): a roda TYRE_<pneu> sem o aro, dos 2 lados
func pneu_3d(malha_path: String) -> void:
	modo = "pneu"
	mostrar = true
	com_piloto = false
	if carro and is_instance_valid(carro):
		carro.visible = false
	if pneu == null:
		pneu = MeshInstance3D.new()
		add_child(pneu)
	pneu.visible = true
	if _pneu_de != malha_path:
		_pneu_de = malha_path
		_carregar_pneu(malha_path)
	# a luz do pneu (NOSSO, a de antes): ambiente 0.55 e uma de cima, à esquerda
	_estudio(false)
	_amb.ambient_light_color = Color(0.55, 0.55, 0.55)
	_amb.ambient_light_energy = 1.0
	_sol.rotation_degrees = Vector3(-35, 30, 0)
	_sol.light_energy = 1.0
	_luz_cam.light_energy = 0.0
	alfa = maxf(alfa, 0.0)
	_ligar_render()


func _carregar_pneu(arq: String) -> void:
	var m = load(arq) if arq != "" and ResourceLoader.exists(arq) else null
	pneu.mesh = m
	if m == null:
		return
	# a roda no ângulo do vídeo: o eixo (a medida mais fina) virado pra câmera e
	# pra direita (lateral oca à direita, banda à esquerda), do tamanho do quadro
	var bb: AABB = m.get_aabb()
	var ei := 0
	for k in 3:
		if bb.size[k] < bb.size[ei]:
			ei = k
	var eixo := Vector3.ZERO
	eixo[ei] = 1.0
	var q := Quaternion(eixo, Vector3(0.72, 0.12, 0.68).normalized())
	pneu.set_meta("base", Basis(q).scaled(Vector3.ONE * 2.0 / maxf(maxf(bb.size.x, bb.size.y), bb.size.z)))
	pneu.set_meta("centro", bb.get_center())
	# sem o aro (o vídeo mostra a roda oca) e dos 2 lados: de um lado só a
	# face de dentro da banda sumia e o pneu parecia furado (o Matheus)
	var some := StandardMaterial3D.new()
	some.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	some.albedo_color = Color(0, 0, 0, 0)
	for i in m.get_surface_count():
		var mt = m.surface_get_material(i)
		var tx = mt.albedo_texture if mt is BaseMaterial3D else null
		if tx and tx.resource_path.get_file().contains("ALLOY"):
			pneu.set_surface_override_material(i, some)
			continue
		if mt is BaseMaterial3D:
			var m2: BaseMaterial3D = mt.duplicate()
			m2.cull_mode = BaseMaterial3D.CULL_DISABLED
			pneu.set_surface_override_material(i, m2)
	vel_giro = 0.0
	_cam.p = 0.0


## liga o render e zera a conta de quadros prontos (a textura ainda é lixo)
func _ligar_render() -> void:
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_quadros = 0


## o tamanho mudou: o Godot refaz a textura e ela volta a ser lixo
func tamanho(px: Vector2i) -> void:
	if px != size:
		size = px
		_quadros = 0


func esconder() -> void:
	mostrar = false


## a câmera no keyframe Intro e a transição pro Default (0x3daa00)
func _comecar_camera() -> void:
	var kf: Dictionary = cena.get("kf", {})
	_para = kf.get(_kf_nome, kf.get("Default", kf.values()[0] if not kf.is_empty() else {}))
	_de = kf.get("Intro_" + _kf_nome, kf.get("Intro", _para))
	_cam = _de.duplicate()
	_resta = float(cena.get("tempo", 1.0))
	vel_giro = 0.0


func _luzes() -> void:
	var a := float(cena.get("LightAmbient", 0.4))
	_amb.ambient_light_color = Color(a, a, a)
	_amb.ambient_light_energy = 1.0
	_sol.light_energy = float(cena.get("LightBrightness", 1.0))
	_luz_cam.light_energy = float(cena.get("CameraLightBrightness", 0.5))
	var ang := 2.0 * PI * float(cena.get("LightPos", 0.0))
	var de := _jogo(Vector3(sin(ang), float(cena.get("LightHeight", 2.0)), cos(ang)))
	_sol.look_at_from_position(de, _alvo_luz(), Vector3.UP if absf((_alvo_luz() - de).normalized().y) < 0.99 else Vector3.FORWARD)
	_estudio(Melhorias.ligada("vitrine_luz") and modo in ["veiculo", "piloto"])


## o veículo todo preto enquanto carrega (a silhueta do jogo) e de volta ao
## normal quando ele assenta
var _mat_silhueta: StandardMaterial3D = null
var _em_silhueta := false


func _silhueta(liga: bool) -> void:
	if liga == _em_silhueta or carro == null or not is_instance_valid(carro):
		return
	_em_silhueta = liga
	if liga and _mat_silhueta == null:
		_mat_silhueta = StandardMaterial3D.new()
		_mat_silhueta.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_silhueta.albedo_color = Color(0, 0, 0)
	for mi in carro.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = _mat_silhueta if liga else null


## a luz de estúdio (vitrine_luz) por cima da do jogo; false = a do jogo pura
func _estudio(liga: bool) -> void:
	_sol.shadow_enabled = liga
	_contorno.light_energy = 0.0
	_sombra.visible = false
	_amb.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_amb.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_amb.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_amb.ssao_enabled = false
	_sol.light_color = Color.WHITE
	_luz_cam.light_color = Color.WHITE
	# antisserrilhado da vitrine (sem ele a borda das rodas e os cravos
	# ficavam serrilhados, "pixelado" pro Matheus)
	msaa_3d = Viewport.MSAA_4X if liga else Viewport.MSAA_DISABLED
	if not liga:
		return
	var sem := OS.get_environment("ESTUDIO_SEM").split(",")   # diagnóstico: sombra, verniz, contorno, filmic, reflexo (ssao_liga liga o SSAO)
	_sol.light_color = ESTUDIO_CHAVE
	_sol.light_energy *= ESTUDIO_CHAVE_K
	# sombra sem ângulo: a macia (PCSS) do Godot é feita com ruído e, sem TAA,
	# saía em pontinhos na lataria e nas rodas (o "pixelado")
	_sol.light_angular_distance = 0.0
	_sol.shadow_blur = 1.0
	_sol.directional_shadow_max_distance = 20.0
	_sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_luz_cam.light_energy *= ESTUDIO_CAM_K
	_luz_cam.light_color = Color(1.0, 1.0, 1.0)
	_contorno.light_color = ESTUDIO_CONTORNO
	_contorno.light_energy = 0.0 if "contorno" in sem else ESTUDIO_CONTORNO_E
	_sol.shadow_enabled = not "sombra" in sem
	# o céu só pro REFLEXO (um softbox claro em cima, horizonte escuro): como
	# luz ambiente ele clareava a lama dos pneus e o horizonte claro deixava o
	# plástico preto do ATV cromado. O ambiente fica o do jogo (LightAmbient)
	if _ceu == null:
		var m := ProceduralSkyMaterial.new()
		m.sky_top_color = Color(0.62, 0.61, 0.6)
		m.sky_horizon_color = Color(0.3, 0.3, 0.3)
		m.sky_curve = 0.25
		m.ground_horizon_color = Color(0.22, 0.21, 0.2)
		m.ground_bottom_color = Color(0.08, 0.08, 0.08)
		m.sun_angle_max = 0.0
		_ceu = Sky.new()
		_ceu.sky_material = m
	_amb.sky = _ceu
	_amb.ambient_light_energy = ESTUDIO_AMB_E
	_amb.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if "reflexo" in sem else Environment.REFLECTION_SOURCE_SKY   # vale com o fundo transparente
	_amb.tonemap_mode = Environment.TONE_MAPPER_LINEAR if "filmic" in sem else Environment.TONE_MAPPER_FILMIC
	_amb.tonemap_exposure = 1.0
	# SSAO fora: em meia resolução pixelava os detalhes pequenos (cravos, molas)
	_amb.ssao_enabled = "ssao_liga" in sem
	if modo == "piloto" and piloto_no:
		_sombra_chao(piloto_no)
	elif carro and is_instance_valid(carro):
		if not "verniz" in sem:
			_verniz(carro)
		_sombra_chao(carro)


## verniz na pintura e o resto fosco (os materiais são do carro da vitrine:
## o car.gd duplica os do modelo). Rodas: sem reflexo e fora da luz de
## contorno (a roda é de 2 lados e os cravos são caixas abertas: a face de
## dentro acendia e o pneu ficava branco)
const CAMADA_RODA := 2                          # camada visual das rodas (a luz de contorno não pega)


func _verniz(c) -> void:
	if c.get_meta("verniz", false):
		return
	c.set_meta("verniz", true)
	var pint: Array = c.get("_mats_pintura") if c.get("_mats_pintura") != null else []
	# buggy e truck: lataria pintada com verniz. ATV e moto: carenagem de
	# plástico, acetinada (com verniz o plástico preto ficava prateado)
	var plastico := classe in ["ATV", "Bike"]
	for m in pint:
		if m is StandardMaterial3D:
			m.roughness = 0.65 if plastico else 0.55
			m.clearcoat_enabled = not plastico
			m.clearcoat = 0.25
			m.clearcoat_roughness = 0.3
	var rodas := {}
	for w in (c.get("wheels") if c.get("wheels") != null else []):
		var no = w.get("pivot") if w is Dictionary else null
		if no is Node:
			for mi in (no as Node).find_children("*", "MeshInstance3D", true, false):
				rodas[mi] = true
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		var malha: Mesh = (mi as MeshInstance3D).mesh
		if malha == null:
			continue
		var roda := rodas.has(mi)
		if roda:
			(mi as MeshInstance3D).layers = 1 << (CAMADA_RODA - 1)
		for i in malha.get_surface_count():
			var m = (mi as MeshInstance3D).get_active_material(i)
			if not m is StandardMaterial3D or m in pint:
				continue
			if (m as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
				# recorte (cravos, raios da moto) com o MSAA: borda lisa
				(m as StandardMaterial3D).alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
			var tx: Texture2D = (m as StandardMaterial3D).albedo_texture
			var aro := tx != null and (tx.resource_path.get_file().contains("ALLOY") or tx.resource_path.get_file().contains("IG_WHEEL"))
			(m as StandardMaterial3D).metallic_specular = (0.4 if aro else 0.0) if roda else 0.3


## a sombra no chão (NOSSO): uma mancha redonda escura do tamanho do veículo
## (o chão é invisível; sombra de verdade precisaria dele)
func _sombra_chao(c) -> void:
	var caixa := AABB()
	var primeiro := true
	for vi in c.find_children("*", "MeshInstance3D", true, false):
		if not (vi as MeshInstance3D).is_visible_in_tree() or (vi as MeshInstance3D).mesh == null:
			continue
		var bb: AABB = (vi as MeshInstance3D).global_transform * (vi as MeshInstance3D).get_aabb()
		caixa = bb if primeiro else caixa.merge(bb)
		primeiro = false
	if primeiro:
		return
	if _sombra.mesh == null:
		var q := QuadMesh.new()
		q.orientation = PlaneMesh.FACE_Y
		_sombra.mesh = q
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, ESTUDIO_SOMBRA_A))
		g.set_color(1, Color(0, 0, 0, 0))
		g.add_point(0.55, Color(0, 0, 0, ESTUDIO_SOMBRA_A * 0.6))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(0.5, 0.0)
		gt.width = 128
		gt.height = 128
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture = gt
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.disable_receive_shadows = true
		_sombra.material_override = mat
		_sombra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(_sombra.mesh as QuadMesh).size = Vector2(caixa.size.x * 1.35, caixa.size.z * 1.3)
	_sombra.global_position = Vector3(caixa.get_center().x, 0.004, caixa.get_center().z)
	_sombra.visible = true


func _alvo_luz() -> Vector3:
	return _jogo(Vector3(float(cena.get("LightTargetX", 0.0)), float(cena.get("LightTargetY", 0.0)),
		float(cena.get("LightTargetZ", 0.0))))


## ponto da cena do jogo (mão esquerda, origem no chão) -> o nosso (x espelhado,
## a origem é a do veículo assentado menos o VehiclePos)
func _jogo(p: Vector3) -> Vector3:
	return _centro + Vector3(-p.x, p.y, p.z)


func _process(dt: float) -> void:
	if not mostrar and alfa <= 0.0:
		if render_target_update_mode != SubViewport.UPDATE_DISABLED:
			render_target_update_mode = SubViewport.UPDATE_DISABLED
			_quadros = 0
		return
	_quadros += 1
	# o pedido montou um quadro depois: a tela de carregamento já apareceu
	if _pedido != null and _quadros >= QUADROS_PRONTO:
		var v: Dictionary = _pedido
		_pedido = null
		carregando = false
		_montar_carro(v)
	if _assenta > 0.0 and carro and is_instance_valid(carro):
		_assenta -= dt
		_acertar_centro()
		if _assenta <= 0.0:
			carro.freeze = true          # assentou: fica parado
			carro.set_physics_process(false)
			_silhueta(false)
			if modo == "veiculo":
				_luzes()
		elif modo == "veiculo":
			# carregando: o jogo desenha o veículo como SILHUETA preta e ela
			# aparece junto com o render (0x3d8188 bit 4 -> 0x3df3b8; vídeo da
			# garagem do Matheus). Aqui ela cobre o tempo de assentar
			_silhueta(true)
			alfa = clampf(alfa + FADE * dt, 0.0, 1.0)
			_camera_passo(dt)
			_posicionar()
			return
	alfa = clampf(alfa + (FADE if mostrar else -FADE) * dt, 0.0, 1.0)
	_camera_passo(dt)
	if com_piloto:
		_piloto_passo(dt)
	_posicionar()


## 0x3dad70: transição Intro -> Default e o giro manual
func _camera_passo(dt: float) -> void:
	if _resta > 0.0:
		var k := sin((1.0 - _resta) * PI * 0.5)    # 0x3dad70 (TransitionTime 1 s)
		for c in ["h", "lx", "ly", "r", "p"]:
			_cam[c] = float(_de.get(c, 0.0)) + (float(_para.get(c, 0.0)) - float(_de.get(c, 0.0))) * k
		_resta -= dt
		if _resta <= 0.0:
			_resta = 0.0
			_cam = _para.duplicate()
		return
	if not bool(_para.get("mx", false)) and modo != "pneu":
		return
	_quadro += dt
	while _quadro >= QUADRO:
		_quadro -= QUADRO
		giro_quadro(QUADRO)


## um quadro do giro manual (0x3dad70): + = entrada pra direita
func giro_quadro(dt: float) -> void:
	if giro > 0.0:
		var a := giro * dt * (GIRO_INVERTE if vel_giro < 0.0 else 1.0)
		vel_giro = minf(vel_giro + a, GIRO_MAX)
	elif giro < 0.0:
		var a := -giro * dt * (GIRO_INVERTE if vel_giro > 0.0 else 1.0)
		vel_giro = maxf(vel_giro - a, -GIRO_MAX)
	elif vel_giro < 0.0:
		vel_giro = minf(vel_giro + dt * GIRO_SOLTA, 0.0)
	elif vel_giro > 0.0:
		vel_giro = maxf(vel_giro - dt * GIRO_SOLTA, 0.0)
	if vel_giro != 0.0:
		var p := float(_cam.get("p", 0.0)) + vel_giro * GIRO_PASSO
		if p < -1.0:
			p += 2.0
		elif p > 1.0:
			p -= 2.0
		_cam.p = p


## giro direto do mouse (NOSSO): dx em fração de volta
func girar_direto(d: float) -> void:
	var p := float(_cam.get("p", 0.0)) + d
	_cam.p = fposmod(p + 1.0, 2.0) - 1.0


## a origem da cena: a do modelo assentado menos o VehiclePos e o HAG
func _acertar_centro() -> void:
	if modo == "piloto":
		_centro = Vector3.ZERO
	elif carro and is_instance_valid(carro):
		var o: Vector3 = carro.model_root.global_position
		_centro = Vector3(o.x + float(cena.get("VehiclePosX", 0.0)), o.y - _hag, o.z - float(cena.get("VehiclePosZ", 0.0)))


func _posicionar() -> void:
	_acertar_centro()
	if piloto_no and is_instance_valid(piloto_no):
		piloto_no.visible = com_piloto and modo != "pneu"
		# 0x3de228: rotação 2 pi RiderRot em y e a posição RiderPos; no nosso
		# frame o x espelhado (a rotação troca de sinal, como o LookX)
		var th := 2.0 * PI * float(cena.get("RiderRot", 0.0))
		var rp := _jogo(Vector3(float(cena.get("RiderPosX", 0.0)), float(cena.get("RiderPosY", 0.0)),
			float(cena.get("RiderPosZ", 0.0))))
		piloto_no.transform = Transform3D(Basis(Vector3.UP, -th) * Basis.from_scale(Vector3(-1, 1, 1)), rp)
	if modo == "pneu" and pneu:
		# o pneu gira no lugar (a câmera fica no ângulo do vídeo)
		var b: Basis = pneu.get_meta("base", Basis())
		var rot := Basis(Vector3.UP, float(_cam.get("p", 0.0)) * PI)
		pneu.basis = rot * b
		pneu.position = -(pneu.basis * Vector3(pneu.get_meta("centro", Vector3.ZERO)))
		cam.position = Vector3(0, 0, 4.0)
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		cam.fov = 30.0
		cam.look_at(Vector3.ZERO)
		return
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = rad_to_deg(2.0 * atan(MEIA_LARGURA))
	var p := float(_cam.get("p", 0.0)) * PI
	var r := float(_cam.get("r", 1.0))
	var pos := _jogo(Vector3(r * sin(p), float(_cam.get("h", 1.0)), r * cos(p)))
	var alvo := _jogo(Vector3(0.0, float(_cam.get("ly", 0.0)), 0.0))
	# LookX gira o olhar EM RADIANOS: 0x3dab10 passa o valor direto pro
	# 0x61e2a0 (giro em y), que chama o seno/cosseno do fdlibm (0x6891f8,
	# corte em pi/4) sem multiplicar por pi; quem é x pi é o PivotAngle da
	# posição (0x3db698). Na pré-corrida quase não aparece (-0.006 no buggy),
	# na garagem é -0.22 (com x pi o carro ia 39 graus pro lado, fora da tela)
	# o olhar (0x3dab10): e = Ry(LookX) (pos - alvo) e a matriz do
	# 0x61e868 vai DE e PARA o alvo (0, LookY, 0), não da posição: a direção
	# é alvo - e, então sem LookX a câmera olha pra (0, 2 LookY, 0). Na RAM do
	# save state 07 (pré-corrida, ATV: pos (-1.300, 1.32, 3.351), LookY 0.5)
	# a frente é (0.3602, -0.0887, -0.9286): olhando pro LookY saía -0.2225
	var d := (pos - alvo).rotated(Vector3.UP, -float(_cam.get("lx", 0.0)))
	var olha := Vector3(0.0, float(_cam.get("ly", 0.0)), 0.0) - d
	cam.look_at_from_position(pos, pos + olha, Vector3.UP)
	_luz_cam.look_at_from_position(pos, _alvo_luz(), Vector3.UP)
	if _contorno.light_energy > 0.0:
		# do lado oposto da câmera e de cima: acende a borda do veículo
		var oposto := _alvo_luz() + Vector3(alvo.x - pos.x, 0.0, alvo.z - pos.z).normalized() * 3.0 + Vector3(0, 3.5, 0)
		_contorno.look_at_from_position(oposto, _alvo_luz(), Vector3.UP)


## pronto pra desenhar: com imagem no render (o que assenta aparece como
## silhueta, como no jogo)
func visivel() -> bool:
	return alfa > 0.0 and _quadros >= QUADROS_PRONTO and carregando == false
