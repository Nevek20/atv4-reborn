extends SceneTree
## ATV no ar (etapa 1b, nov/2026): o comando de inclinar e os controles do
## 0x2129c0 / 0x20e160 com os números do ATV.xml (Samurai 650, ATV_10).
## Solta o ATV parado a 200 m do chão e confere:
##  - inclinação suavizada pelo InputRates/Pitch (4/s: 0.08 por passo);
##  - puxando (inclinação -1): Lean_pitch bico pra cima; o Flip vai pro 1 e
##    não arma; depois de 0.3 s a gravidade x 0.8 (Lean_back);
##  - Flip pra trás: puxa, alivia, puxa de novo -> armado (3);
##  - empurrando (+1) sem acelerar: Lean_pitch bico pra baixo (o No_throttle
##    some: 1 - inclinação crua = 0);
##  - solto sem acelerar: No_throttle, bico desce;
##  - acelerando: nada mexe na arfagem;
##  - Roll_control: virando deita pro lado da curva; solto, endireita;
##  - roda no chão zera o Flip (0x20d568).
## A resistência angular do ATV é 6 (buggy 1) e no exe vem LOGO DEPOIS de
## integrar (0x211f08 no 0x20c278) e antes dos controles: o giro não chega
## no máximo do XML. Equilíbrio (giro guardado = depois da resistência):
## aceleração cheia -> (w + acc dt) x (1 - res dt) = w: 350 x 0.88 / 6 =
## 51.33°/s no Lean_pitch (a RAM do atv_mortal.p2s, puxando no ar 1.5 s: -51.33),
## 950 x 0.88 / 6 = 139.3°/s no Flip; preso no alvo -> alvo x (1 - res dt):
## 25 x 0.88 = 22°/s no No_throttle.
## Uso: godot --headless --path . -s res://tests/teste_atv_ar.gd

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Terrain := preload("res://pista/terrain.gd")

const ALTURA := 200.0

var terrain
var car
var falhas := 0
var cena := -1
var t := 0.0
var med := {}

# nome, duração (s), comandos por tempo
var CENAS := [
	{"nome": "puxa", "dur": 1.54},     # o tempo no ar do atv_mortal.p2s
	{"nome": "flip", "dur": 0.9},
	{"nome": "empurra", "dur": 1.0},
	{"nome": "solto", "dur": 1.0},
	{"nome": "acelera", "dur": 1.0},
	{"nome": "vira_esq", "dur": 0.5},
	{"nome": "vira_dir", "dur": 0.5},
	{"nome": "endireita", "dur": 4.0},
	{"nome": "chao", "dur": 0.5},
]


func _initialize() -> void:
	terrain = Terrain.new()
	root.add_child(terrain)
	var v := {}
	for x in Main.frota_jogo():
		if x.id == "ATV_10":
			v = x
	car = Car.new()
	Main.configurar(car, v)
	car.terrain = terrain
	root.add_child(car)
	car.test_input = {"thr": 0.0, "brk": 0.0, "steer": 0.0, "lean": 0.0}


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _comandos(nome: String, tt: float) -> Dictionary:
	match nome:
		"puxa":
			return {"lean": -1.0}
		"flip":
			return {"lean": -1.0 if tt < 0.1 or tt >= 0.2 else 0.0}
		"empurra":
			return {"lean": 1.0}
		# acelerador: segurado desde a decolagem o jogo corta (0x202df0) até
		# soltar, então solta nos primeiros passos e aperta de novo
		"acelera":
			return {"thr": 1.0 if tt >= 0.1 else 0.0}
		"vira_esq":
			return {"steer": 1.0, "thr": 1.0 if tt >= 0.1 else 0.0}
		"vira_dir":
			return {"steer": -1.0, "thr": 1.0 if tt >= 0.1 else 0.0}
		"endireita":
			return {"thr": 1.0 if tt >= 0.1 else 0.0}
	return {}


func _comecar(i: int) -> void:
	cena = i
	t = 0.0
	med = {}
	var p: Vector2 = Main.SPAWN_XZ
	var h: float = terrain.height_at(p.x, p.y) + (0.8 if CENAS[i].nome == "chao" else ALTURA)
	car.reset_to(Vector3(p.x, h, p.y), deg_to_rad(Main.SPAWN_YAW))
	car.test_input = {"thr": 0.0, "brk": 0.0, "steer": 0.0, "lean": 0.0}
	car.steer = 0.0                # o reset_to não zera a direção suavizada
	if CENAS[i].nome == "chao":
		car.flip_tras = 3
		car.flip_frente = 3
	if CENAS[i].nome == "endireita":       # começa deitado 30° pra esquerda
		var xf: Transform3D = car.global_transform
		xf.basis = xf.basis * Basis(Vector3.BACK, deg_to_rad(30.0))
		car.global_transform = xf
		car.reset_physics_interpolation()


