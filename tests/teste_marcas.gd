extends SceneTree
## Marcas de pneu (pista/marcas.gd = 0x224c38 / 0x3aca50):
##  - fita: ponto novo só a 0.5 m do penúltimo (o último anda junto), 8
##    pontos e emenda na próxima, coluna trocada abre outra com alfa 0 no 1º;
##    128 fitas no anel (a 129ª recicla a 1ª);
##  - tipos: Medium marca só derrapando (|v| 10..20 mph, derrapagem 0.2..0.5),
##    Heavy marca andando reto; freio cru a mais de 5 mph marca;
##  - Renegade no RX01: reto e devagar não marca; acelerando com o volante no
##    batente (derrapa) marca; parado depois, nada novo;
##  - só as rodas de trás marcam (0x1f1ef0 pula as rodas 0 e 2, as da frente);
##  - desenho do jogo: a textura é a GEN_SkidMarks (cinza 127, alfa até 0.70;
##    a da pista o 0x3ad048 ignora) e o blend é de subtração (ALPHA 0x42).
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_marcas.gd

const Marcas := preload("res://pista/marcas.gd")
var falhas := 0
var main
var q := 0
var fase := 0
var p0 := 0
var tras_marcou := false


func _falha(m: String) -> void:
	falhas += 1
	print("  FALHA: " + m)


func _initialize() -> void:
	_unidade()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


## textura e blend do jogo (0x3ad048 / 0x3ad730)
func _desenho() -> void:
	var mat: ShaderMaterial = main.marcas.material_override
	if not (mat.shader.code.contains("fundo - t.rgb * a") and mat.shader.code.contains("hint_screen_texture")):
		_falha("o blend tem que ser a subtração do jogo em gama (ALPHA 0x42 = Cd - Cs x As na cor da tela)")
	var img := Image.load_from_file(ProjectSettings.globalize_path(Marcas.TEXTURA))
	var soma := Color(0, 0, 0, 0)
	var amax := 0.0
	var n := 0
	for y in range(0, img.get_height(), 4):
		for x in range(0, img.get_width(), 4):
			var c := img.get_pixel(x, y)
			if c.a > 0.0:
				soma += Color(c.r, c.g, c.b, 0) * c.a
				n += 1
				amax = maxf(amax, c.a)
	var a_tot := 0.0
	for y in range(0, img.get_height(), 4):
		for x in range(0, img.get_width(), 4):
			a_tot += img.get_pixel(x, y).a
	var cinza := soma.r / maxf(a_tot, 1e-6)
	print("  textura: cinza %.3f (127/255 = 0.498), alfa máximo %.2f" % [cinza, amax])
	if absf(cinza - 127.0 / 255.0) > 0.01 or absf(amax - 178.0 / 255.0) > 0.01:
		_falha("a textura não é a GEN_SkidMarks do jogo")


