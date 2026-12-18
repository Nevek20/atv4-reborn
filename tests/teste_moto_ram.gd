extends SceneTree
## Piloto da moto x RAM do jogo (dez/2026): os 5 save states do Matheus com a
## Guv'nor 650 (BIKE_10) no atv4-dados (moto_parado, moto_andando,
## moto_virando, moto_empinando, moto_voando), lidos pelo re/moto_ram.py em
## tests/ref/ref_ram_moto.json. Confere, de igual pra igual:
##  - pose do grafo 0x18f1f8 no estado s da RAM (sem o IK) = a pose que o
##    jogo montou (nó 18 no corpo + Mask_Base nos dedos e panos), no
##    GDScript E no C++: só bate com a mistura em linha reta sem normalizar
##    (0x22cd08) e com o Merge_Mask (0x230430);
##  - máscara base (dedos e panos) pelo nome = a da RAM (0x7f4718 +0x20);
##  - ARSE e origem do piloto (rider+0x2f0 / +0x300);
##  - saída da mola do corpo (0x1a8a98) no x da RAM;
##  - mistura com o B do outro lado (dot < 0) = com o B virado (o VU0 alinha:
##    o espelho do jogo nega o quatérnio e a RAM ainda bate).
## Uso: godot --headless --path . -s res://tests/teste_moto_ram.gd

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Terrain := preload("res://pista/terrain.gd")
const Piloto := preload("res://carro/piloto/piloto.gd")
const REF := "res://tests/ref/ref_ram_moto.json"
const TOL_T := 1e-4             # m
const TOL_Q := 1e-4

var car
var falhas := 0
var passo := 0


func _initialize() -> void:
	var terrain = Terrain.new()
	root.add_child(terrain)
	var v := {}
	for x in Main.frota_jogo():
		if x.id == "BIKE_10":
			v = x
	car = Car.new()
	Main.configurar(car, v)
	car.terrain = terrain
	root.add_child(car)
	car.test_input = {"thr": 0.0, "brk": 0.0, "steer": 0.0, "lean": 0.0}


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## pior diferença (posição, quatérnio normalizado) entre o esqueleto e a RAM
func _diferenca(sk: Skeleton3D, pose: Array) -> Array:
	var dt := 0.0
	var dq := 0.0
	var onde := ""
	for b in sk.get_bone_count():
		var r: Array = pose[b]
		var t := Vector3(r[0], r[1], r[2])
		var q := Quaternion(r[3], r[4], r[5], r[6]).normalized()
		var qn: Quaternion = sk.get_bone_pose_rotation(b)
		var e := minf((qn - q).length(), (qn + q).length())
		dt = maxf(dt, sk.get_bone_pose_position(b).distance_to(t))
		if e > dq:
			dq = e
			onde = sk.get_bone_name(b)
	return [dt, dq, onde]


func _physics_process(_dt: float) -> bool:
	if car == null or not car.is_inside_tree():
		return false
	passo += 1
	if passo < 3:
		return false
	var pil = car.piloto
	if pil == null or not pil.moto:
		print("teste_moto_ram: FALHA (sem o piloto da moto: rode o tools/piloto.py)")
		return true
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REF))
	var sk: Skeleton3D = pil.skel
	var tem_cpp: bool = pil._cpp_moto
	print("  C++ %s" % str(tem_cpp))
	for nome in ref:
		var o: Dictionary = ref[nome]
		var s := PackedFloat32Array(o.estado)
		var linha := "  %-15s" % nome
		for cpp in ([true, false] if tem_cpp else [false]):
			pil._cpp_moto = cpp
			pil.pose_moto(s, [])
			var d := _diferenca(sk, o.pose)
			linha += "  %s t %.6f q %.6f" % ["C++" if cpp else "GD ", d[0], d[1]]
			if d[0] > TOL_T or d[1] > TOL_Q:
				_falha("%s (%s): pose do grafo x RAM t %.6f q %.6f (pior %s)" % [nome,
					"C++" if cpp else "GDScript", d[0], d[1], d[2]])
		pil._cpp_moto = tem_cpp
		# máscara base pelo nome = a da RAM
		var mb: Array = []
		for b in pil._mascara_base:
			mb.append(b)
		var mr: Array = []
		for b in o.mascara_base:
			mr.append(int(b))
		if mb != mr:
			_falha("%s: máscara base %s, RAM %s" % [nome, str(mb), str(mr)])
		# ARSE e origem (rider+0x2f0 / rider+0x300)
		var arse: Vector3 = car.points.get("ARSE", Vector3.ZERO)
		var org: Vector3 = car.banco() - pil.root_pos
		var ea := arse.distance_to(_v3(o.arse))
		var eo := org.distance_to(_v3(o.origem))
		linha += "  ARSE %.4f origem %.4f" % [ea, eo]
		if ea > 1e-3 or eo > 1e-3:
			_falha("%s: ARSE %s (RAM %s), origem %s (RAM %s)" % [nome, str(arse), str(o.arse),
				str(org), str(o.origem)])
		# mola do corpo: saída no x da RAM
		var em := 0.0
		for k in 3:
			em = maxf(em, absf(car.mola_saida(float(o.mola.x[k])) - float(o.mola.saida[k])))
		linha += "  mola %.6f" % em
		if em > 1e-4:
			_falha("%s: saída da mola %.6f fora da RAM" % [nome, em])
		print(linha)
	# hemisfério: misturar com -B dá o mesmo que com B
	var qa := Quaternion(Vector3(0.3, 1, 0.2).normalized(), 0.7)
	var qb := Quaternion(Vector3(-0.5, 0.4, 1).normalized(), 2.4)
	var m1: Quaternion = Piloto._mx([[Vector3.ZERO], [qa]], [[Vector3.ZERO], [qb]], 0.37)[1][0]
	var m2: Quaternion = Piloto._mx([[Vector3.ZERO], [qa]], [[Vector3.ZERO], [-qb]], 0.37)[1][0]
	print("  mistura com -B: %.7f" % (m1 - m2).length())
	if (m1 - m2).length() > 1e-6:
		_falha("mistura com o B do outro lado não alinha (%.7f)" % (m1 - m2).length())
	print("teste_moto_ram: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	return true
