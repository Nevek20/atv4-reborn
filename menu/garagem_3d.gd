extends SubViewport
## O veículo 3D das telas da garagem (o ID_NEW_PINGURENDERER do LAYER_FIXED):
## um mundo só dele (carro, luz e câmera) desenhado na caixa que o .fex marca.
##
## Tudo vem do Setup/GARAGE.xml do jogo (data/garage.xml, tools/fex_jogo.py):
##   <Scene Name="GARAGE|VEHICLE" Version="ATV|Bike|Buggy|Truck">: lugar do
##   carro (VehiclePosX/Z, VehicleRot) e do piloto, luz (LightAmbient,
##   LightHeight, LightPos, LightTarget*, LightBrightness) e, dentro,
##   <KeyFrame Name="..."> com a câmera de cada tela: Radius (distância),
##   Height (altura da câmera), LookX / LookY (pra onde olha) e PivotAngle.
##   Telas: GARAGE "Vehicle" e "Rider" (garagem), VEHICLE "Default" (veículo),
##   "ChangeVehicle" (trocar de veículo), "PaintShop" (pintura).
##   <Silhouette Name="GarageMain|GarageChangeVehicle"> dá a caixa na tela.
## A conta de PivotAngle -> ângulo (x TAU, volta inteira) e de Radius/Height
## pra posição é NOSSA: falta o save state da garagem pra conferir (o Matheus
## vai mandar). O resto são os números do jogo.
##
## O carro é o mesmo car.gd da corrida, sem física (freeze) e sem efeito nem
## som: assim pintura, peças, piloto e luzes saem iguais aos da pista.

const Main := preload("res://main.gd")
const Car := preload("res://carro/car.gd")
const XML := "res://data/garage.xml"
# o que o carro da garagem não precisa (efeito e som da corrida)
const DESLIGAR := ["poeira", "pedras", "lascas", "fumaca", "som_motor", "sujeira"]
const TAMANHO := Vector2i(640, 480)

var cenas := {}                   # "GARAGE|Buggy" -> {dados da Scene + "quadros": {nome: KeyFrame}}
var silhuetas := {}               # "GarageMain" -> Rect2 (NDC, y pra cima)
var car = null
var idx := -1                     # índice na frota_jogo() do carro montado
var cam: Camera3D
var luz: DirectionalLight3D
var giro := 0.0                   # volta a mais no PivotAngle (NOSSO: L1/R1 giram)
var _cena := ""                   # cena e quadro de agora
var _quadro := ""


func montar() -> bool:
	if not _ler_xml():
		return false
	size = TAMANHO
	transparent_bg = true
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var amb := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR     # PS2 não tem tonemap (como a pista)
	amb.environment = env
	add_child(amb)
	luz = DirectionalLight3D.new()
	luz.shadow_enabled = false
	add_child(luz)
	cam = Camera3D.new()
	cam.fov = 40.0                                        # NOSSO (o .fex não diz)
	add_child(cam)
	cam.make_current()
	return true


## lê o data/garage.xml: silhuetas e as cenas com os quadros de câmera
func _ler_xml() -> bool:
	if not FileAccess.file_exists(XML):
		return false
	var p := XMLParser.new()
	if p.open(XML) != OK:
		return false
	var cena := ""
	while p.read() == OK:
		if p.get_node_type() != XMLParser.NODE_ELEMENT:
			continue
		var n := p.get_node_name()
		var at := {}
		for i in p.get_attribute_count():
			at[p.get_attribute_name(i)] = p.get_attribute_value(i)
		if n == "Silhouette":
			silhuetas[String(at.get("Name", ""))] = Rect2(float(at.get("RectX", 0)), float(at.get("RectY", 0)),
				float(at.get("RectW", 0)), float(at.get("RectH", 0)))
		elif n == "Scene":
			cena = "%s|%s" % [at.get("Name", ""), at.get("Version", "")]
			at["quadros"] = {}
			cenas[cena] = at
		elif n == "KeyFrame" and cenas.has(cena):
			cenas[cena]["quadros"][String(at.get("Name", ""))] = at
	return not cenas.is_empty()


