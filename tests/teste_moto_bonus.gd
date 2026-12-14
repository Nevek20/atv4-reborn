extends SceneTree
## Motos antigas (bônus, dez/2026, o Matheus escolheu): CHASSIS_Bike_01 e 02
## (#73f00a07 e #eaf95bbd no archive), motos inteiras que nenhum veículo
## usa, com plásticos, banco e escape na malha do quadro. NOSSO: Stinger 125
## (Honda CR125R 2005) e Cyclone 250 (Yamaha YZ250F 2006), a pintura pronta
## do Generic (MXBikeFairing vermelha 2 e azul 8) e a outra cor como
## resgatada. Física NOSSA: a moto do jogo da mesma classe (Racoon 125 2T e
## Trailhog 250 4T) com o peso e a potência da de verdade (FISICA). Confere:
##  - as 2 no main.MOTOS (bônus), chave própria (BIKE_BONUS_0N), corpo = o
##    quadro antigo, sem carenagem nem peça de escape, som próprio (info.csv);
##  - massa e torque = os da moto de base x FISICA (0.1%);
##  - pintura de fábrica = a pronta (pixel a pixel), a resgatada troca pra
##    outra cor e pintar({}) volta pra de fábrica (sem camadas);
##  - lanterna pelo BRAKE_LIGHT do .pts delas (as 10 de hoje não têm), 1
##    brilho; comandos da moto e corrente (emprestada: car.CORRENTE_DE, 34
##    triângulos);
##  - andando 6 s no treino livre: em pé; a Stinger (mais pesada, o mesmo
##    torque) um pouco atrás da Racoon e a Cyclone (mais torque) um pouco na
##    frente da Trailhog (VEL: a razão com a de base).
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_moto_bonus.gd
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")

## [pasta, id (a moto de base), corpo, a outra pintura, nome]
const CASOS := [["bike_bonus_01", "BIKE_01", "18963_bloco.obj", "Azul 8", "Stinger 125"],
	["bike_bonus_02", "BIKE_03", "18969_bloco.obj", "Vermelha 2", "Cyclone 250"]]
## massa e torque x a moto de base: Stinger = CR125R 197 lb x YZ125 189 lb
## (seco, fichas americanas), o mesmo torque (sem dinamômetro da 2005);
## Cyclone = YZ250F 206 lb x KX250F 204 lb, 33.6 x 33.0 hp (Cycle News 2006)
const FISICA := {"bike_bonus_01": [1.042, 1.0], "bike_bonus_02": [1.0101, 1.0177]}
## velocidade em 6 s / a da moto de base (medido dez/2026: 0.989 e 1.006)
const VEL := {"bike_bonus_01": [0.982, 0.996], "bike_bonus_02": [1.001, 1.012]}

var falhas := 0
var etapa := 0
var main = null
var fila := []            # pastas pra andar: [pasta, ...]
var k := -1
var f := 0
var f0 := 0
var vel := {}             # pasta -> km/h depois de 6 s


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


static func _entrada(pasta: String) -> Dictionary:
	for v in Main.MOTOS:
		if String(v.dir).get_file() == pasta:
			return v
	return {}


static func _mesma(t: Texture2D, img: Image) -> bool:
	var ti: Image = t.get_image() if t else null
	if ti == null or img == null or ti.get_size() != img.get_size():
		return false
	ti = ti.duplicate()
	ti.clear_mipmaps()
	ti.convert(img.get_format())
	return ti.get_data() == img.get_data()


