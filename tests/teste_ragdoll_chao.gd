extends SceneTree
## Ragdoll no relevo do RX01 (carro/fisica/ragdoll.gd, _rede_chao; o Matheus:
## "qnd bate, as vezes os braços ou as pernas entram pra dentro do chão"):
##  - o HeightMapShape3D do Godot é uma superfície: esfera com o centro do
##    lado de baixo é empurrada pra baixo e o membro fica preso. No jogo o
##    giro é limitado a 10 rad/s depois dos impulsos (0x24fa60 -> 0x24c658);
##    no Godot a canela batendo a 20 m/s saía a 45 a 57 rad/s e girava pra
##    dentro do relevo num passo;
##  - Hawk solto em 4 pontos da pista a 25 m/s (girando um pouco), queda
##    forçada, 3 s: primeiro SEM a rede (só imprime: o membro fica preso),
##    depois COM: nenhum centro de esfera abaixo do relevo 3 passos seguidos
##    (a rede sobe no passo seguinte), mão/pé desenhado no máximo 0.15 m
##    dentro do relevo e esfera no máximo 0.2 m (centro 0.1 m abaixo, 1 passo).
## Com as melhorias ragdoll_protege e ragdoll_batida desligadas (é o jogo; com
## o músculo os membros ficam encolhidos e quase não chegam no relevo).
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_ragdoll_chao.gd

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Terrain := preload("res://pista/terrain.gd")
const Corrida := preload("res://pista/corrida.gd")
const Ragdoll := preload("res://carro/fisica/ragdoll.gd")
const Melhorias := preload("res://melhorias.gd")

const LINKS := [30, 48, 60, 66]                  # pontos da rota do RX01 (data/pistas/rx01/corrida.json)
const GIROS := [-0.5, 1.5, -1.5, 1.5]            # giro em pé na queda (rad/s)
const VEL := 25.0
const OSSOS := ["left_hand", "right_hand", "left_foot", "right_foot"]

var terrain
var car
var casos: Array = []
var caso := -1
var com_rede := false
var t := 0.0
var t_queda := -1.0
var falhas := 0
var r := {}
var seguidos: PackedInt32Array = PackedInt32Array()
var tot := {false: {}, true: {}}


func _initialize() -> void:
	Melhorias.desligadas.append("ragdoll_protege")
	Melhorias.desligadas.append("ragdoll_batida")
	terrain = Terrain.new()
	root.add_child(terrain)
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/pistas/rx01/corrida.json"))
	for k in LINKS.size():
		var l: Dictionary = d.links[LINKS[k]]
		casos.append([Corrida.mundo(l.p), Corrida.dir_mundo(l.dir), GIROS[k]])
	for x in Main.frota_jogo():
		if x.id == "ATV_04":
			car = Car.new()
			Main.configurar(car, x)
	if car == null:
		return
	root.add_child(car)
	car.terrain = terrain
	for k in [false, true]:
		tot[k] = {"esfera": 0.0, "desenho": 0.0, "seguidos": 0, "abaixo": 0, "passos": 0}


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _proximo() -> bool:
	caso += 1
	if caso >= casos.size():
		if com_rede:
			return false
		com_rede = true
		caso = 0
	Ragdoll.rede_chao = com_rede
	var c: Array = casos[caso]
	var p: Vector3 = c[0]
	var dv: Vector3 = c[1]
	car.reset_to(Vector3(p.x, terrain.height_at(p.x, p.z) + 0.8, p.z), atan2(dv.x, dv.z))
	t = 0.0
	t_queda = -1.0
	r = {"esfera": 0.0, "desenho": 0.0, "seguidos": 0, "abaixo": 0, "quem": ""}
	seguidos = PackedInt32Array()
	return true


