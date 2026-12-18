extends SceneTree
## Mede a câmera do guidão do ATV (MountOnHandlebars) em relação ao guidão e
## às mãos do piloto: ângulo abaixo do centro da tela e se cabem no FOV.
## Uso: godot --headless --path . -s res://tests/medir/medir_cam_guidao.gd
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Terrain := preload("res://pista/terrain.gd")
const GameCamera := preload("res://camera/game_camera.gd")
var car
var n := 0

func _initialize() -> void:
	var terrain = Terrain.new()
	root.add_child(terrain)
	for x in Main.frota_jogo():
		if x.id == "ATV_10":
			car = Car.new()
			Main.configurar(car, x)
	car.terrain = terrain
	root.add_child(car)

func _process(_dt: float) -> bool:
	n += 1
	if n < 5:
		return false
	var g = GameCamera.load_set(Main.CAM_XML, "ATVCamSet_Generic", "MountOnHandlebars")
	var xf: Transform3D = car.global_transform
	var bb := xf.basis.orthonormalized()
	var pos: Vector3 = xf * (car.corpo(Vector3.ZERO) + g.pos_off)
	var o: Vector3 = g.p.get("orient", Vector3.ZERO)
	var fwd := bb.z.rotated(bb.x, deg_to_rad(o.x))     # X > 0 olha pra baixo (0x61e390)
	var meia := rad_to_deg(atan(0.375 / float(g.p.FOV)))
	print("câmera: pos_off %s, orient %s, FOV %.2f (meia altura %.1f°), frente %s" % [g.pos_off, o, g.p.FOV, meia, fwd])
	var alvos: Array = car._alvos_maos_atv() if car.piloto else []
	var pts := {}
	if car.points.has("HANDLEBAR"):
		pts["HANDLEBAR"] = xf * car.corpo(car.points.HANDLEBAR)
	if car.piloto:
		var sk: Skeleton3D = car.piloto.skel
		for k in 2:
			pts["palma %d" % k] = sk.global_transform * sk.get_bone_global_pose(car.piloto._braco_atv[k][2]).origin
	for k in pts:
		var d: Vector3 = pts[k] - pos
		var ang := rad_to_deg(asin(clampf(d.normalized().dot(bb.y), -1, 1))) - rad_to_deg(asin(clampf(fwd.dot(bb.y), -1, 1)))
		print("  %s: %.2f m à frente, %.2f m abaixo, %.1f° do centro (borda %.1f°)" % [k, d.dot(bb.z), -d.dot(bb.y), ang, -meia])
	quit()
	return true
