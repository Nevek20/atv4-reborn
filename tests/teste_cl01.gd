extends SceneTree
## Pista CL_01 (etapa 1, nov/2026): relevo e material do stream (STREAMT/CL/
## CL01.001, o do Env Supercross, pelo tools/extrair_material.py, 12 x 12
## tiles, Z0 1536; o .000 tem o mesmo relevo e material) x a RAM
## dos saves do Matheus parados na largada (atv_cl01_largada e
## atv_parado_vira: contato das 4 rodas W+0x130 e material W+0x140, mundo do
## jogo). Confere:
##  - Z0 = 1536 (a struct do relevo, *0x7f48dc: z de 1536 a 3072);
##  - altura nas 8 rodas = 4.000 (chão plano da largada) a 1 mm;
##  - material nas 8 rodas = o da RAM (0 e 1: COMMON_1 e COMMON_2);
##  - a largada do main (PISTAS.cl01) = centro das rodas e a frente do save;
##  - andando (atv_2rodas, 58 km/h, lombada): o plano de contato que o jogo
##    guarda (normal W+0x110, d W+0x11c) cai no nosso relevo a < 1.5 cm. O
##    ponto W+0x130 em si fica 4.3 / 2.8 cm ABAIXO desse plano (roda afundada,
##    suspensão no fim do curso): não comparar ele com a altura do chão;
##  - o ATV_10 solto na largada assenta com as 4 rodas no chão e fica parado;
##  - etapa 2: o evento CL_01_SUPERCROSS (data/pistas/cl01/objetos.json, do
##    tools/rx01_objetos.py --pista cl01): 822 instâncias (85 pingus, 737
##    bantams), 25 modelos com KDt, os TrackBlox soltos (Wildcard do
##    InstanceDatabase, casco GEN_TrackBlox(_Long).hsc). Com os modelos
##    gerados (assets/pista/cl01, fora do git): nenhum faltando, as 822
##    desenhadas (o StartTrap com as 2 partes: pista/portao.gd), cada fardo / bloco com a cor
##    de luz da instância (até 0.78, 0.69, 0.64: nada em 1.0), e o céu com as
##    2 cúpulas (a serra com névoa; textura presa na vertical); depois de 3 s
##    nenhum bloco saiu do lugar (congelados até alguém encostar).
## Sem o terreno gerado (assets/pista/terreno/cl01_*, fora do git) só avisa.
## Uso: godot --headless --path . -s res://tests/teste_cl01.gd

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Terrain := preload("res://pista/terrain.gd")
const Objetos := preload("res://pista/objetos_rx01.gd")
const Ceu := preload("res://pista/ceu.gd")

# contato das rodas no mundo do jogo (x, y, z) e material (W+0x140), da
# saída do tools/extrair_material.py --ram nos 2 saves
const RODAS_RAM := [
	[Vector3(832.87, 4.000, 2400.04), 0], [Vector3(832.86, 4.000, 2401.39), 0],
	[Vector3(831.82, 4.000, 2400.02), 1], [Vector3(831.79, 4.000, 2401.37), 1],
	[Vector3(832.85, 4.000, 2399.83), 0], [Vector3(832.84, 4.000, 2401.18), 0],
	[Vector3(831.80, 4.000, 2399.81), 0], [Vector3(831.77, 4.000, 2401.17), 1],
]
const FRENTE_RAM := Vector3(0.0157, -0.0118, -0.9998)   # atv_cl01_largada (re/atv_ram.py)
# atv_2rodas (FL e RL no chão): contato W+0x130, normal W+0x110, d W+0x11c
const PLANOS_RAM := [
	[Vector3(815.38422, 4.89865, 2244.94067), Vector3(0.298015952, 0.952058911, -0.069069885), -92.645996],
	[Vector3(816.29272, 4.58655, 2243.96802), Vector3(0.231494159, 0.971718729, -0.046618730), -88.840439],
]

var terrain
var car
var objetos = null                      # objetos_rx01.gd montado (com os modelos gerados)
var falhas := 0
var passos := 0
var pos0: Vector3


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _initialize() -> void:
	if not FileAccess.file_exists("res://assets/pista/terreno/cl01_height.bin"):
		print("teste_cl01: ok (sem assets/pista/terreno/cl01_*: python tools/extrair_material.py <dados>/stream/CL01.001 assets/pista/terreno --textura --materiais data/pistas/cl01/materials.xml)")
		quit(0)
		return
	Terrain.usar_pista("cl01")
	if Terrain.Z0 != 1536.0:
		_falha("Z0 %.0f (esperado 1536)" % Terrain.Z0)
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


