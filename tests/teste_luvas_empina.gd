extends SceneTree
## Luvas na câmera do guidão empinando muito (NOSSO, luvas_guidao; o Matheus
## dez/2026: "empinando muito no ATV e nas motos as mãos somem"): com a câmera
## olhando pra baixo (guidao_olha) a borda do corte do braço entrava na tela
## e as luvas sumiam (moto a 67°, ATV a 50°, com o cotovelo a 55° pro lado da
## câmera). Agora o lado abre junto com o olhar (car.COTOVELO_OLHA).
## Confere em motos e ATVs: acelerando e puxando o bico até cair ou 4 s, as
## luvas aparecem o tempo todo e o bico passa de 45°.
## Uso: godot --headless --path . -s res://tests/teste_luvas_empina.gd

var main
var f := 0
var k := 0
var veiculos: Array = OS.get_environment("VEICULOS").split(",", false) if OS.has_environment("VEICULOS") \
	else ["Racoon 125", "RAW 450", "Guv'nor 650", "Cyclone 250", "Nomad 250", "Hawk 350", "Samurai 650"]
var falhas := 0
var t0 := 0
var bico_max := 0.0
var sumiu := 0
var motivo := ""


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _idx(nome: String) -> int:
	var lista: Array = main.frota_jogo()
	for i in lista.size():
		if lista[i].name == nome:
			return i
	return -1


func _process(_dt: float) -> bool:
	f += 1
	if f < 3:
		return false
	if k >= veiculos.size():
		print("teste_luvas_empina: %s" % ("ok" if falhas == 0 else "FALHA"))
		return true
	var c = main.car
	if t0 == 0:
		var i := _idx(veiculos[k])
		if i < 0:
			print("FALHA: sem %s na frota" % veiculos[k])
			falhas += 1
			k += 1
			return false
		c.queue_free()
		main.spawn_vehicle(i, main.spawn_point(), deg_to_rad(main.spawn_yaw()))
		main.cam_mode = 2
		t0 = f
		bico_max = 0.0
		sumiu = 0
		return false
	var t := f - t0
	if t == 60:
		c.test_input = {"thr": 1.0, "brk": 0.0, "steer": 0.0, "lean": -1.0}
	if t > 60 and t <= 300:
		var a := rad_to_deg(asin(clampf(c.global_transform.basis.z.normalized().dot(c.n_chao), -1.0, 1.0)))
		if c.piloto_fora():
			t = 300          # caiu: solta
		else:
			bico_max = maxf(bico_max, a)
			if main._luvas and main._luvas_some:
				sumiu += 1
				motivo = main._luvas_motivo
	if t == 300 or (t > 60 and t < 300 and c.piloto_fora()):
		c.test_input = {"thr": 0.0, "brk": 0.0, "steer": 0.0, "lean": 0.0}
		t0 = f - 301
		return false
	if t == 360:
		var ok: bool = sumiu == 0 and bico_max > 45.0
		falhas += 0 if ok else 1
		print("%s: bico até %.0f°, luvas sumidas %d quadros%s  %s" % [
			veiculos[k], bico_max, sumiu, (" (" + motivo + ")") if sumiu > 0 else "", "ok" if ok else "FALHA"])
		k += 1
		t0 = 0
	return false