## classe da cena do veículo (GARAGE.xml Version) pelo id do jogo
static func classe(id: String) -> String:
	if id.begins_with("ATV"):
		return "ATV"
	if id.begins_with("BIKE"):
		return "Bike"
	if id.begins_with("TRUCK"):
		return "Truck"
	return "Buggy"            # buggies e os extras nossos


## monta o carro i da frota_jogo() (só uma vez por carro)
func mostrar(i: int) -> void:
	if i == idx:
		return
	idx = i
	if car:
		car.queue_free()
		car = null
	var frota := Main.frota_jogo()
	if i < 0 or i >= frota.size():
		return
	var v: Dictionary = frota[i]
	car = Car.new()
	Main.configurar(car, v)
	car.desligadas = car.desligadas + DESLIGAR
	car.cores_pintura = preload("res://carro/pintura.gd").salvas(String(v.id))
	car.piloto_escolhas = preload("res://carro/piloto_pintura.gd").salvas()
	car.pecas_escolhidas = preload("res://carro/pecas.gd").salvas(String(v.id))
	car.freeze = true                       # na garagem o carro não anda
	car.set_physics_process(false)
	add_child(car)
	_por_carro()


## põe o carro no lugar da cena (VehiclePosX/Z e VehicleRot do GARAGE.xml;
## o X do jogo é mão esquerda, o nosso mundo é (z, y, x))
func _por_carro() -> void:
	if car == null:
		return
	var c: Dictionary = cenas.get(_cena, {})
	var px := float(c.get("VehiclePosX", 0.0))
	var pz := float(c.get("VehiclePosZ", 0.0))
	car.position = Vector3(pz, 0.0, px)
	car.rotation = Vector3(0.0, float(c.get("VehicleRot", 0.0)) * TAU, 0.0)


## câmera e luz de uma tela: cena "GARAGE" ou "VEHICLE" e o quadro
## ("Vehicle", "Rider", "Default", "ChangeVehicle"...)
func tela(cena: String, quadro: String) -> void:
	var id := String(Main.frota_jogo()[idx].id) if idx >= 0 and idx < Main.frota_jogo().size() else "BUGGY_01"
	var ch := "%s|%s" % [cena, classe(id)]
	if not cenas.has(ch):
		return
	_cena = ch
	_quadro = quadro
	_por_carro()
	var c: Dictionary = cenas[ch]
	var k: Dictionary = c["quadros"].get(quadro, c["quadros"].get("Default", {}))
	if k.is_empty():
		return
	var raio := float(k.get("Radius", 5.0))
	var alt := float(k.get("Height", 1.5))
	var olha := Vector3(0.0, float(k.get("LookY", 0.0)), float(k.get("LookX", 0.0)))
	var ang := (float(k.get("PivotAngle", 0.0)) + giro) * TAU
	# transform direto (não o look_at, que precisa do nó na cena)
	cam.transform = Transform3D(Basis(), olha + Vector3(sin(ang) * raio, alt, cos(ang) * raio)).looking_at(olha,
		Vector3.UP)
	# luz: altura, distância (LightPos) e pra onde aponta (LightTarget)
	var lt := Vector3(float(c.get("LightTargetZ", 0.0)), float(c.get("LightTargetY", 1.0)),
		float(c.get("LightTargetX", 0.0)))
	var lp := Vector3(float(c.get("LightPos", 1.0)), float(c.get("LightHeight", 2.0)), 0.0)
	luz.transform = Transform3D(Basis(), lt + Vector3(lp.x * sin(ang), lp.y, lp.x * cos(ang))).looking_at(lt,
		Vector3.UP)
	luz.light_energy = float(c.get("LightBrightness", 1.0))
	var e: Environment = (get_child(0) as WorldEnvironment).environment
	e.ambient_light_energy = float(c.get("LightAmbient", 0.4))


## caixa da silhueta na tela (NDC, y pra cima); vazia se não tem
func caixa(nome: String) -> Rect2:
	return silhuetas.get(nome, Rect2())
