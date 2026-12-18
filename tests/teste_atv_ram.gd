extends SceneTree
## Piloto do ATV x RAM do jogo (dez/2026): os 6 save states do Matheus no
## atv4-dados (atv_parado_vira, atv_empinando, atv_2rodas, atv_ar_puxando,
## atv_mortal, atv_cl01_largada), lidos pelo re/atv_piloto_ram.py em
## tests/ref/ref_ram_atv.json. Confere, de igual pra igual:
##  - pose do grafo 0x18d5d0 no estado da RAM (d, r, i, ar, vel = 0, 1, 2,
##    3, 6 do rider+0x2d8; sem o IK) = a pose que o jogo montou (nó 15 no
##    corpo, matrizes locais nos dedos e panos), no GDScript E no C++: só
##    bate com a mistura em linha reta sem normalizar (0x22cd08, a mesma da
##    moto) e com os ossos fora da máscara do corpo FIXOS no TURN_CENTRE_SLOW
##    quadro 0 (o ATV não tem Mask_Base; o atv_2rodas separa);
##  - fator de LOD (o jogo multiplica todos os pesos; 0.72 na largada da
##    CL01): os pesos da RAM = estado x LOD (o re/atv_piloto_ram.py confere).
##    Na largada da CL01 os buffers são do quadro anterior (buffers_atuais
##    false: o save caiu entre os pesos e o cálculo); ali só C++ = GDScript
##    com o LOD;
##  - ARSE e origem do piloto (rider+0x2f0 / +0x300).
## Uso: godot --headless --path . -s res://tests/teste_atv_ram.gd

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Terrain := preload("res://pista/terrain.gd")
const REF := "res://tests/ref/ref_ram_atv.json"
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
		var e := maxf(minf((qn - q).length(), (qn + q).length()),
			sk.get_bone_pose_position(b).distance_to(t))
		dt = maxf(dt, sk.get_bone_pose_position(b).distance_to(t))
		dq = maxf(dq, minf((qn - q).length(), (qn + q).length()))
		if e >= maxf(dt, dq):
			onde = sk.get_bone_name(b)
	return [dt, dq, onde]


func _physics_process(_dt: float) -> bool:
	if car == null or not car.is_inside_tree():
		return false
	passo += 1
	if passo < 3:
		return false
	var pil = car.piloto
	if pil == null or not pil.atv:
		print("teste_atv_ram: FALHA (sem o piloto do ATV: rode o tools/piloto.py)")
		return true
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REF))
	var sk: Skeleton3D = pil.skel
	var tem_cpp: bool = pil._cpp_atv
	print("  C++ %s" % str(tem_cpp))
	for nome in ref:
		var o: Dictionary = ref[nome]
		var s: Array = o.estado
		var linha := "  %-17s" % nome
		var alvo: Array = o.pose
		if not o.buffers_atuais:
			# pose do C++ como referência do GDScript (com o LOD da RAM)
			if not tem_cpp:
				print(linha + "  buffers do quadro anterior, sem C++: só ARSE e origem")
				continue
			pil._cpp_atv = true
			pil.pose_atv(s[0], s[1], s[2], s[3], s[6], [], [], float(o.lod))
			alvo = []
			for b in sk.get_bone_count():
				var p := sk.get_bone_pose_position(b)
				var q := sk.get_bone_pose_rotation(b)
				alvo.append([p.x, p.y, p.z, q.x, q.y, q.z, q.w])
			linha += "  (buffers do quadro anterior: GD x C++, lod %.3f)" % float(o.lod)
		for cpp in ([true, false] if tem_cpp and o.buffers_atuais else [false]):
			pil._cpp_atv = cpp
			pil.pose_atv(s[0], s[1], s[2], s[3], s[6], [], [], float(o.lod))
			var d := _diferenca(sk, alvo)
			linha += "  %s t %.6f q %.6f" % ["C++" if cpp else "GD ", d[0], d[1]]
			if d[0] > TOL_T or d[1] > TOL_Q:
				_falha("%s (%s): pose do grafo x %s t %.6f q %.6f (pior %s)" % [nome,
					"C++" if cpp else "GDScript", "RAM" if o.buffers_atuais else "C++",
					d[0], d[1], d[2]])
		pil._cpp_atv = tem_cpp
		# ARSE e origem (rider+0x2f0 / rider+0x300)
		var arse: Vector3 = car.points.get("ARSE", Vector3.ZERO)
		var org: Vector3 = car.banco() - pil.root_pos
		var ea := arse.distance_to(_v3(o.arse))
		var eo := org.distance_to(_v3(o.origem))
		linha += "  ARSE %.4f origem %.4f" % [ea, eo]
		if ea > 1e-3 or eo > 1e-3:
			_falha("%s: ARSE %s (RAM %s), origem %s (RAM %s)" % [nome, str(arse), str(o.arse),
				str(org), str(o.origem)])
		print(linha)
	print("teste_atv_ram: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	return true
