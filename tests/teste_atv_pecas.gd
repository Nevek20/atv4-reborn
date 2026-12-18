extends SceneTree
## Peças da oficina do ATV (dez/2026, coisas escondidas): o catálogo do jogo
## (componentes.xml, seção ATV) tem para-choque (Bumper 01..08 = ACMOD e
## DGMOD 01..04), barra de luz (Lightrig 01..03), nerf bar (NERFBAR 01..08)
## e 8 escapes (Exhaust_Level0..Prototype -> Exhaust_ATV_01..08), todos no
## ponto Body (cCompPlace_Body = identidade). Até dez/2026 o gerar_buggies
## procurava a classe "AtV" no catálogo (a tag é ATV) e nada disso saía.
## Confere:
##  1) catálogo e rótulos (o nome do jogo), de fábrica: nerf bar 01, sem
##     para-choque e sem barra, escape Level0 (Prowler: Level3a);
##  2) pecas.json dos 10 ATVs: 8 para-choques, 3 barras, 8 escapes e 8 nerf
##     bars, pontos "Body"; os buggies e trucks sem escape e nerf bar;
##  3) Hawk montado com para-choque 6, barra 2, nerf bar 5 e escape Level3a:
##     cada peça é o modelo escolhido, na origem do modelo; o para-choque na
##     frente da carroceria; a boca do escape (fumaça) segue o escape novo;
##     só visuais (para-choque, barra, nerf bar) não mexem na física; as
##     lâmpadas da barra acendem no farol (H) com as da carenagem;
##  4) oficina (aba Upgrade): o Hawk tem as linhas Para-choque, Barra de luz
##     e Nerf bar; o Renegade não tem Nerf bar.
## Uso: godot --headless --path . -s res://tests/teste_atv_pecas.gd
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const PECAS := preload("res://carro/dados/pecas.gd")
const VD := preload("res://carro/dados/vehicle_data.gd")

const ESC := {"Bumper": "BUMPER_ATV_DGMOD_02", "Lighting": "LIGHTRIG_ATV_02",
	"Nerfbar": "NERFBAR_ATV_NEW_05", "Exhaust": "Exhaust_Level3a"}

var falhas := 0
var etapa := 0
var fab = null
var com = null
var main = null


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _veiculo(id: String) -> Dictionary:
	for x in Main.frota_jogo():
		if x.id == id:
			return x
	return {}


func _novo(id: String, esc: Dictionary, x: float):
	var c = Car.new()
	Main.configurar(c, _veiculo(id))
	c.pecas_escolhidas = esc
	root.add_child(c)
	c.reset_to(Vector3(x, 50.0, 0.0), 0.0)
	return c


