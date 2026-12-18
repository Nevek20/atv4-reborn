extends SceneTree
## Pinturas resgatadas (dez/2026, ciclo das coisas escondidas do ATV): as
## prontas do jogo que ele não usa (tools/pinturas_resgatadas.py), na oficina
## no lugar da pintura montada. Confere:
##  - quais carros têm: Hawk (ATV_04) SandStorm e WolfTrekker; Fury (a do
##    modo história, P2PStoryMode="TRUE") no Baron e Wildcat (ATV_06 e 08),
##    McKenzies e Viper (BUGGY_08 e 09), Herbst Truggy e TT (TRUCK_07 e 08),
##    RAW e Raider (BIKE_05 e 07); os outros nenhuma;
##  - carregando com a resgatada, a carroceria usa a textura dela (pixel a
##    pixel) e o pintar({}) volta pra montada;
##  - a escolha salva e volta do user://oficina.json;
##  - a lasquinha pega a cor que mais aparece (SandStorm = amarela);
##  - oficina (aba Pintura): a linha só aparece nos que têm, ▶ troca pra
##    resgatada, escolher uma cor volta pra montada. O user://oficina.json
##    do PC volta como estava no fim.
## Uso: godot --headless --path . -s res://tests/teste_resgatadas.gd
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const P := preload("res://carro/visual/pintura.gd")
const Lascas := preload("res://efeitos/lascas.gd")

const ESPERADO := {"ATV_04": ["SandStorm", "WolfTrekker"], "ATV_06": ["Fury"], "ATV_08": ["Fury"],
	"BUGGY_08": ["Fury"], "BUGGY_09": ["Fury"], "TRUCK_07": ["Fury"], "TRUCK_08": ["Fury"],
	"BIKE_05": ["Fury"], "BIKE_07": ["Fury"], "BIKE_BONUS_01": ["Azul 8"], "BIKE_BONUS_02": ["Vermelha 2"]}

static var SALVAS := OS.get_environment("OFICINA_ARQ") if OS.has_environment("OFICINA_ARQ") else "user://oficina.json"   # OFICINA_ARQ: o rodar_tudo usa um só dos testes

var falhas := 0
var etapa := 0
var car = null
var main = null
var _backup = null


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _novo(id: String, cores := {}) -> void:
	var v: Dictionary = {}
	for x in Main.frota_jogo():
		if x.id == id:
			v = x
	car = Car.new()
	Main.configurar(car, v)
	car.cores_pintura = cores
	car.suspension = false
	root.add_child(car)
	car.set_physics_process(false)
	car.set_process(false)


func _process(_dt: float) -> bool:
	match etapa:
		0:
			# quem tem (só lê a pasta: não precisa montar o carro)
			for v in Main.frota_jogo():
				var c = Car.new()
				Main.configurar(c, v)
				var n: Array = c.pinturas_resgatadas().keys()
				n.sort()
				var e: Array = ESPERADO.get(c.chave(), [])
				print("%s %s: %s" % [v.id, v.name, n])
				if n != e:
					_falha("%s: esperado %s" % [v.id, e])
					if not e.is_empty() and n.is_empty():
						print("  sem as pinturas: rode o tools/pinturas_resgatadas.py")
				c.free()
			_novo("ATV_04", {"resgatada": "SandStorm"})
		1:
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(
				car.pinturas_resgatadas().get("SandStorm", "")))
			var t: Texture2D = car._mats_pintura[0].albedo_texture if not car._mats_pintura.is_empty() else null
			var ti: Image = t.get_image() if t else null
			var igual := ti != null and img != null and ti.get_size() == img.get_size()
			if igual:
				ti = ti.duplicate()
				ti.clear_mipmaps()
				ti.convert(img.get_format())
				igual = ti.get_data() == img.get_data()
			print("carroceria com a SandStorm: %s (%d materiais)" % [igual, car._mats_pintura.size()])
			if not igual:
				_falha("textura da carroceria != SandStorm.png")
			var cor: Color = Lascas.cor_base(car)
			print("lasquinha: %s" % cor)
			if not (cor.r > 0.6 and cor.g > 0.6 and cor.b < 0.35):
				_falha("lasquinha da SandStorm não é amarela")
			# de volta pra montada
			car.pintar({})
			var t2: Texture2D = car._mats_pintura[0].albedo_texture
			print("montada de volta: %s" % t2.get_size())
			if Vector2i(t2.get_size()) == img.get_size():
				_falha("pintar({}) não voltou pra montada")
			car.free()
			# salva e volta
			var chave := "TESTE_RESGATADA"
			P.salvar(chave, {"resgatada": "Fury", "base": Color8(10, 20, 30)})
			var s: Dictionary = P.salvas(chave)
			P.salvar(chave, {})
			print("salvas: %s" % s)
			if s.get("resgatada") != "Fury" or s.get("base") != Color8(10, 20, 30):
				_falha("salvar / salvas")
			if not P.salvas(chave).is_empty():
				_falha("não apagou o teste do oficina.json")
			# oficina: o jogo inteiro com o Hawk
			_backup = FileAccess.get_file_as_string(SALVAS) if FileAccess.file_exists(SALVAS) else null
			main = load("res://main.tscn").instantiate()
			root.add_child(main)
		6:
			var i := Main.frota_jogo().map(func(x): return x.id).find("ATV_04")
			main.car.queue_free()
			main.spawn_vehicle(i, main.spawn_point(), deg_to_rad(main.spawn_yaw()))
		10:
			var of = main.oficina
			main.car.pintar({})
			of.abrir()
			var linha: bool = of._linha_resg.visible
			of._passo_resgatada(1)
			var r1 := String(main.car.cores_pintura.get("resgatada", ""))
			var t1: Vector2 = main.car._mats_pintura[0].albedo_texture.get_size()
			var salva := String(P.salvas(main.car.chave()).get("resgatada", ""))
			print("oficina: linha %s, ▶ = %s (%s, salva %s, mostra \"%s\")" % [linha, r1, t1, salva, of._nome_resg.text])
			if not linha or r1 != "SandStorm" or t1 != Vector2(256, 256) or salva != "SandStorm":
				_falha("oficina: ▶ não trocou pra SandStorm")
			of._escolher(0)
			var r2 = main.car.cores_pintura.get("resgatada")
			var t2: Vector2 = main.car._mats_pintura[0].albedo_texture.get_size()
			print("oficina: cor escolhida -> resgatada %s, textura %s" % [r2, t2])
			if r2 != null or t2 == Vector2(256, 256):
				_falha("oficina: escolher cor não voltou pra montada")
			of.abrir()                       # fecha
			# o Renegade não tem: a linha some
			var j := Main.frota_jogo().map(func(x): return x.id).find("BUGGY_10")
			main.car.queue_free()
			main.spawn_vehicle(j, main.spawn_point(), deg_to_rad(main.spawn_yaw()))
		14:
			main.oficina.abrir()
			print("oficina no Renegade: linha %s" % main.oficina._linha_resg.visible)
			if main.oficina._linha_resg.visible:
				_falha("linha da resgatada num carro sem")
			main.oficina.abrir()
			if _backup == null:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(SALVAS))
			else:
				var f := FileAccess.open(SALVAS, FileAccess.WRITE)
				f.store_string(_backup)
				f.close()
			print("teste_resgatadas: %s" % ("ok" if falhas == 0 else "FALHA"))
			return true
	etapa += 1
	return false
