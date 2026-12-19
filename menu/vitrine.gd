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
##     Radius cos(pi P)) em volta da origem, olhando pra (0, LookY, 0) (LookX
##     gira o olhar, em radianos); a pré-corrida começa no keyframe Intro e vai pro Default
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
	"volante_treme", "luzes", "farol", "farol_atv", "re_lanterna"]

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
var _amb: Environment
var _cam := {}                   # h, lx, ly, r, p de agora
var _de := {}                    # o keyframe do começo da transição
var _para := {}                  # o keyframe de destino (Default)
var _kf_nome := "Default"        # nome do keyframe de destino (a garagem usa outros)
var _resta := 0.0                # transição (TransitionTime -> 0)
var _quadro := 0.0
var carro = null                 # car.gd montado (vitrine)
var _assenta := 0.0
var _centro := Vector3.ZERO      # a origem da cena (o veículo está em VehiclePos dela)
var _hag := 0.0                  # HeightAboveGround do veículo (0x3dc3d0: o Y dele na cena)
var pneu: MeshInstance3D = null
var _pneu_de := ""
var modo := "veiculo"            # "veiculo" ou "pneu"


func _ready() -> void:
	own_world_3d = true
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	cam = Camera3D.new()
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
func veiculo(v: Dictionary, cl: String, cena_nome := "PRE_RACE", quadro := "Default") -> void:
	var modo_antes := modo
	modo = "veiculo"
	_kf_nome = quadro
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
		_montar_carro(v)
	elif carro and is_instance_valid(carro):
		carro.visible = true
	if pneu:
		pneu.visible = false
	mostrar = true
	if not so_quadro:
		alfa = 0.0                    # 0x3d8188: o render começa apagado


## a garagem trocou uma peça: o próximo veiculo() monta o carro de novo
func remontar() -> void:
	if carro and is_instance_valid(carro):
		carro.queue_free()
	carro = null


## o carro do jogo, sem piloto, som e efeitos (DESLIGAR); assenta no chão
## travado no giro antes de aparecer
func _montar_carro(v: Dictionary) -> void:
	if carro and is_instance_valid(carro):
		carro.queue_free()
	var c = Car.new()
	Main.configurar(c, v)
	c.desligadas = c.desligadas + DESLIGAR
	c.cores_pintura = Pintura.salvas(c.chave())          # a pintura da oficina
	c.pecas_escolhidas = Pecas.salvas(c.chave())          # as peças compradas
	c.som_3d = true                     # sem ouvinte nesta tela: mudo
	c.rodas_fantasma = false
	c.test_input = {"thr": 0.0, "brk": 0.0, "steer": 0.0, "lean": 0.0}
	c.set_meta("veh_dir", String(v.get("dir", "")))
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
	_assenta = ASSENTA
	render_target_update_mode = SubViewport.UPDATE_ALWAYS


## pneu 3D (NOSSO): a roda TYRE_<pneu> sem o aro, dos 2 lados
func pneu_3d(malha_path: String) -> void:
	modo = "pneu"
	mostrar = true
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
	_amb.ambient_light_color = Color(0.55, 0.55, 0.55)
	_amb.ambient_light_energy = 1.0
	_sol.rotation_degrees = Vector3(-35, 30, 0)
	_sol.light_energy = 1.0
	_luz_cam.light_energy = 0.0
	alfa = maxf(alfa, 0.0)
	render_target_update_mode = SubViewport.UPDATE_ALWAYS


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
		return
	if _assenta > 0.0 and carro and is_instance_valid(carro):
		_assenta -= dt
		_acertar_centro()
		if _assenta <= 0.0:
			carro.freeze = true          # assentou: fica parado
			carro.set_physics_process(false)
			if modo == "veiculo":
				_luzes()
		if modo == "veiculo":
			return                        # escondido enquanto assenta (NOSSO)
	alfa = clampf(alfa + (FADE if mostrar else -FADE) * dt, 0.0, 1.0)
	_camera_passo(dt)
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
	if not bool(_para.get("mx", false)) and modo == "veiculo":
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
	if carro and is_instance_valid(carro):
		var o: Vector3 = carro.model_root.global_position
		_centro = Vector3(o.x + float(cena.get("VehiclePosX", 0.0)), o.y - _hag, o.z - float(cena.get("VehiclePosZ", 0.0)))


func _posicionar() -> void:
	_acertar_centro()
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
	var d := (pos - alvo).rotated(Vector3.UP, -float(_cam.get("lx", 0.0)))
	cam.look_at_from_position(pos, pos - d, Vector3.UP)
	_luz_cam.look_at_from_position(pos, _alvo_luz(), Vector3.UP)


## pronto pra desenhar (assentado, com alfa)
func visivel() -> bool:
	return alfa > 0.0 and _assenta <= 0.0
