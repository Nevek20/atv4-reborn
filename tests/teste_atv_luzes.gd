extends SceneTree
## ATV (dez/2026, pedido do Matheus): lanterna, farol, fumaça e escape
## tremendo nos 10 ATVs (melhorias NOSSAS, como nos buggies).
## Confere em cada um:
##  - lanterna de freio: a oval vermelha do chassi (cor do vértice) no
##    BRAKE_LIGHT do jogo, 1 brilho; sem lente de ré, a ré acende a lanterna
##    fraca (Luzes.RE_FRACA, re_lanterna);
##  - farol: só os 5 com lente na carenagem (Farol.LAMPADAS_ATV), as lâmpadas
##    viradas pra frente e na frente do carro; o Wildcat tem 3 (os 2 redondos
##    embaixo do bico e a faixa do meio, que usa o mesmo desenho da lente);
##  - fumaça: 1 cano, a boca no fim da peça Body/Exhaust (o EXHAUST do jogo
##    fica 36 cm à frente, na entrada do abafador), saindo pra trás;
##  - motor tremendo: o abafador (peça Exhaust) dentro do Escape do
##    motor_treme e a boca da fumaça presa nele; motor separado do chassi
##    embaixo do banco (virabrequim atravessado: eixo x).
## Uso: godot --headless --path . -s res://tests/teste_atv_luzes.gd
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Luzes := preload("res://carro/visual/luzes.gd")
const Farol := preload("res://carro/visual/farol.gd")

const FAROL_ESPERADO := {"ATV_01": 2, "ATV_02": 1, "ATV_04": 2, "ATV_05": 2, "ATV_08": 3}

var i := -1
var car = null
var falhas := 0


func _process(_dt: float) -> bool:
	if car != null:
		_conferir()
		car.free()
		car = null
	i += 1
	if i >= Main.ATVS.size():
		print("teste_atv_luzes: %s" % ("ok" if falhas == 0 else "FALHA"))
		return true
	car = Car.new()
	Main.configurar(car, Main.ATVS[i])
	car.suspension = false
	root.add_child(car)
	car.set_physics_process(false)
	car.set_process(false)
	return false


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _conferir() -> void:
	var v: Dictionary = Main.ATVS[i]
	print("%s %s" % [v.id, v.name])
	# lanterna
	var l = car.luzes
	if l == null:
		_falha("sem lanterna")
	else:
		var bl: Vector3 = car.points.get("BRAKE_LIGHT", Vector3.INF)
		print("  lanterna: %d faces, %d brilho(s), ré na lanterna %s" % [l.faces.freio, l.halos.freio, l.re_na_lanterna])
		if l.faces.freio == 0 or l.halos.freio != 1 or l.faces.re != 0 or not l.re_na_lanterna:
			_falha("lanterna")
		# freio cheio, ré fraca, nada apagado
		l.atualizar(1.0, 1.0, false)
		var freio: float = l.aceso.freio
		l.atualizar(1.0, 0.0, true)
		var re: float = l.aceso.freio
		l.atualizar(1.0, 0.0, false)
		var nada: float = l.aceso.freio
		print("  freio %.2f  ré %.2f  solto %.2f" % [freio, re, nada])
		if freio != 1.0 or absf(re - Luzes.RE_FRACA) > 1e-4 or nada != 0.0:
			_falha("acender")
		if not bl.is_finite():
			_falha("sem BRAKE_LIGHT")
	# farol
	var f = car.farol
	var n_farol: int = f.lampadas.size() if f else 0
	var esperado: int = FAROL_ESPERADO.get(v.id, 0)
	print("  farol: %d lâmpada(s) (esperado %d) %s" % [n_farol, esperado,
		" ".join(f.lampadas.map(func(x): return "(%.2f, %.2f, %.2f) n.z %.2f" % [x.c.x, x.c.y, x.c.z, x.n.z])) if f else ""])
	if n_farol != esperado:
		_falha("farol")
	if f and not f.lampadas.all(func(x): return x.n.z > 0.5 and x.c.z > 0.3):
		_falha("farol virado")
	# fumaça e boca
	var fm = car.fumaca
	var pe: Vector3 = car.points.get("EXHAUST", Vector3.INF)
	var pj: Vector3 = car.escape_jogo.get("EXHAUST", Vector3.INF)
	var d: Vector3 = car.points_rot["EXHAUST"].z if car.points_rot.has("EXHAUST") else Vector3.ZERO
	print("  boca (%.3f, %.3f, %.3f) direção (%.2f, %.2f, %.2f), jogo (%.2f, %.2f, %.2f), canos %d" % [
		pe.x, pe.y, pe.z, d.x, d.y, d.z, pj.x, pj.y, pj.z, fm.canos.size() if fm else 0])
	if fm == null or fm.canos.size() != 1:
		_falha("fumaça")
	if not (pe.z < -0.9 and pe.z > -0.95 and absf(pe.x - 0.183) < 0.01 and pe.y > 0.59 and pe.y < 0.62):
		_falha("boca fora do fim do abafador")
	if d.z > -0.99 or not pj.is_finite():
		_falha("direção / ponto do jogo")
	# motor tremendo
	var mt = car.motor_treme
	if mt == null:
		_falha("sem motor_treme")
	else:
		var ex: MeshInstance3D = car.pecas_corpo.get("Exhaust")
		var preso: bool = ex != null and mt.malha_escape != null and ex.get_parent() == mt.malha_escape
		print("  motor: %d faces em %d peças, eixo %s, abafador preso %s, boca %s" % [mt.faces, mt.pecas, mt.eixo,
			preso, mt.bocas])
		if mt.malha == null or mt.faces < 300 or not preso or mt.bocas.get("EXHAUST", 0) != 2 \
				or mt.eixo != Vector3(1, 0, 0):
			_falha("motor / escape")
		# o abafador no mesmo lugar de antes (só treme)
		if ex and (ex.global_position - car.body_mi.global_position).length() > 1e-4:
			_falha("abafador saiu do lugar")
		mt.atualizar(3000.0, 1.0, 0.02)
		var vib: Vector3 = mt.malha_escape.position
		print("  vibração do escape %.2f mm" % (vib.length() * 1000.0))
		if vib.length() <= 0.0 or vib.length() > 0.003:
			_falha("vibração")
