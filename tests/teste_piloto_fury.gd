extends SceneTree
## Roupa da equipe Fury no piloto (dez/2026, o Matheus escolheu): o modo
## história (0x17cc90) troca o piloto de cada corredor pela rider_fury.
## Pronta do jogo (tools/pinturas_resgatadas.py -> assets/piloto/resgatadas,
## a _ui em 512, o tamanho da montada), na aba Piloto da oficina. Confere:
##  - piloto_pintura.resgatadas() tem a Fury;
##  - carregando com ela (piloto_escolhas.resgatada), o piloto usa a textura
##    dela pixel a pixel, na malha e na da 1ª pessoa; pintar_piloto sem ela
##    volta pra montada;
##  - oficina: a linha Roupa aparece, ▶ troca pra Fury e salva, mudar o
##    número mantém, escolher uma cor volta pra montada. O user://oficina.json
##    do PC volta como estava no fim.
## Uso: godot --headless --path . -s res://tests/teste_piloto_fury.gd
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const PP := preload("res://carro/piloto/piloto_pintura.gd")
static var SALVAS := OS.get_environment("OFICINA_ARQ") if OS.has_environment("OFICINA_ARQ") else "user://oficina.json"   # OFICINA_ARQ: o rodar_tudo usa um só dos testes

var falhas := 0
var etapa := 0
var car = null
var main = null
var _backup = null
var fury: Image = null


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


## a textura de agora do piloto (malha e 1ª pessoa) == a Fury?
func _e_fury(c) -> Array:
	var out := []
	for mi in [c.piloto.malha, c.piloto.malha_fp]:
		if mi == null or mi.mesh == null:
			continue
		var t: Texture2D = (mi.mesh.surface_get_material(0) as StandardMaterial3D).albedo_texture
		var ti: Image = t.get_image() if t else null
		var igual := ti != null and ti.get_size() == fury.get_size()
		if igual:
			ti = ti.duplicate()
			ti.clear_mipmaps()
			ti.convert(fury.get_format())
			igual = ti.get_data() == fury.get_data()
		out.append(igual)
	return out


func _process(_dt: float) -> bool:
	match etapa:
		0:
			var r: Dictionary = PP.resgatadas()
			print("roupas prontas: %s" % str(r.keys()))
			if not r.has("Fury"):
				print("teste_piloto_fury: FALHA (sem a Fury: rode o tools/pinturas_resgatadas.py)")
				quit(1)
				return true
			fury = Image.load_from_file(ProjectSettings.globalize_path(r.Fury))
			fury.convert(Image.FORMAT_RGBA8)
			var v := {}
			for x in Main.frota_jogo():
				if x.id == "BIKE_07":
					v = x
			car = Car.new()
			Main.configurar(car, v)
			car.piloto_escolhas = {"resgatada": "Fury"}
			car.suspension = false
			root.add_child(car)
			car.set_physics_process(false)
			car.set_process(false)
		1:
			var e := _e_fury(car)
			print("carregando com a Fury: %s" % str(e))
			if e.is_empty() or e.has(false):
				_falha("o piloto não usa a Fury.png")
			car.pintar_piloto({})
			var e2 := _e_fury(car)
			print("pintar_piloto({}): %s" % str(e2))
			if e2.is_empty() or e2.has(true):
				_falha("não voltou pra montada")
			car.free()
			car = null
			_backup = FileAccess.get_file_as_string(SALVAS) if FileAccess.file_exists(SALVAS) else null
			main = load("res://main.tscn").instantiate()
			root.add_child(main)
		8:
			var of = main.oficina
			of.abrir()
			main.car.pintar_piloto({})
			of._mostrar_piloto()
			var linha: bool = of._linha_roupa.visible
			of._passo_roupa(1)
			var r1 := String(main.car.piloto_escolhas.get("resgatada", ""))
			var salva := String(PP.salvas().get("resgatada", ""))
			var e := _e_fury(main.car)
			print("oficina: linha %s, ▶ = %s (salva %s, textura Fury %s, mostra \"%s\")" % [linha, r1, salva, str(e),
				of._nome_roupa.text])
			if not linha or r1 != "Fury" or salva != "Fury" or e.has(false):
				_falha("oficina: ▶ não trocou pra Fury")
			of._passo_extra("numero", 1)
			var r2 := String(main.car.piloto_escolhas.get("resgatada", ""))
			print("oficina: número trocado -> roupa %s" % r2)
			if r2 != "Fury" or _e_fury(main.car).has(false):
				_falha("oficina: mudar o número tirou a Fury")
			of._cor_piloto(0)
			var r3 = main.car.piloto_escolhas.get("resgatada")
			print("oficina: cor escolhida -> roupa %s, textura Fury %s" % [r3, str(_e_fury(main.car))])
			if r3 != null or _e_fury(main.car).has(true):
				_falha("oficina: escolher cor não voltou pra montada")
			of.abrir()                       # fecha
		10:
			# o oficina.json do PC como estava
			if _backup == null:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(SALVAS))
			else:
				var f := FileAccess.open(SALVAS, FileAccess.WRITE)
				f.store_string(_backup)
				f.close()
			main.free()
			print("teste_piloto_fury: %s" % ("ok" if falhas == 0 else "FALHA"))
			quit(1 if falhas else 0)
			return true
	etapa += 1
	return false
