extends SceneTree
## Peças da loja das motos (dez/2026, o Matheus pediu): barra de luz
## (LIGHTRIG_MX_01..03) e protetor de mão (HANDGUARD_01..03) no ponto
## Handlebar do BikeCompMap (cCompPlace_Handlebar: giram com o guidão, como
## o HBarCover), protetor de cárter (SKIDPLATE_01..03) no Body. Só visuais.
## A barra de luz da moto não aparecia (o ponto "Handlebar" não está no .pts).
## Confere em 3 motos (2 tempos, 4 tempos e a Phoenix) com a peça N:
##  - as 3 montadas com o modelo do pecas.json; a barra e o protetor de mão
##    nas malhas do guidão do susp_vis, o cárter não (a Phoenix usa o
##    BikeCompMap_A: a barra vai no ponto LIGHTRIG, parada);
##  - protetor de mão com a textura dele (HANDGUARD, não a pintura: o .pfn
##    do 01 e do 02 não tem bloco e o pingu2obj pegava a lista da carenagem
##    de antes, que começa com "white");
##  - cárter embaixo do motor (y < 0.4) e entre as rodas;
##  - virando o guidão (GDScript e C++), o protetor e a barra ficam com a
##    transformação da malha do guidão; o cárter não mexe;
##  - farol: as light_64 da barra acendem no H (farol.gd);
##  - de fábrica: nenhuma das 3; oficina (aba Upgrade): as 3 linhas na moto.
## Uso: godot --headless --path . -s res://tests/teste_moto_pecas.gd
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const PECAS := preload("res://carro/dados/pecas.gd")

const MOTOS := [["BIKE_01", 1], ["BIKE_07", 2], ["BIKE_08", 3]]
const CPP := preload("res://carro/camadas/carro_base.gd")

var i := -1
var car = null
var fab = null
var falhas := 0


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _novo(id: String, esc: Dictionary):
	var v := {}
	for x in Main.frota_jogo():
		if x.id == id:
			v = x
	var c = Car.new()
	Main.configurar(c, v)
	c.pecas_escolhidas = esc
	root.add_child(c)
	c.set_physics_process(false)
	c.set_process(false)
	return c


func _process(_dt: float) -> bool:
	if car != null:
		_conferir()
		car.free()
		fab.free()
		car = null
	i += 1
	if i >= MOTOS.size():
		print("teste_moto_pecas: %s" % ("ok" if falhas == 0 else "FALHA"))
		quit(1 if falhas else 0)
		return true
	var n: int = MOTOS[i][1]
	car = _novo(MOTOS[i][0], {"HandGuard": "HANDGUARD_%02d" % n, "SkidPlate": "SKIDPLATE_%02d" % n,
		"Lighting": "LIGHTRIG_MX_%02d" % n})
	fab = _novo(MOTOS[i][0], {})
	return false


func _conferir() -> void:
	var id: String = MOTOS[i][0]
	var n: int = MOTOS[i][1]
	print("%s com as peças %d" % [id, n])
	var pj: Dictionary = car.pecas
	# a Phoenix usa o BikeCompMap_A: a barra no ponto LIGHTRIG (parada)
	var conf := {"HandGuard": ["protetores_mao", "HANDGUARD_%02d" % n, true],
		"SkidPlate": ["protetores_carter", "SKIDPLATE_%02d" % n, false],
		"Lighting": ["luzes", "LIGHTRIG_MX_%02d" % n, pj.get("ponto_luzes") == "Handlebar"]}
	var gd: Dictionary = car.susp_vis.truck.get("Handlebar", {}) if car.susp_vis else {}
	if gd.is_empty():
		_falha("sem o guidão no susp_vis")
		return
	for s in conf:
		var mi: MeshInstance3D = car.acessorios.get(s)
		var esperado: String = car.asset_dir.path_join(pj.get(conf[s][0], {}).get(conf[s][1], "?")).simplify_path()
		var tem := String(mi.get_meta("malha_path", "")).simplify_path() if mi else "nenhum"
		var no_guidao: bool = mi != null and mi in gd.mis
		print("  %s %s: %s, no guidão %s" % [s, PECAS.rotulo(conf[s][1]), tem.get_file(), no_guidao])
		if mi == null or tem != esperado:
			_falha("%s: esperado %s" % [s, esperado.get_file()])
		elif no_guidao != conf[s][2]:
			_falha("%s: no guidão %s (esperado %s)" % [s, no_guidao, conf[s][2]])
	if car.luzes_mi != car.acessorios.get("Lighting"):
		_falha("luzes_mi não é a barra")
	# protetor de mão com a textura dele
	var pm: MeshInstance3D = car.acessorios.get("HandGuard")
	if pm:
		var tx := ""
		for s in pm.mesh.get_surface_count():
			var m := pm.get_active_material(s) as StandardMaterial3D
			if m and m.albedo_texture:
				tx = m.albedo_texture.resource_path.get_file()
		print("  textura do protetor de mão: %s" % tx)
		if not tx.contains("HANDGUARD"):
			_falha("protetor de mão sem a textura HANDGUARD")
	# cárter embaixo do motor e entre as rodas
	var ca: MeshInstance3D = car.acessorios.get("SkidPlate")
	if ca:
		var a: AABB = ca.mesh.get_aabb()
		var zf: float = car.points["WHEEL_FRONT_LEFT"].z
		var zt: float = car.points["WHEEL_REAR_LEFT"].z
		print("  cárter: y %.2f a %.2f, z %.2f a %.2f (rodas %.2f e %.2f)" % [a.position.y, a.end.y, a.position.z, a.end.z, zt, zf])
		if a.end.y > 0.4 or a.position.z < zt or a.end.z > zf:
			_falha("cárter fora do lugar")
	# virando o guidão nos 2 modos: barra e protetor com a malha do guidão
	var antes: Transform3D = ca.transform if ca else Transform3D()
	for cpp in [false, true]:
		CPP.usar_cpp = cpp
		car.susp_vis.liga_cpp()
		if cpp and car.susp_vis._cpp == null:
			continue                  # sem a biblioteca do C++
		car.susp_vis.update(0.35)
		var g: Transform3D = (gd.mi as Node3D).transform
		var pior := 0.0
		for s in ["HandGuard", "Lighting"]:
			var mi: MeshInstance3D = car.acessorios.get(s)
			if mi and conf[s][2]:
				pior = maxf(pior, (mi.transform.origin - g.origin).length() + (mi.transform.basis.x - g.basis.x).length())
		print("  guidão virado (%s): diferença %.7f" % ["C++" if cpp else "GDScript", pior])
		if pior > 1e-5 or g.basis.x.is_equal_approx(Vector3(1, 0, 0)):
			_falha("barra / protetor não acompanham o guidão (%s)" % ("C++" if cpp else "GDScript"))
	CPP.usar_cpp = true
	if ca and not ca.transform.is_equal_approx(antes):
		_falha("o cárter mexeu com o guidão")
	# farol: as lâmpadas da barra
	var nf: int = car.farol.lampadas.size() if car.farol else 0
	var nf0: int = fab.farol.lampadas.size() if fab.farol else 0
	print("  farol: %d lâmpada(s) com a barra, %d de fábrica" % [nf, nf0])
	if nf <= nf0:
		_falha("a barra não acende no H")
	# de fábrica: nada
	if not fab.acessorios.is_empty():
		_falha("de fábrica com acessório: %s" % str(fab.acessorios.keys()))
	for s in ["HandGuard", "SkidPlate", "Lighting"]:
		if not car.tem_acessorio(s):
			_falha("tem_acessorio(%s) falso: a oficina esconde a linha" % s)
