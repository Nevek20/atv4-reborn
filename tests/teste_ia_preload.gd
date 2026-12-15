extends SceneTree
## Rival pedindo o PreLoad (pista/ia_preload.gd = 0x350460):
##  - máquina com um carro de mentira: entra no trecho que termina no link
##    marcado -> 1; a 0.2 s -> 2; a 0.1 s -> 3 (guarda as rodas no chão);
##    pede a carga no 0x6f0 ao chegar (tempo <= dt) ou antes, se parte das
##    rodas sai do chão; no passo seguinte zera e volta ao 0. Sair do trecho
##    no 1 ou 2 cancela. Link sem carga não arma; sem bloco não mexe no +0xc;
##  - dados: 6 links com carga 1.0 na CL01 (as cristas: o link fica mais
##    alto que os vizinhos da rota), nenhum no RX01; o ia.gd põe a carga no
##    nó certo e o comprimento do trecho na linha fica entre o das 2 bordas
##    (no grampo, trecho 61, a de dentro tem 12 m e a de fora 33 m);
##  - corrida na CL01 (45 s): todo rival de ATV pede nas cristas e o PreLoad
##    do carro solta (pl_solta) só ali (o rival não mexe no analógico).
## Sem o terreno da CL01 gerado: só as 2 primeiras partes.
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_ia_preload.gd

const IaPreload := preload("res://pista/ia_preload.gd")
const Main := preload("res://main.gd")
const DT := 1.0 / 50.0
const T_CORRIDA := 45.0


class Falso:
	var grounded := 4
	var wheels := [0, 1, 2, 3]
	var pl_pendente := 0.0


var falhas := 0
var main
var c
var ia
var fase := 0
var q := 0
var pedidos := {}          # rival -> quantas vezes chegou no estado 4
var soltas := {}           # rival -> [nós do fim do trecho quando o carro soltou]
var solta_antes := {}
var est_antes := {}
var marcados := []         # nós da linha com carga


func _falha(m: String) -> void:
	falhas += 1
	print("  FALHA: " + m)


func _initialize() -> void:
	_maquina()
	_dados()
	if not FileAccess.file_exists("res://assets/pista/terreno/cl01_height.bin"):
		print("teste_ia_preload: %s (sem o terreno da CL01: corrida não rodou)" % ("ok" if falhas == 0 else "FALHA"))
		quit(0 if falhas == 0 else 1)
		return
	Main.pista_atual = "cl01"
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _maquina() -> void:
	var m := IaPreload.new()
	var car := Falso.new()
	# trecho que termina no nó 5 com carga 1: arma no 1º passo (recem)
	m.passo(DT, car, 5, false, 1.0, 1.0)
	if m.est != 1 or m.carga != 1.0 or m.recem:
		_falha("não armou no trecho marcado (est %d carga %.2f)" % [m.est, m.carga])
	m.passo(DT, car, 5, false, 1.0, 0.5)
	if m.est != 1:
		_falha("passou do 1 com 0.5 s")
	m.passo(DT, car, 5, false, 1.0, 0.19)
	m.passo(DT, car, 5, false, 1.0, 0.09)
	if m.est != 3 or m.no_chao != 4:
		_falha("não foi pro 3 a 0.1 s (est %d, rodas %d)" % [m.est, m.no_chao])
	m.passo(DT, car, 5, false, 1.0, 0.05)
	if car.pl_pendente != 0.0:
		_falha("pediu antes de chegar com as 4 rodas no chão")
	m.passo(DT, car, 5, false, 1.0, 0.015)
	if car.pl_pendente != 1.0 or m.est != 4:
		_falha("não pediu ao chegar (pendente %.2f est %d)" % [car.pl_pendente, m.est])
	m.passo(DT, car, 6, true, -1.0, 2.0)
	if car.pl_pendente != 0.0 or m.est != 0 or not m.recem:
		_falha("o 4 não zerou o pedido")
	# o +0xc ligado: no próximo trecho com bloco olha mesmo sem mudar, e limpa
	m.passo(DT, car, 6, false, 0.0, 2.0)
	if m.est != 0 or m.recem:
		_falha("link sem carga: est %d recem %s" % [m.est, m.recem])
	# sem mudar de trecho e sem o +0xc não olha
	m.passo(DT, car, 6, false, 1.0, 2.0)
	if m.est != 0:
		_falha("armou sem mudar de trecho")
	# saindo do trecho no 1 cancela
	m.passo(DT, car, 7, true, 1.0, 1.0)
	m.passo(DT, car, 8, true, -1.0, 1.0)
	if m.est != 0 or m.carga != 0.0:
		_falha("sair do trecho no 1 não cancelou")
	# no 3, parte das rodas saindo pede antes de chegar (e continua no 3)
	m.passo(DT, car, 9, true, 0.8, 0.09)
	m.passo(DT, car, 9, false, 0.8, 0.08)
	m.passo(DT, car, 9, false, 0.8, 0.07)
	car.grounded = 2
	m.passo(DT, car, 9, false, 0.8, 0.06)
	if not is_equal_approx(car.pl_pendente, 0.8) or m.est != 3:
		_falha("rodas saindo no 3 não pediu (pendente %.2f est %d)" % [car.pl_pendente, m.est])
	# todas fora: não pede de novo, mas chegar (mudou de trecho) pede
	car.pl_pendente = 0.0
	car.grounded = 0
	m.passo(DT, car, 9, false, 0.8, 0.05)
	if car.pl_pendente != 0.0:
		_falha("pediu com as 4 rodas no ar")
	m.passo(DT, car, 10, true, -1.0, 3.0)
	if not is_equal_approx(car.pl_pendente, 0.8) or m.est != 4:
		_falha("mudar de trecho no 3 não pediu")
	print("  máquina: ok" if falhas == 0 else "  máquina: FALHA")