func _initialize() -> void:
	# 1) catálogo
	var op: Dictionary = PECAS.opcoes("ATV")
	var n := {}
	for s in ["Bumper", "Lighting", "Nerfbar", "Exhaust"]:
		n[s] = (op.slots.get(s, []) as Array).size()
	print("catálogo ATV: %s" % n)
	if n.Bumper != 9 or n.Lighting != 4 or n.Nerfbar != 8 or n.Exhaust != 8:
		_falha("catálogo do ATV: esperado Bumper 9, Lighting 4, Nerfbar 8, Exhaust 8")
	var rot := {"BUMPER_ATV_ACMOD_01": "Para-choque 1", "BUMPER_ATV_DGMOD_02": "Para-choque 6",
		"LIGHTRIG_ATV_03": "Barra 3", "NERFBAR_ATV_NEW_05": "Nerf bar 5", "NOT_INSTALLED": "Nenhum"}
	for k in rot:
		if PECAS.rotulo(k) != rot[k]:
			_falha("rótulo de %s: %s (esperado %s)" % [k, PECAS.rotulo(k), rot[k]])
	var f: Dictionary = PECAS.fabrica("ATV_04").config
	var f10: Dictionary = PECAS.fabrica("ATV_10").config
	print("fábrica Hawk: nerf bar %s, para-choque %s, barra %s, escape %s; Prowler escape %s" % [
		f.get("Nerfbar"), f.get("Bumper"), f.get("Lighting"), f.get("Exhaust"), f10.get("Exhaust")])
	if f.get("Nerfbar") != "NERFBAR_ATV_NEW_01" or f.get("Bumper") != "NOT_INSTALLED" \
			or f.get("Lighting") != "NOT_INSTALLED" or f.get("Exhaust") != "Exhaust_Level0" \
			or f10.get("Exhaust") != "Exhaust_Level3a":
		_falha("DefaultConfig do ATV")
	# 2) pecas.json
	var sem := false
	for v in Main.ATVS:
		var pj = JSON.parse_string(FileAccess.get_file_as_string(String(v.dir).path_join("pecas.json")))
		if typeof(pj) != TYPE_DICTIONARY:
			_falha("%s: sem pecas.json" % v.name)
			sem = true
			continue
		var c := [pj.get("parachoques", {}).size(), pj.get("luzes", {}).size(),
			pj.get("escapes", {}).size(), pj.get("nerfbars", {}).size()]
		if c != [8, 3, 8, 8] or pj.get("ponto_parachoque") != "Body" or pj.get("ponto_luzes") != "Body":
			_falha("%s: para-choques/barras/escapes/nerf bars %s, pontos %s %s" % [v.name, c,
				pj.get("ponto_parachoque"), pj.get("ponto_luzes")])
			sem = true
		for lista in ["parachoques", "luzes", "escapes", "nerfbars"]:
			for k in pj.get(lista, {}):
				var p := String(v.dir).path_join(pj[lista][k]).simplify_path()
				if not ResourceLoader.exists(p):
					_falha("%s: falta %s" % [v.name, p])
					sem = true
	if sem:
		print("  sem as peças: rode o tools/gerar_buggies.py --classe atv")
	for v in [Main.frota()[9], Main.frota()[12]]:
		var pj = JSON.parse_string(FileAccess.get_file_as_string(String(v.dir).path_join("pecas.json")))
		if typeof(pj) == TYPE_DICTIONARY and (not pj.get("escapes", {}).is_empty() or not pj.get("nerfbars", {}).is_empty()):
			_falha("%s com escape/nerf bar trocável" % v.name)
	print("pecas.json: %d ATVs conferidos" % Main.ATVS.size())
	# 3) montado
	fab = _novo("ATV_04", {}, 0.0)
	com = _novo("ATV_04", ESC, 30.0)