## etapa 2: o evento (JSON, sempre) e, com os modelos gerados, a montagem
func _conferir_objetos() -> void:
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/pistas/cl01/objetos.json"))
	if not j is Dictionary:
		_falha("sem data/pistas/cl01/objetos.json")
		return
	var pingus := 0
	var blocos_json := 0
	for it in j.instancias:
		pingus += 1 if it.tipo == "pingu" else 0
		var q: Dictionary = j.interativos.get(it.modelo, {})
		blocos_json += 1 if q.get("classe", "") == "cObjectTrackBlock" else 0
	var com_kdt := 0
	for m in j.colisao:
		com_kdt += 1 if j.colisao[m].has("triangulos") else 0
	print("  evento: %d instâncias (%d pingus), %d modelos com KDt, %d soltos (fardos e TrackBlox)" % [
		j.instancias.size(), pingus, com_kdt, blocos_json])
	if j.instancias.size() != 822 or pingus != 85:
		_falha("instâncias do evento (esperado 822, 85 pingus)")
	if com_kdt != 25:
		_falha("modelos com KDt: %d (esperado 25)" % com_kdt)
	for m in ["GEN_TrackBlox_Chevron_01.bantam", "GEN_TrackBlox_Long_Laegers.bantam"]:
		var q: Dictionary = j.interativos.get(m, {})
		if q.get("classe", "") != "cObjectTrackBlock" or not j.colisao.get(m, {}).has("esferas"):
			_falha("%s sem a classe ou o casco do InstanceDatabase" % m)
	if not FileAccess.file_exists("res://assets/pista/cl01/modelos.json"):
		print("  (sem assets/pista/cl01: python tools/rx01_objetos.py <unpacked> --pista cl01)")
		return
	var ob = Objetos.new()
	root.add_child(ob)
	ob.montar()
	objetos = ob
	ob.carro = car
	var max_cor := 0.0
	var sem_cor := 0
	for b in ob.blocos:
		var mmi: MultiMeshInstance3D = null
		for c in (b.corpo as Node).get_children():
			if c is MultiMeshInstance3D:
				mmi = c
		if mmi == null:
			sem_cor += 1
			continue
		var cor: Color = mmi.get_meta("cor", Color.WHITE)
		max_cor = maxf(max_cor, maxf(cor.r, maxf(cor.g, cor.b)))
	print("  objetos: %d desenhadas, %d modelos, faltando %s, %d soltos (maior cor de luz %.2f)" % [
		ob.instancias, ob.modelos, str(ob.faltando), ob.blocos.size(), max_cor])
	if not ob.faltando.is_empty():
		_falha("modelos faltando: %s" % str(ob.faltando))
	if ob.instancias != 822:
		_falha("instâncias desenhadas: %d (esperado 822)" % ob.instancias)
	if ob.blocos.size() != blocos_json or sem_cor > 0:
		_falha("soltos: %d (esperado %d), %d sem a cor da instância" % [ob.blocos.size(), blocos_json, sem_cor])
	if absf(max_cor - 0.78) > 0.01:
		_falha("cor de luz dos soltos: máx %.2f (esperado 0.78 = 0.85 x Bantam)" % max_cor)
	var ceu = Ceu.new()
	root.add_child(ceu)
	if not ceu.montar() or ceu.cupulas.size() != 2:
		_falha("céu: %d cúpulas (esperado 2)" % ceu.cupulas.size())
		return
	var serra: MeshInstance3D = ceu.cupulas[1].no
	var m: Material = serra.mesh.surface_get_material(0)
	var m_ceu: Material = (ceu.cupulas[0].no as MeshInstance3D).mesh.surface_get_material(0)
	var presa := func(x: Material) -> bool:
		return x is ShaderMaterial and "clamp(UV.y" in (x as ShaderMaterial).shader.code
	print("  céu: %s + %s (névoa na serra %s, no céu %s; textura presa na vertical %s / %s)" % [
		ceu.cupulas[0].no.name, serra.name, str(m.get_meta("nevoa", false)), str(m_ceu.get_meta("nevoa", false)),
		str(presa.call(m_ceu)), str(presa.call(m))])
	if serra.name != "MOUNTAINRANGE_Default" or not m.get_meta("nevoa", false) or m_ceu.get_meta("nevoa", true):
		_falha("serra (Inner, Fog=1) com névoa e o céu (Fog=0) sem")
	if not presa.call(m_ceu) or not presa.call(m):
		_falha("textura das cúpulas tem que ficar presa na vertical (a saia do céu mostrava o azul de cima)")


