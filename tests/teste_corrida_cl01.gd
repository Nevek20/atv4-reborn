extends SceneTree
## Corrida na CL01 (etapa 3a, nov/2026): o evento Supercross de ATV com a rota
## em grafo (data/pistas/cl01/corrida.json: anel de 63 links + a reta da largada 37,
## 38 que entra no anel no link 1; pista/ia.gd guarda a reta depois do anel
## com s negativo). O ATV_10 do jogador é pilotado pela mesma IA (como no
## teste_ia). Confere:
##  - a corrida monta na CL01 (2 checkpoints, 5 voltas) com 7 rivais de ATV;
##  - na largada todo mundo está na reta (s < 0, a 1ª volta inteira pela
##    frente: progresso perto de -(mFirstLapLength) desde a linha da volta);
##  - no máximo 1 reposição nos primeiros 15 s (a reta não é "fora da pista";
##    o da ponta do grid abre no modo 0 e sai uma vez: pendente); reposição
##    por queda do piloto não conta (imprime as quedas);
##  - todos fecham a 1ª volta (passam o checkpoint tipo 4: voltas_corrida 1,
##    0x4d1598) e a volta da largada não vira melhor volta;
##  - alguém pega o Holeshot (a caixa da 1ª curva) e ganha os 1000.
## Sem o terreno da CL01 gerado: ok sem rodar.
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_corrida_cl01.gd

const Main := preload("res://main.gd")
var main
var c
var ia
var fase := 0
var q := 0
var falhas := 0
var eu := {}
var repostos_cedo := 0
var quedas_cedo := 0                 # piloto caiu (0x201f30): reposição que não é "fora da pista"
var quedas := 0


func _initialize() -> void:
	if not FileAccess.file_exists("res://assets/pista/terreno/cl01_height.bin"):
		print("teste_corrida_cl01: ok (sem o terreno da CL01 gerado)")
		quit(0)
		return
	Main.pista_atual = "cl01"
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


## piloto caiu (ATV): a reposição vem 2 s depois e não conta como "fora da pista"
func _caiu(_m: int) -> void:
	quedas += 1
	if c and c.t < 15.0:
		quedas_cedo += 1


func _falha(m: String) -> void:
	falhas += 1
	print("FALHA: ", m)


