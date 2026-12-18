extends SceneTree
## ATV: alavanca do acelerador e o polegar (acelerador_polegar, NOSSO,
## carro/visual/acelerador.gd). Em cada ATV confere:
##  - a alavanca presa na malha do guidão, atrás da caixa do acelerador;
##  - solta, a ponta do polegar encosta na pá (< 5 mm) e a junta do polegar
##    fica acima da linha base-ponta (dobra pra cima, não pra baixo);
##  - acelerando tudo, a pá gira o CURSO e o polegar vai junto (ainda
##    encostado), a ponta andando pra frente (+z do jogo) mais de 1.5 cm;
##  - com a mão fora do guidão (manobra) a alavanca volta e o polegar solta;
##  - com a melhoria desligada não monta nada.
## Uso: godot --headless --path . -s res://tests/teste_acelerador.gd
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Acel := preload("res://carro/visual/acelerador.gd")

var i := -1
var car = null
var falhas := 0
var desligado := false


func _process(_dt: float) -> bool:
	if car != null:
		if desligado:
			print("desligada: acelerador %s" % car.acelerador)
			if car.acelerador != null:
				_falha("montou com a melhoria desligada")
		else:
			_conferir()
		car.free()
		car = null
	i += 1
	if i > Main.ATVS.size():
		print("teste_acelerador: %s" % ("ok" if falhas == 0 else "FALHA"))
		return true
	desligado = i == Main.ATVS.size()
	car = Car.new()
	Main.configurar(car, Main.ATVS[0 if desligado else i])
	if desligado:
		car.desligadas = car.desligadas + ["acelerador_polegar"]
	root.add_child(car)
	car.set_physics_process(false)
	car.set_process(false)
	return false


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


## frame do jogo (pontos) de um global
func _jogo(g: Vector3) -> Vector3:
	return car.jogo(car.global_transform.affine_inverse() * g)


## um quadro do visual com o acelerador "a" (o mesmo passo do car)
func _quadro(a: float, quadros := 60) -> void:
	car.throttle = a
	for k in quadros:
		car._update_visuals(1.0 / 60.0, 0.0)


func _conferir() -> void:
	var v: Dictionary = Main.ATVS[i]
	var ac = car.acelerador
	if ac == null:
		_falha("%s sem alavanca" % v.id)
		return
	var sk: Skeleton3D = car.piloto.skel
	var hb: MeshInstance3D = car.susp_vis.truck.Handlebar.mi
	if ac.get_parent() != hb:
		_falha("%s alavanca fora do guidão" % v.id)
	_quadro(0.0)
	var c0: Vector3 = _jogo(ac.contato_global())
	var p0: Vector3 = _jogo(sk.global_transform * car.piloto.ponta_polegar())
	var b1: int = sk.find_bone("right_thumb_01")
	var b2: int = sk.find_bone("right_thumb_02")
	var o: Vector3 = _jogo(sk.global_transform * sk.get_bone_global_pose(b1).origin)
	var j: Vector3 = _jogo(sk.global_transform * sk.get_bone_global_pose(b2).origin)
	# a junta acima da reta base-ponta
	var t := clampf((j - o).dot(p0 - o) / (p0 - o).length_squared(), 0.0, 1.0)
	var acima: float = (j - (o + (p0 - o) * t)).y
	_quadro(1.0)
	var c1: Vector3 = _jogo(ac.contato_global())
	var p1: Vector3 = _jogo(sk.global_transform * car.piloto.ponta_polegar())
	var ang: float = ac.angulo
	print("%s %s: solto ponta-pá %.1f mm, junta %+.1f mm; acelerando ponta-pá %.1f mm, giro %.1f°, ponta andou %.1f cm (z %+.1f cm)" % [
		v.id, v.name, (p0 - c0).length() * 1000.0, acima * 1000.0, (p1 - c1).length() * 1000.0,
		rad_to_deg(ang), (p1 - p0).length() * 100.0, (p1.z - p0.z) * 100.0])
	if (p0 - c0).length() > 0.005 or (p1 - c1).length() > 0.005:
		_falha("polegar fora da pá")
	if acima <= 0.0:
		_falha("polegar dobrando pra baixo")
	if absf(ang - Acel.CURSO) > 1e-3:
		_falha("curso")
	if p1.z - p0.z < 0.015:
		_falha("a ponta não foi pra frente")
	# mão fora do guidão (manobra): a alavanca volta
	if car.manobra_anim and car.manobras:
		for k in car.manobras.tabela.size():
			if car.manobras.tabela[k].nome == "No_Hander":
				car.manobras.comecar(k)
		_quadro(1.0, 30)
		var mb: Array = car.manobra_anim.pose()
		print("  manobra: peso da mão direita %.2f, giro %.1f°" % [float(mb[7]) if mb.size() >= 9 else 1.0, rad_to_deg(ac.angulo)])
		if mb.size() < 9 or float(mb[7]) >= 0.5:
			_falha("No_Hander não soltou a mão (teste sem efeito)")
		elif ac.angulo > deg_to_rad(1.0):
			_falha("alavanca não voltou com a mão fora")