func _unidade() -> void:
	var m := Marcas.new()
	for i in Marcas.FITAS:
		m.fitas.append(Marcas._fita_vazia())
	var k := -1
	var n := Vector3.UP
	# 3 m em passos de 0.1 m: 2 primeiros gravam, depois 1 a cada 0.5 m
	for i in 31:
		k = m._somar(k, Vector3(0, 0, i * 0.1), n, 1.0, 0.3, 0)
	var pts: Array = m.fitas[k].pts
	print("  3 m em passos de 10 cm: %d pontos, v do último %.2f" % [pts.size(), pts[-1].v])
	if pts.size() < 6 or pts.size() > 8:
		_falha("pontos numa reta de 3 m: %d (esperado ~7)" % pts.size())
	# passa de 8: emenda noutra fita
	var k0 := k
	for i in 31:
		k = m._somar(k, Vector3(0, 0, 3.1 + i * 0.1), n, 1.0, 0.3, 0)
	if k == k0:
		_falha("fita cheia não abriu outra")
	elif not (m.fitas[k].pts[0].p as Vector3).is_equal_approx(m.fitas[k0].pts[-1].p):
		_falha("fita nova não emendou no último ponto")
	# coluna trocada: outra fita, 1º ponto com alfa 0
	var kc := m._somar(k, Vector3(0, 0, 6.5), n, 1.0, 0.3, 2)
	if kc == k or float(m.fitas[kc].pts[0].a) != 0.0:
		_falha("coluna trocada: fita %d (era %d), alfa do 1º %.1f" % [kc, k, m.fitas[kc].pts[0].a])
	# anel: 128 fitas e a 129ª volta pra 1ª
	var m2 := Marcas.new()
	for i in Marcas.FITAS:
		m2.fitas.append(Marcas._fita_vazia())
	var primeira := m2._nova(-1, 0)
	for i in Marcas.FITAS - 1:
		m2._nova(-1, 0)
	if m2._nova(-1, 0) != primeira:
		_falha("a fita 129 não reciclou a 1ª")
	# rampas dos tipos
	var med: Array = Marcas.TIPOS[0]
	var pesado: Array = Marcas.TIPOS[1]
	var reto := Marcas._rampa(15.0, med[0], med[1]) * Marcas._rampa(0.0, med[2], med[3])
	var derr := Marcas._rampa(15.0, med[0], med[1]) * Marcas._rampa(0.5, med[2], med[3])
	var lama := Marcas._rampa(15.0, pesado[0], pesado[1]) * Marcas._rampa(0.0, pesado[2], pesado[3])
	print("  força a 15 m/s: Medium reto %.2f, Medium derrapando %.2f, Heavy reto %.2f" % [reto, derr, lama])
	if reto != 0.0 or derr < 0.99 or lama < 0.8:
		_falha("rampas dos tipos")
	m.free()
	m2.free()
	print("  unidade: %s" % ("ok" if falhas == 0 else "FALHA"))


func _physics_process(_dt: float) -> bool:
	q += 1
	if main == null or main.car == null:
		return q > 600
	var car = main.car
	match fase:
		0:
			if q < 20:
				return false
			if main.marcas == null:
				print("teste_marcas: ok (sem assets/efeitos/marcas_pneu.png: rode tools/fx_jogo.py; só a unidade)")
				return true
			_desenho()
			fase = 1
			q = 0
		1:
			# reto e devagar: Medium não marca
			car.test_input = {"thr": 0.25, "brk": 0.0, "steer": 0.0}
			if q == 100:
				p0 = main.marcas.pontos()
				print("  reto devagar 2 s: %d pontos (v %.1f m/s)" % [p0, car.linear_velocity.length()])
				if p0 > 0:
					_falha("marcou andando reto e devagar no Medium")
				fase = 2
				q = 0
		2:
			car.test_input = {"thr": 1.0, "brk": 0.0, "steer": 1.0}
			# 0x1f1ef0: só as rodas de trás marcam (a 0 e a 2 do jogo são puladas)
			var hs: Array = main.marcas._por_carro.get(car.get_instance_id(), [])
			for i in hs.size():
				if bool(car.wheels[i].get("front", false)) and int(hs[i]) >= 0:
					_falha("roda da frente %d abriu fita" % i)
				elif not bool(car.wheels[i].get("front", false)) and int(hs[i]) >= 0:
					tras_marcou = true
			if q == 250:
				if not tras_marcou:
					_falha("as rodas de trás não marcaram")
				var n: int = main.marcas.pontos()
				print("  acelerando com o volante no batente 5 s: %d pontos (derrapagem %.2f rad)" % [n, car.sideslip])
				if n <= p0:
					_falha("derrapando não marcou")
				p0 = n
				fase = 3
				q = 0
		3:
			car.test_input = {"thr": 0.0, "brk": 1.0, "steer": 0.0}
			if q == 250:
				var n: int = main.marcas.pontos()
				car.test_input = {"thr": 0.0, "brk": 0.0, "steer": 0.0}
				var parado := n
				for i in 3:
					pass
				print("  freando até parar: %d pontos (v %.1f)" % [n, car.linear_velocity.length()])
				p0 = parado
				fase = 4
				q = 0
		4:
			if q == 100:
				var n: int = main.marcas.pontos()
				print("  parado 2 s: %d pontos (antes %d)" % [n, p0])
				if n != p0:
					_falha("parado continuou marcando")
				print("teste_marcas: %s" % ("ok" if falhas == 0 else "FALHA"))
				return true
	return false