func _physics_process(dt: float) -> bool:
	if car == null:
		print("teste_ragdoll_chao: FALHA (sem o ATV_04: rode o tools/montar_assets.py)")
		return true
	if caso < 0:
		_proximo()
		return false
	var c: Array = casos[caso]
	t += dt
	if t_queda < 0.0:
		if t >= 0.5 and t - dt < 0.5:
			car.linear_velocity = (c[1] as Vector3) * VEL
			car.angular_velocity = Vector3(0.0, c[2], 0.0)
			car.test_input = {"thr": 1.0, "brk": 0.0, "steer": 0.0}
		if t >= 0.8:
			car.cair(2)
			t_queda = t
			if car.ragdoll == null:
				_falha("sem ragdoll")
				return _fim()
		return false
	var rg = car.ragdoll
	if rg == null or not rg.ligado or t - t_queda > 3.0:
		print("%s rede, link %d: esfera até %.3f m, centro abaixo do relevo %d passos (seguidos até %d, %s), mão/pé desenhado até %.3f m" % [
			"COM" if com_rede else "SEM", LINKS[caso], r.esfera, r.abaixo, r.seguidos, r.quem, r.desenho])
		var tt: Dictionary = tot[com_rede]
		tt.esfera = maxf(tt.esfera, r.esfera)
		tt.desenho = maxf(tt.desenho, r.desenho)
		tt.seguidos = maxi(tt.seguidos, r.seguidos)
		tt.abaixo += r.abaixo
		if not _proximo():
			return _fim()
		return false
	_medir(rg)
	return false


## esfera mais funda no relevo, centro abaixo dele (passos seguidos por
## membro) e mão/pé desenhado abaixo do relevo
func _medir(rg) -> void:
	if seguidos.is_empty():
		seguidos.resize(rg.membros.size())
	for i in rg.membros.size():
		var rb: RigidBody3D = rg.membros[i]
		var abaixo := false
		for s in rb.get_children():
			if s is CollisionShape3D:
				var cp: Vector3 = rb.global_transform * s.position
				var h: float = terrain.height_at(cp.x, cp.z)
				var e := 0.2
				var n := Vector3(terrain.height_at(cp.x - e, cp.z) - terrain.height_at(cp.x + e, cp.z), 2.0 * e,
					terrain.height_at(cp.x, cp.z - e) - terrain.height_at(cp.x, cp.z + e)).normalized()
				var dist := (cp - Vector3(cp.x, h, cp.z)).dot(n)
				r.esfera = maxf(r.esfera, (s.shape as SphereShape3D).radius - dist)
				if dist < 0.0:
					abaixo = true
		if abaixo:
			r.abaixo += 1
			seguidos[i] += 1
			if seguidos[i] > r.seguidos:
				r.seguidos = seguidos[i]
				r.quem = Ragdoll.OSSOS[i]
		else:
			seguidos[i] = 0
	rg.pose()
	var sk: Skeleton3D = car.piloto.skel
	for nm in OSSOS:
		var bp: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(nm)).origin
		r.desenho = maxf(r.desenho, terrain.height_at(bp.x, bp.z) - bp.y)


func _fim() -> bool:
	Ragdoll.rede_chao = true
	var sem: Dictionary = tot[false]
	var com: Dictionary = tot[true]
	print("sem a rede: esfera até %.3f m, centro abaixo %d passos (seguidos até %d), desenho até %.3f m" % [sem.esfera, sem.abaixo, sem.seguidos, sem.desenho])
	print("com a rede: esfera até %.3f m, centro abaixo %d passos (seguidos até %d), desenho até %.3f m" % [com.esfera, com.abaixo, com.seguidos, com.desenho])
	if casos.size() == LINKS.size() and com_rede:
		if com.seguidos >= 3:
			_falha("membro preso no relevo (centro abaixo %d passos seguidos)" % com.seguidos)
		if com.desenho > 0.15:
			_falha("mão/pé desenhado %.3f m dentro do relevo" % com.desenho)
		if com.esfera > 0.2:
			_falha("esfera %.3f m dentro do relevo" % com.esfera)
	print("teste_ragdoll_chao: " + ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	return true
