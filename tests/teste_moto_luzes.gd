extends SceneTree
## Lanterna de freio das motos (NOSSO, "luzes", dez/2026; o Matheus: em
## todas que têm a lente; a Phoenix, só pintada, ele pediu depois). O .pts da moto não tem ponto de
## luz: o ponto é nosso (car.LUZES_NOSSAS) na lente vermelha da ponta do
## paralama de trás, que é da carenagem (peça Fairing, textura
## MXBike_Engine; a da Vandal é outra). Confere nas 10:
##  - as 8 com lente: achada na Fairing (não na carroceria), 1 brilho a
##    menos de 4 cm do ponto virado pra trás, sem ré; acende com o freio,
##    apaga solto e não acende na ré;
##  - Phoenix: a lanterna pintada na carenagem acende igual (ponto nosso);
##  - Avenger (sem lente): sem lanterna;
##  - motos antigas (bônus MX 01 e 02): o BRAKE_LIGHT é do .pts delas e a
##    lente da malha do quadro (não têm carenagem).
## Uso: godot --headless --path . -s res://tests/teste_moto_luzes.gd
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")

const SEM := ["BIKE_09"]     # Avenger

var ids: Array = []
var i := -1
var car = null
var falhas := 0


func _initialize() -> void:
	for v in Main.frota_jogo():
		if String(v.id).begins_with("BIKE"):
			ids.append(v)


func _process(_dt: float) -> bool:
	if car != null:
		_conferir()
		car.free()
		car = null
	i += 1
	if i >= ids.size():
		if ids.size() != 12:
			_falha("%d motos na frota (esperado 10 + as 2 antigas)" % ids.size())
		print("teste_moto_luzes: %s" % ("ok" if falhas == 0 else "FALHA"))
		quit(1 if falhas else 0)
		return true
	car = Car.new()
	Main.configurar(car, ids[i])
	car.suspension = false
	root.add_child(car)
	car.set_physics_process(false)
	car.set_process(false)
	return false


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _conferir() -> void:
	var v: Dictionary = ids[i]
	var l = car.luzes
	var quer: bool = not (v.id in SEM)
	if not quer:
		print("%s %s: %s" % [v.id, v.name, "sem lanterna" if l == null else "COM lanterna"])
		if l != null:
			_falha("%s acende lanterna" % v.id)
		return
	if l == null:
		print("%s %s: sem lanterna" % [v.id, v.name])
		_falha("%s sem lanterna" % v.id)
		return
	# moto antiga (bônus): sem carenagem, a lente é da malha do quadro
	var fa: MeshInstance3D = car.pecas_corpo.get("Fairing", car.body_mi)
	var bl: Vector3 = car.points.get("BRAKE_LIGHT", Vector3.INF)
	var na_fairing := 0
	var halo: MeshInstance3D = null
	for n in l._nos.freio:
		if n.get_parent() == fa:
			na_fairing += 1
		if String(n.name).begins_with("Halo"):
			halo = n
	var dist := halo.position.distance_to(bl) if halo else INF
	var frente: Vector3 = halo.mesh.material.get_shader_parameter("frente") if halo else Vector3.ZERO
	l.atualizar(1.0, 1.0, false)
	var freio: float = l.aceso.freio
	l.atualizar(1.0, 0.0, false)
	var solto: float = l.aceso.freio
	l.atualizar(1.0, 0.0, true)
	var re: float = l.aceso.freio
	print("%s %s: %d faces, %d brilho, na %s %d de %d, brilho a %.1f cm do ponto, virado %s, freio %.1f solto %.1f ré %.1f" % [
		v.id, v.name, l.faces.freio, l.halos.freio, fa.name, na_fairing, l._nos.freio.size(), dist * 100.0,
		str(frente.snapped(Vector3.ONE * 0.01)), freio, solto, re])
	if l.faces.freio < 5 or l.halos.freio != 1 or l.faces.re != 0 or l.re_na_lanterna:
		_falha("%s: lente / brilho / ré" % v.id)
	if na_fairing != l._nos.freio.size():
		_falha("%s: lente fora da carenagem" % v.id)
	if dist > 0.04 or frente.z > -0.5:
		_falha("%s: brilho longe do ponto ou não virado pra trás" % v.id)
	if freio != 1.0 or solto != 0.0 or re != 0.0:
		_falha("%s: acender" % v.id)