func _physics_process(dt: float) -> bool:
	if car == null or not car.is_inside_tree():
		return false
	if cena < 0:
		_comecar(0)
		return false
	var c: Dictionary = CENAS[cena]
	var cmd := _comandos(c.nome, t)
	for k in ["thr", "brk", "steer", "lean"]:
		car.test_input[k] = cmd.get(k, 0.0)
	t += dt
	var wx := rad_to_deg(car.giro_local.x)    # depois da resistência (o que a RAM guarda)
	match c.nome:
		"puxa":
			if car.lean != 0.0 and med.get("leans", []).size() < 5:
				med.leans = med.get("leans", []) + [car.lean]
			if t > 0.5 and not med.has("g"):
				med.g = car.gravity_scale
			med.flip = car.flip_tras
		"flip":
			med.flip = car.flip_tras
		"chao":
			med.flip = car.flip_tras + car.flip_frente
	med.wx = wx
	med.grounded = maxi(med.get("grounded", 0), car.grounded)
	if t < c.dur - 1e-6:
		return false
	_conferir(c.nome)
	if cena + 1 < CENAS.size():
		_comecar(cena + 1)
		return false
	print("teste_atv_ar: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	return true


## giro de equilíbrio com a aceleração cheia (°/s): (w + acc dt)(1 - res dt) = w
func _equilibrio(acc: float) -> float:
	var k: float = car.P.ang_res.x / 50.0
	return rad_to_deg(acc) * (1.0 - k) / car.P.ang_res.x


func _perto(nome: String, x: float, alvo: float, tol: float) -> void:
	if absf(x - alvo) > tol:
		_falha("%s: %.3f (esperado %.3f ± %.3f)" % [nome, x, alvo, tol])


func _conferir(nome: String) -> void:
	var wx: float = med.wx
	if nome != "chao" and med.grounded > 0:
		_falha("%s: encostou no chão" % nome)
	match nome:
		"puxa":
			print("  puxa: inclinação nos 5 primeiros passos %s, Flip %d, arfagem %.1f°/s, gravidade x %.3f" % [str(med.leans), med.flip, wx, med.g])
			for i in 5:
				_perto("inclinação suavizada no passo %d" % (i + 1), med.leans[i], -0.08 * (i + 1), 1e-4)
			_perto("arfagem puxando 1.54 s (Lean_pitch; RAM -51.33)", wx, -51.33, 0.05)
			_perto("gravidade puxando (1.3 x 0.8)", med.g, 1.3 * 0.8, 0.001)
			if med.flip != 1:
				_falha("puxando direto o Flip não fica no 1 (%d)" % med.flip)
		"flip":
			print("  flip: estado %d, arfagem %.1f°/s" % [med.flip, wx])
			if med.flip != 3:
				_falha("puxa-alivia-puxa não armou o Flip (%d)" % med.flip)
			if wx > -0.95 * _equilibrio(car.P.flip_acc):
				_falha("Flip armado girou devagar (%.1f°/s)" % wx)
		"empurra":
			print("  empurra: arfagem %.1f°/s" % wx)
			_perto("arfagem empurrando (Lean_pitch)", wx, _equilibrio(car.P.air_lean_acc), 0.3)
		"solto":
			print("  solto: arfagem %.1f°/s" % wx)
			_perto("arfagem solto sem acelerar (No_throttle)", wx, rad_to_deg(car.P.air_nt_max) * (1.0 - car.P.ang_res.x / 50.0), 0.3)
		"acelera":
			print("  acelera: arfagem %.1f°/s" % wx)
			_perto("arfagem acelerando", wx, 0.0, 1.0)
		"vira_esq", "vira_dir":
			# a guinada (Yaw_control) junto passa a inclinação de lado pra frente
			# com o tempo: aqui só o começo, pro lado certo
			var sx: float = car.global_transform.basis.x.y
			print("  %s: sen da esquerda pra cima %.3f" % [nome, sx])
			if (sx > -0.05) if nome == "vira_esq" else (sx < 0.05):
				_falha("%s: Roll_control não deitou pro lado da curva" % nome)
		"endireita":
			var sx: float = car.global_transform.basis.x.y
			print("  endireita: sen da esquerda pra cima 0.500 -> %.3f em 4 s" % sx)
			_perto("Roll_control solto endireita", sx, 0.0, 0.06)
		"chao":
			print("  chão: Flips depois de encostar %d" % med.flip)
			if med.flip != 0:
				_falha("roda no chão não zerou o Flip")