func _process(_dt: float) -> bool:
	etapa += 1
	match etapa:
		2:
			_montado()
			main = load("res://main.tscn").instantiate()
			root.add_child(main)
		8:
			var i := Main.frota_jogo().map(func(x): return x.id).find("ATV_04")
			main.car.queue_free()
			main.spawn_vehicle(i, main.spawn_point(), deg_to_rad(main.spawn_yaw()))
		12:
			var l := _linhas()
			print("oficina Hawk: %s" % ", ".join(l))
			for s in ["Bumper", "Lighting", "Nerfbar", "Exhaust"]:
				if not l.has(s):
					_falha("oficina do Hawk sem a linha %s" % s)
			var j := Main.frota_jogo().map(func(x): return x.id).find("BUGGY_10")
			main.car.queue_free()
			main.spawn_vehicle(j, main.spawn_point(), deg_to_rad(main.spawn_yaw()))
		16:
			var l := _linhas()
			print("oficina Renegade: Nerf bar %s" % l.has("Nerfbar"))
			if l.has("Nerfbar"):
				_falha("Renegade com nerf bar")
			print("teste_atv_pecas: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
			return true
	return false


func _linhas() -> Array:
	var of = main.oficina
	of._abrir_upgrade()
	var out: Array = []
	for linha in of._lista_upg.get_children():
		if linha.has_meta("slot") and not linha.is_queued_for_deletion():
			out.append(String(linha.get_meta("slot")))
	return out


func _montado() -> void:
	var pj: Dictionary = com.pecas
	var dir: String = com.asset_dir
	var conf := {"Bumper": [com.parachoque_mi, "parachoques"], "Lighting": [com.luzes_mi, "luzes"],
		"Nerfbar": [com.pecas_corpo.get("Nerfbar"), "nerfbars"], "Exhaust": [com.pecas_corpo.get("Exhaust"), "escapes"]}
	for s in conf:
		var mi: MeshInstance3D = conf[s][0]
		var esperado := dir.path_join(pj.get(conf[s][1], {}).get(ESC[s], "?")).simplify_path()
		var tem: String = String(mi.get_meta("malha_path", "")).simplify_path() if mi else "nenhum"
		print("  %s %s: %s" % [s, PECAS.rotulo(ESC[s]), tem.get_file()])
		if mi == null or tem != esperado:
			_falha("%s: esperado %s" % [s, esperado.get_file()])
		# o escape vai pro nó do motor_treme (treme parado): confere no global
		elif mi.global_position.distance_to(com.model_root.to_global(com.model_offset)) > 0.02:
			_falha("%s fora da origem do modelo (ponto Body)" % s)
	if fab.parachoque_mi != null or fab.luzes_mi != null:
		_falha("de fábrica com para-choque ou barra")
	# para-choque na frente: a frente dele passa da carroceria
	if com.parachoque_mi:
		var a: AABB = com.parachoque_mi.mesh.get_aabb()
		var corpo: AABB = com.body_mi.mesh.get_aabb()
		print("  para-choque: frente %.2f m x carroceria %.2f m" % [a.end.z, corpo.end.z])
		if a.end.z < corpo.end.z - 0.05:
			_falha("para-choque não fica na frente")
	# farol (H): as lâmpadas da barra (light_64) entram junto com as da carenagem
	var n_fab: int = fab.farol.lampadas.size() if fab.farol else 0
	var n_com: int = com.farol.lampadas.size() if com.farol else 0
	var teto: float = com.body_mi.mesh.get_aabb().end.y
	var em_cima: int = com.farol.lampadas.filter(func(l): return l.c.y > teto - 0.5).size() if com.farol else 0
	print("  farol: fábrica %d lâmpadas, com a barra %d (%d no alto da barra)" % [n_fab, n_com, em_cima])
	if n_com <= n_fab or em_cima == 0:
		_falha("as lâmpadas da barra de luz não entraram no farol")
	# boca do escape segue a peça
	var b_fab: Array = fab.boca_escape_peca()
	var b_com: Array = com.boca_escape_peca()
	print("  boca do escape: fábrica %s, Level3a %s" % [b_fab[0] if b_fab else "-", b_com[0] if b_com else "-"])
	if b_com.is_empty() or (b_fab and (b_fab[0] as Vector3).is_equal_approx(b_com[0])):
		_falha("a boca do escape não seguiu o modelo novo")
	# só visuais: a física é a mesma
	var t_fab: Dictionary = VD.factory_tuning(PECAS.VEICULOS, PECAS.UPGRADES, "ATV_04", {})
	var t_vis: Dictionary = VD.factory_tuning(PECAS.VEICULOS, PECAS.UPGRADES, "ATV_04",
		{"Bumper": ESC.Bumper, "Lighting": ESC.Lighting, "Nerfbar": ESC.Nerfbar})
	t_fab.erase("config")                   # a lista de peças muda, a conta não
	t_vis.erase("config")
	print("  física com as visuais = de fábrica: %s" % (t_fab == t_vis))
	if t_fab != t_vis:
		_falha("para-choque, barra ou nerf bar mexeram na física")
	fab.queue_free()
	com.queue_free()
