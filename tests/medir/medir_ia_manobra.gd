extends SceneTree
## Medição: rivais de ATV na corrida da CL01 (supercross, os pulos são
## relevo) com a manobra da IA (pista/ia_manobra.gd = 0x350858). Lista cada
## pulo que passou do portão (> 2 m, subindo > 10 mph) com o tempo no ar
## previsto (0x350ee8) e o de verdade, e por rival: manobras feitas, quedas
## por motivo (3 = pousou no meio da manobra) e o Score.
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/medir/medir_ia_manobra.gd [-- segundos]

const Main := preload("res://main.gd")
var main
var c
var ia
var fase := 0
var q := 0
var dur := 120.0
var eu := {}
var feitas := {}        # nome -> manobras começadas
var nomes := {}         # nome -> [nomes das manobras]
var quedas := {}        # nome -> {motivo: n}
var pulos := 0
var voo_max := 0.0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		dur = float(a[0])
	Main.pista_atual = "cl01"
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _caiu(m: int, nome: String) -> void:
	var d: Dictionary = quedas.get(nome, {})
	d[m] = int(d.get(m, 0)) + 1
	quedas[nome] = d


func _physics_process(dt: float) -> bool:
	q += 1
	if main == null or main.car == null:
		return q > 600
	match fase:
		0:
			if q < 20:
				return false
			var ids: Array = main.frota_jogo().map(func(x): return x.id)
			main.spawn_vehicle(ids.find("ATV_10"), main.spawn_point(), deg_to_rad(main.spawn_yaw()))
			fase = 1
			q = 0
		1:
			if q < 10:
				return false
			c = main.corrida
			seed(7)
			c.comecar()
			c.comecar()
			ia = c.ia
			eu = {"nome": "Você", "car": main.car, "r": ia.jogador, "desvio": 0.0,
				"desvio0": 0.0, "prog0": ia.jogador.prog, "skill": 1.0, "preso": 0.0,
				"re": 0.0, "capotado": 0.0, "repostos": 0, "res": 0}
			for x in ia.rivais:
				x.car.caiu.connect(_caiu.bind(x.nome))
				x._m = {"tinha": false, "ar": 0.0, "portao": -1.0, "prev": 0.0}
			fase = 2
		2:
			if c.estado == c.CONTANDO:
				return false
			eu.r = ia.jogador
			eu.vigia = ia.vigia_jogador
			ia._dirigir(eu, main.car, dt)
			for x in ia.rivais:
				_olha(x, dt)
			if c.t > dur:
				_fim()
				quit(0)
				return true
	return false


func _olha(x: Dictionary, dt: float) -> void:
	var s: Dictionary = x._m
	var m = x.car.manobras
	var tem: bool = m != null and m.tr != null
	if tem and not s.tinha:
		feitas[x.nome] = int(feitas.get(x.nome, 0)) + 1
		var l: Array = nomes.get(x.nome, [])
		l.append(m.tr.nome)
		nomes[x.nome] = l
	s.tinha = tem
	var mn = x.get("manobra")
	if int(x.car.grounded) == 0:
		s.ar += dt
		if mn != null and mn.est >= 2 and s.portao < 0.0:
			s.portao = s.ar
			s.prev = mn.t_ar
	else:
		voo_max = maxf(voo_max, s.ar)
		if s.portao >= 0.0:
			pulos += 1
			print("%5.1f s  %-9s portão aos %.2f s de voo, previsto %.2f s (precisa >= %.3f), voou %.2f s" % [
				c.t, x.nome, s.portao, s.prev, mn.t_min, s.ar])
		s.ar = 0.0
		s.portao = -1.0


func _fim() -> void:
	var tot := 0
	for x in ia.rivais:
		var tr = x.truques
		tot += int(feitas.get(x.nome, 0))
		print("%-10s %-8s manobras %2d  quedas %s  Score %6d  voltas %d  %s" % [x.nome, x.car.vehicle_id,
			int(feitas.get(x.nome, 0)), str(quedas.get(x.nome, {})), int(tr.total) + int(tr.combo),
			int(x.vigia.voltas_corrida), str(nomes.get(x.nome, []).slice(0, 6))])
	print("em %.0f s: %d pulos passaram do portão (voo mais longo %.2f s), %d manobras dos 7 rivais" % [
		c.t, pulos, voo_max, tot])