func _dados() -> void:
	for p in ["rx01", "cl01"]:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/pistas/%s/corrida.json" % p))
		var com: Array = []
		for k in d.links.size():
			if float(d.links[k].get("preload", 0.0)) > 0.0:
				com.append(k)
		print("  %s: links com carga %s" % [p, com])
		if p == "rx01" and not com.is_empty():
			_falha("RX01 com carga")
		if p == "cl01":
			if com != [8, 20, 22, 45, 58, 64]:
				_falha("CL01: links com carga %s (esperado 8, 20, 22, 45, 58, 64)" % [com])
			# crista: o link mais alto que o de antes e o de depois na rota
			var rota: Array = d.rota
			for k in com:
				var i: int = rota.find(k)
				var y: float = d.links[k].p[1]
				var ya: float = d.links[rota[(i - 1 + rota.size()) % rota.size()]].p[1]
				var yd: float = d.links[rota[(i + 1) % rota.size()]].p[1]
				if not (y > ya and (y > yd or k == 22)):
					_falha("link %d não é crista (y %.1f, antes %.1f, depois %.1f)" % [k, y, ya, yd])


func _physics_process(dt: float) -> bool:
	q += 1
	if main == null or main.car == null:
		return q > 600
	match fase:
		0:
			if q < 20:
				return false
			c = main.corrida
			if c == null:
				_falha("sem corrida na CL01")
				fase = 9
				return false
			# o jogador num ATV (os rivais são da classe dele)
			var ids: Array = main.frota_jogo().map(func(x): return x.id)
			main.spawn_vehicle(ids.find("ATV_10"), main.spawn_point(), deg_to_rad(main.spawn_yaw()))
			fase = 1
			q = 0
		1:
			if q < 10:
				return false
			seed(7)
			c.comecar()
			c.comecar()          # pula a introdução
			ia = c.ia
			for i in ia.pl_carga.size():
				if float(ia.pl_carga[i]) > 0.0:
					marcados.append(i)
			var lk: Array = marcados.map(func(i): return ia._no_link.find_key(i))
			lk.sort()
			print("  nós com carga %s (links %s)" % [marcados, lk])
			if lk != [8, 20, 22, 45, 58, 64]:
				_falha("ia.gd pôs a carga nos links %s" % [lk])
			var fora := []
			for i in ia.pl_lo.size():
				var l0: float = ia._plano(ia.linha[ia.prox(i)] - ia.linha[i]).length()
				var a: float = minf(ia.pl_lo[i], ia.pl_hi[i])
				var b: float = maxf(ia.pl_lo[i], ia.pl_hi[i])
				if a <= 0.0 or l0 < a - 2.0 or l0 > b + 2.0:
					fora.append("%d (linha %.1f, bordas %.1f / %.1f)" % [i, l0, a, b])
			print("  trechos com a linha fora das bordas: %s" % [fora])
			if not fora.is_empty():
				_falha("comprimento do trecho nas bordas: %s" % [fora])
			for x in ia.rivais:
				if x.get("preload") == null:
					_falha("%s sem o objeto do PreLoad" % x.nome)
				pedidos[x.nome] = 0
				soltas[x.nome] = []
				solta_antes[x.nome] = false
				est_antes[x.nome] = 0
			fase = 2
		2:
			if c.estado == c.CONTANDO:
				return false
			for x in ia.rivais:
				if x.get("preload") == null:
					continue
				var e: int = x.preload.est
				if e == 4 and int(est_antes[x.nome]) != 4:
					pedidos[x.nome] += 1
				est_antes[x.nome] = e
				var sol: bool = float(x.car.pl_solta) > 0.0
				if sol and not solta_antes[x.nome]:
					soltas[x.nome].append(ia.prox(int(x.pl_seg)))
				solta_antes[x.nome] = sol
			if c.t > T_CORRIDA:
				var tot_p := 0
				var tot_s := 0
				for x in ia.rivais:
					var nos: Array = soltas[x.nome]
					print("  %-10s %-12s progresso %5.0f m  pedidos %d  soltou %d nos nós %s" % [
						x.nome, x.carro, x.r.prog, pedidos[x.nome], nos.size(), nos])
					tot_p += int(pedidos[x.nome])
					tot_s += nos.size()
					for no in nos:
						# soltou no trecho que termina na crista ou logo depois dela
						var perto: bool = int(no) in marcados or ia.anteriores(int(no)).any(func(a): return a in marcados)
						if not perto:
							_falha("%s soltou longe das cristas (nó %d)" % [x.nome, no])
					if int(pedidos[x.nome]) == 0 and float(x.r.prog) > 200.0:
						_falha("%s andou %.0f m e não pediu nenhuma vez" % [x.nome, x.r.prog])
				print("  total: %d pedidos, %d soltas" % [tot_p, tot_s])
				if tot_s == 0:
					_falha("nenhum rival soltou o PreLoad")
				fase = 9
		9:
			if c:
				c.parar()
			print("teste_ia_preload: %s" % ("ok" if falhas == 0 else "FALHA"))
			return true
	return false