func _conferir_estatico() -> void:
	for cs in CASOS:
		var v := _entrada(cs[0])
		print("== %s" % cs[0])
		if v.is_empty() or not v.get("bonus", false) or v.id != cs[1] or v.name != cs[4]:
			_falha("%s fora do main.MOTOS (ou não é bônus %s com o id %s)" % [cs[0], cs[4], cs[1]])
			continue
		var tem_som := FileAccess.file_exists(String(v.get("som", "")).path_join("info.csv"))
		print("  %s, som %s (info.csv %s)" % [v.name, String(v.get("som", "")).get_file(), tem_som])
		if not tem_som:
			_falha("sem o info.csv do som")
		var c = Car.new()
		Main.configurar(c, v)
		c.suspension = true
		root.add_child(c)
		c.set_physics_process(false)
		c.set_process(false)
		var corpo := String(c.model_path).get_file()
		print("  chave %s, corpo %s, peças do corpo %s" % [c.chave(), corpo, str(c.pecas_corpo.keys())])
		if c.chave() != cs[0].to_upper() or corpo != cs[2] or not c.pecas_corpo.is_empty():
			_falha("chave / corpo / carenagem")
		# física x a moto de base
		var b = Car.new()
		Main.configurar(b, _entrada(cs[1].to_lower()))
		root.add_child(b)
		b.set_physics_process(false)
		b.set_process(false)
		var rm: float = c.mass / b.mass
		var rt: float = c.P.drive_scale / b.P.drive_scale
		print("  massa %.1f kg (x%.4f), torque x%.4f da %s" % [c.mass, rm, rt, cs[1]])
		if absf(rm - FISICA[cs[0]][0]) > 0.001 or absf(rt - FISICA[cs[0]][1]) > 0.001:
			_falha("física diferente da esperada (FISICA)")
		b.free()
		# pintura de fábrica = a pronta
		var img := Image.load_from_file(ProjectSettings.globalize_path(c.pasta_carro().path_join("pintura.png")))
		img.convert(Image.FORMAT_RGBA8)
		var fab_ok := _mesma(c._mats_pintura[0].albedo_texture, img) if not c._mats_pintura.is_empty() else false
		var resg: Dictionary = c.pinturas_resgatadas()
		c.pintar({"resgatada": cs[3]})
		var outra := Image.load_from_file(ProjectSettings.globalize_path(resg.get(cs[3], "")))
		if outra:
			outra.convert(Image.FORMAT_RGBA8)
		var resg_ok := _mesma(c._mats_pintura[0].albedo_texture, outra) if not c._mats_pintura.is_empty() else false
		var volta := c.pintar({})
		var volta_ok := _mesma(c._mats_pintura[0].albedo_texture, img) if not c._mats_pintura.is_empty() else false
		print("  pintura de fábrica %s, resgatada %s %s, volta %s %s" % [fab_ok, cs[3], resg_ok, volta, volta_ok])
		if not (fab_ok and resg_ok and volta and volta_ok):
			_falha("pintura (fábrica / resgatada / volta)")
		# lanterna pelo .pts delas, comandos e corrente
		var l = c.luzes
		var bl: bool = c.points.has("BRAKE_LIGHT")
		print("  BRAKE_LIGHT no .pts %s, lanterna %s (%d faces, %d brilho), comandos %s, corrente %s" % [bl, l != null,
			l.faces.freio if l else 0, l.halos.freio if l else 0, c.comandos_moto != null,
			not (c.susp_vis.corrente as Dictionary).is_empty() if c.susp_vis else false])
		if not bl or l == null or l.halos.freio != 1:
			_falha("lanterna")
		var corr: Dictionary = c.susp_vis.corrente if c.susp_vis else {}
		var n_corr := 0
		if not corr.is_empty():
			var m: Mesh = (c.susp_vis.truck.RearAxle.mis.back() as MeshInstance3D).mesh
			for s in m.get_surface_count():
				n_corr += (m.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		print("  corrente de %s: %d triângulos" % [c.CORRENTE_DE.get(c.chave(), "-"), n_corr])
		if c.comandos_moto == null or n_corr != 34:
			_falha("sem comandos ou sem a corrente")
		c.free()


func _process(_dt: float) -> bool:
	if etapa == 0:
		_conferir_estatico()
		for cs in CASOS:
			fila.append(cs[0])
			fila.append(cs[1].to_lower())         # a moto de base
		main = load("res://main.tscn").instantiate()
		root.add_child(main)
		etapa = 1
		return false
	f += 1
	if k < 0 or f - f0 == 340:
		if k >= 0:
			var c = main.car
			var b: Basis = c.global_transform.basis
			vel[fila[k]] = c.linear_velocity.length() * 3.6
			print("  %s andando 6 s: %.1f km/h, em pé %s" % [fila[k], vel[fila[k]], b.y.y > 0.8])
			if b.y.y <= 0.8:
				_falha("%s caiu andando reto" % fila[k])
		k += 1
		if k >= fila.size():
			for cs in CASOS:
				var a: float = vel.get(cs[0], 0.0)
				var base: float = vel.get(cs[1].to_lower(), 1.0)
				var r := a / base
				print("%s x %s: %.1f x %.1f km/h (x%.4f, esperado %.4f..%.4f)" % [cs[4], cs[1], a, base, r, VEL[cs[0]][0], VEL[cs[0]][1]])
				if r < VEL[cs[0]][0] or r > VEL[cs[0]][1]:
					_falha("%s fora da faixa x a moto de base" % cs[4])
			print("teste_moto_bonus: %s" % ("ok" if falhas == 0 else "FALHA"))
			quit(1 if falhas else 0)
			return true
		var ids: Array = Main.frota_jogo().map(func(x): return String(x.dir).get_file())
		main.car.queue_free()
		main.spawn_vehicle(ids.find(fila[k]), main.spawn_point(), deg_to_rad(main.spawn_yaw()))
		f0 = f
		return false
	if f - f0 > 40:
		main.car.test_input = {"steer": 0.0, "thr": 1.0, "brk": 0.0, "hb": false}
	return false