## altura, material e largada x RAM (no 1º passo: o _ready do terreno já rodou)
func _conferir_chao() -> void:
	var dmax := 0.0
	for r in RODAS_RAM:
		var p: Vector3 = Terrain.do_jogo(r[0])
		var h: float = terrain.height_at(p.x, p.z)
		dmax = maxf(dmax, absf(h - r[0].y))
		var m: int = terrain.material_at(p.x, p.z)
		if m != r[1]:
			_falha("material em %s: %d (RAM %d)" % [str(r[0]), m, r[1]])
	print("  altura nas 8 rodas da RAM: maior diferença %.2f mm" % (dmax * 1000.0))
	if dmax > 0.001:
		_falha("altura da largada fora da RAM (%.2f mm)" % (dmax * 1000.0))
	# andando: plano de contato do jogo x relevo no xz do contato
	var txt := ""
	for q in PLANOS_RAM:
		var c0: Vector3 = q[0]
		var n: Vector3 = q[1]
		var d: float = q[2]
		var y_plano := -(d + n.x * c0.x + n.z * c0.z) / n.y
		var p: Vector3 = Terrain.do_jogo(c0)
		var dif: float = terrain.height_at(p.x, p.z) - y_plano
		txt += "  %+.1f mm (ponto %.1f cm abaixo do plano)" % [dif * 1000.0, -(n.dot(c0) + d) * 100.0]
		if absf(dif) > 0.015:
			_falha("plano de contato da RAM (atv_2rodas) a %.1f mm do relevo" % (dif * 1000.0))
	print("  atv_2rodas, relevo - plano de contato da RAM:" + txt)
	# largada do main = centro das 4 rodas do atv_cl01_largada e a frente dele
	var c := Vector3.ZERO
	for i in 4:
		c += Terrain.do_jogo(RODAS_RAM[i][0]) / 4.0
	var sp: Vector2 = Main.PISTAS.cl01.spawn
	var f: Vector3 = Terrain.dir_do_jogo(FRENTE_RAM)
	var yaw_ram := rad_to_deg(atan2(f.x, f.z))
	print("  largada: (%.2f, %.2f) x centro das rodas (%.2f, %.2f); frente %.1f° x RAM %.1f°" % [sp.x, sp.y, c.x, c.z, Main.PISTAS.cl01.yaw, yaw_ram])
	if Vector2(c.x, c.z).distance_to(sp) > 0.05:
		_falha("largada longe do centro das rodas da RAM")
	if absf(Main.PISTAS.cl01.yaw - yaw_ram) > 0.2:
		_falha("frente da largada fora da RAM")


func _physics_process(_dt: float) -> bool:
	if car == null or not car.is_inside_tree():
		return false
	var sp: Vector2 = Main.PISTAS.cl01.spawn
	if passos == 0:
		_conferir_chao()
		_conferir_objetos()
		car.reset_to(Vector3(sp.x, terrain.height_at(sp.x, sp.y) + 0.8, sp.y), deg_to_rad(Main.PISTAS.cl01.yaw))
		car.test_input = {"thr": 0.0, "brk": 0.0, "steer": 0.0, "lean": 0.0}
	passos += 1
	if passos == 25:
		pos0 = car.global_position
	if passos < 150:          # 3 s
		return false
	var n := 0
	for w in car.wheels:
		if w.hit:
			n += 1
	var anda: float = Vector2(car.global_position.x - pos0.x, car.global_position.z - pos0.z).length()
	print("  ATV_10 na largada: %d rodas no chão, %.3f m/s, andou %.1f cm de 0.5 a 3 s" % [n, car.linear_velocity.length(), anda * 100.0])
	if n != 4:
		_falha("ATV parado na largada sem as 4 rodas no chão")
	if car.linear_velocity.length() > 0.05 or anda > 0.05:
		_falha("ATV parado na largada se mexendo")
	if objetos:
		# os soltos ficam parados (congelados) no lugar do evento até alguém
		# encostar (o Matheus: nos morros eles escorregavam, caíam e voltavam)
		var soltos := 0
		var longe := 0.0
		for b in objetos.blocos:
			var rb: RigidBody3D = b.corpo
			soltos += 0 if rb.freeze else 1
			longe = maxf(longe, rb.global_position.distance_to((b.xf0 as Transform3D).origin))
		print("  blocos depois de 3 s: %d soltos de %d, o mais longe do lugar a %.3f m" % [soltos, objetos.blocos.size(), longe])
		if soltos > 0 or longe > 0.001:
			_falha("bloco se mexeu sozinho")
	print("teste_cl01: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	return true
