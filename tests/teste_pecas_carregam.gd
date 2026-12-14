extends SceneTree
## Toda peça do pecas.json de cada veículo (main.frota_jogo()) carrega como
## malha com alguma coisa: o .obj existe e o Godot importou. Sem isso o carro monta sem a
## peça e só sai um aviso no console (a Avenger do Matheus ficou sem a
## carenagem, dez/2026; o car.faltando também aparece no HUD). Rápido: não
## monta os carros.
## Uso: godot --headless --path . -s res://tests/teste_pecas_carregam.gd

const Main := preload("res://main.gd")


func _initialize() -> void:
	var falhas := 0
	var n_pecas := 0
	var n_carros := 0
	for v in Main.frota_jogo():
		var pasta := String(v.dir)
		var arq := pasta.path_join("pecas.json")
		if not FileAccess.file_exists(arq):
			print("  FALHA: %s sem %s (rode o tools/montar_assets.py --so carros)" % [v.name, arq])
			falhas += 1
			continue
		var j = JSON.parse_string(FileAccess.get_file_as_string(arq))
		var pecas: Dictionary = j.get("pecas", {}) if typeof(j) == TYPE_DICTIONARY else {}
		n_carros += 1
		var ruins := []
		for k in pecas:
			var path := pasta.path_join(String(pecas[k])).simplify_path()
			n_pecas += 1
			var m: Mesh = load(path) as Mesh if ResourceLoader.exists(path) else null
			if m == null:
				ruins.append("%s (%s)" % [k, path.get_file()])
			elif m.get_surface_count() == 0:
				ruins.append("%s (%s vazio)" % [k, path.get_file()])
		if not ruins.is_empty():
			falhas += ruins.size()
			print("  FALHA: %s não carregou %s (rode o tools/montar_assets.py --so carros e abra o Godot pra importar)" % [
				v.name, ", ".join(ruins)])
	print("%d peças em %d veículos" % [n_pecas, n_carros])
	print("teste_pecas_carregam: %s" % ("ok" if falhas == 0 else "FALHA"))
	quit(1 if falhas else 0)
