extends SceneTree
## Primeira pessoa do ATV: distância do olho (car.driver_eye) aos antebraços
## (osso do antebraço -> palma) virando e inclinando, pra ver quando o braço
## entra na câmera. Uso: godot --headless --path . -s res://tests/medir/medir_fp_atv.gd -- [ATV_10]

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Terrain := preload("res://pista/terrain.gd")

var car
var casos := []
var k := -1
var n := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var vid := args[0] if args.size() > 0 else "ATV_10"
	var terrain = Terrain.new()
	root.add_child(terrain)
	for x in Main.frota_jogo():
		if x.id == vid:
			car = Car.new()
			Main.configurar(car, x)
	car.terrain = terrain
	root.add_child(car)
	for s in [-1.0, 0.0, 1.0]:
		for l in [-1.0, 0.0, 1.0]:
			casos.append([s, l])


func _seg(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _process(_dt: float) -> bool:
	if car == null or not car.is_inside_tree() or car.piloto == null:
		return false
	n += 1
	if n % 60 != 0:
		return false
	if k >= 0:
		var pil = car.piloto
		var sk: Skeleton3D = pil.skel
		var olho: Vector3 = car.driver_eye()
		var r := []
		for m in 2:
			var a := sk.global_transform * sk.get_bone_global_pose(pil._braco_atv[m][1]).origin
			var b := sk.global_transform * sk.get_bone_global_pose(pil._braco_atv[m][2]).origin
			r.append(_seg(olho, a, b))
		print("  vira %+.0f inclina %+.0f: olho a %.3f (dir) / %.3f (esq) m do eixo do antebraço" % [casos[k][0], casos[k][1], r[0], r[1]])
	k += 1
	if k >= casos.size():
		quit()
		return true
	car.test_input = {"thr": 0.0, "brk": 0.0, "steer": casos[k][0], "lean": casos[k][1]}
	return false