func _physics_process(dt: float) -> bool:
	q += 1
	if main == null or main.car == null:
		return q > 600
	match fase:
		0:
			if q < 20:
				return false
			if main.corrida == null:
				_falha("sem corrida na CL01 (data/pistas/cl01/corrida.json)")
				fase = 9
				return false
			# o jogador num ATV (o Samurai 650 do save state)
			var ids: Array = main.frota_jogo().map(func(x): return x.id)
			main.spawn_vehicle(ids.find("ATV_10"), main.spawn_point(), deg_to_rad(main.spawn_yaw()))
			fase = 1
			q = 0
		1:
			if q < 10:
				return false
			c = main.corrida
			print("checkpoints %d (tipos %s), voltas %d, volta da largada conta: %s" % [
				c.dados.checkpoints.size(), c.dados.checkpoints.map(func(x): return x.tipo), c.voltas, c.volta_largada])
			if c.dados.checkpoints.size() != 2 or c.voltas != 5 or not c.volta_largada:
				_falha("dados da corrida da CL01")
			seed(7)
			c.comecar()
			c.comecar()          # pula a introdução
			ia = c.ia
			if ia == null or ia.rivais.size() != 7:
				_falha("rivais: %d" % (0 if ia == null else ia.rivais.size()))
				fase = 9
				return false
			var nao_atv: Array = ia.rivais.filter(func(x): return not String(x.car.vehicle_id).begins_with("ATV"))
			if not nao_atv.is_empty():
				_falha("rival que não é ATV: %s" % [nao_atv.map(func(x): return x.car.vehicle_id)])
			print("anel %d nós, reta %d nós (s %.1f a 0), comp %.1f m, linha da volta em s %.1f" % [
				ia.n_anel, ia.linha.size() - ia.n_anel, ia.acc[ia.n_anel] if ia.linha.size() > ia.n_anel else 0.0,
				ia.comp, ia.s_linha])
			var progs: Array = ia.rivais.map(func(x): return snappedf(x.r.prog, 0.1))
			print("progresso na largada (desde a linha da volta): %s, jogador %.1f" % [progs, ia.jogador.prog])
			for x in ia.rivais:
				if x.r.prog + ia.s_linha >= 0.0:
					_falha("%s não está na reta da largada (s %.1f)" % [x.nome, x.r.prog + ia.s_linha])
			eu = {"nome": "Você", "car": main.car, "r": ia.jogador, "desvio": 0.0,
				"desvio0": 0.0, "prog0": ia.jogador.prog, "skill": 1.0, "preso": 0.0,
				"re": 0.0, "capotado": 0.0, "repostos": 0, "res": 0}
			for x in ia.rivais:
				x.car.caiu.connect(_caiu)
			main.car.caiu.connect(_caiu)
			fase = 2
			q = 0
		2:
			if c.estado == c.CONTANDO:
				return false
			eu.r = ia.jogador
			eu.vigia = ia.vigia_jogador
			ia._dirigir(eu, main.car, dt)
			if c.t < 15.0:
				repostos_cedo = ia.rivais.reduce(func(a, x): return a + int(x.repostos), 0)
			if q % 1000 == 0:
				print("%5.1f s  %s" % [c.t, ia.rivais.map(func(x): return "%s %.0f" % [x.nome, x.r.prog])])
			var todos: bool = ia.rivais.all(func(x): return int(x.vigia.voltas_corrida) >= 1)
			if todos or c.t > 150.0:
				for x in ia.rivais:
					print("%-10s %-12s voltas %d  progresso %6.0f m  repostos %d  melhor %s" % [
						x.nome, x.carro, int(x.vigia.voltas_corrida), x.r.prog,
						x.repostos, "-" if float(x.melhor) < 0.0 else "%.2f" % x.melhor])
					if int(x.vigia.voltas_corrida) < 1:
						_falha("%s não fechou a 1ª volta em %.0f s" % [x.nome, c.t])
					if int(x.vigia.voltas_corrida) == 1 and float(x.melhor) >= 0.0:
						_falha("%s: a volta da largada virou melhor volta" % x.nome)
				print("repostos nos primeiros 15 s: %d (%d por queda); quedas na corrida %d; jogador volta %d" % [
					repostos_cedo, quedas_cedo, quedas, int(ia.vigia_jogador.voltas_corrida)])
				# Holeshot (0x546d08 / 0x523338): o 1º na caixa da 1ª curva pega
				# +1000 (Prestige do ATV) no combo; os outros só o aviso
				var quem: String = c.holeshot_de
				var tr_q = c.truques if quem == "Você" else null
				for x in ia.rivais:
					if x.nome == quem:
						tr_q = x.truques
				print("holeshot: %s (Score dele %s)" % [quem, "-" if tr_q == null else str(int(tr_q.total) + int(tr_q.combo))])
				if quem == "":
					_falha("ninguém pegou o holeshot")
				elif tr_q == null or int(tr_q.total) + int(tr_q.combo) < 1000:
					_falha("o holeshot não somou os 1000 do ATV")
				# até 1: o da ponta do grid (Coles, a +7.8 m) abre no modo 0 do 0x359730
				# (fração da faixa) olhando o anel, que alarga (link 1 +14, link 0
				# +24 m), sai da borda da reta (+9.3) e é reposto uma vez. Pendente:
				# conferir os alvos da largada com a RAM (re/ia_alvo_ram.py)
				if repostos_cedo - quedas_cedo > 1:
					_falha("rivais repostos na largada: %d (a reta virou fora da pista?)" % (repostos_cedo - quedas_cedo))
				fase = 9
		9:
			if c:
				c.parar()
			print("teste_corrida_cl01: %s" % ("ok" if falhas == 0 else "FALHA"))
			return true
	return false
