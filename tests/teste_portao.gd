extends SceneTree
## Portão da largada da CL01 (cObjectStartTrap, pista/portao.gd; dez/2026).
## Confere, no main com a CL01 e o ATV_10:
##  - treino livre: o portão no chão (modo 6 do init 0x543058);
##  - na largada da corrida: de pé, espera sorteada [0, 2) (0x543740) e a
##    demora de cada rival = espera + 0.3 +- 0.15 (0x353750);
##  - na contagem os rivais NÃO roncam (o "esperar" com +0x150 > 0); passado
##    1 s da contagem a espera vira a 0x205230 (0x17b760: car.largada_trava)
##    e o jogador acelerando anda, bate no portão e volta (o que o Matheus
##    contou), sem passar dele; virando tudo ele não vira e a direção do
##    piloto fica no centro (0x20ede8 com a 0x5b4), mas o peso dele pro lado
##    (0x20e160) continua e ele inclina; o Go! não solta ninguém (0x17b8f0
##    com portão) e os rivais ficam parados;
##  - a soltura (0x15fa08) vem a espera depois do Go! (+ 1 passo, o 0 -> 1),
##    o relógio do jogador começa ali (0x4d1058) e o portão deita em 0.32 s
##    (a += 4 dt até 1.2, giro = a² x 0.8333: em float32 o 15º passo dá
##    1.1999999 e só o 16º deita);
##  - nenhum rival acelera antes da demora dele;
##  - o portão deitado = o registro 0 da RAM do atv_2rodas (linhas e posição,
##    < 2 mm em pontos a 1 m) e de pé = o do atv_cl01_largada;
##  - batente (0x5433c8): frente do pneu da frente na caixa com o portão de
##    pé -> volta a 6.70417 m/s pra trás, sem giro, uma vez até sair da caixa.
## Sem o terreno ou os objetos da CL01 gerados: ok sem rodar.
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_portao.gd

const Main := preload("res://main.gd")
const Terrain := preload("res://pista/terrain.gd")
const Portao := preload("res://pista/portao.gd")

# registro 0 do GEN_StartTrap na RAM (linhas e posição, mundo do jogo)
const RAM_PE := [Vector3(0.99966, 0.0, -0.02618), Vector3(-0.00137, 0.99864, -0.05219),
	Vector3(0.02614, 0.05221, 0.99829), Vector3(833.56079, 4.0, 2397.29150)]      # atv_cl01_largada 0xf76090
const RAM_DEITADO := [Vector3(0.99966, 0.0, -0.02618), Vector3(0.02387, 0.41052, 0.91154),
	Vector3(0.01075, -0.91185, 0.41038), Vector3(833.55798, 4.06448, 2397.18510)]  # atv_2rodas 0xf74ed0

var main
var c
var p
var fase := 0
var q := 0
var falhas := 0
var t_solta := -1.0
var t_chao := -1.0
var passos_queda := 0
var ronco := 0
var cedo := []
var preso_andou := 0.0
var pos0 := {}
var presa_cedo := 0                      # passos com o 0x205230 antes de 1 s
var solta_tarde := 0                     # passos sem ele depois de 1 s
var avanco_max := 0.0                    # quanto o jogador andou pra frente na contagem
var batidas_go := 0
var rumo_ant = null                      # frente do jogador no passo anterior (com a trava)
var mph_ant := 0.0
var t_trava := 0.0                       # tempo com a trava
var giro_lento := 0.0                    # quanto ele virou (graus) com a trava, devagar
var giro_rapido := 0.0                   # e acima do Speed_for_zero_sideslip
var dir_pil := 0.0                       # maior |direção do piloto| depois de 1 s de trava
var rol_pil := 0.0                       # maior |rolagem do piloto| com a trava


func _initialize() -> void:
	if not FileAccess.file_exists("res://assets/pista/terreno/cl01_height.bin") \
			or not FileAccess.file_exists("res://assets/pista/cl01/modelos.json"):
		print("teste_portao: ok (sem a CL01 gerada: terreno e tools/rx01_objetos.py --pista cl01)")
		quit(0)
		return
	Main.pista_atual = "cl01"
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _falha(m: String) -> void:
	falhas += 1
	print("FALHA: ", m)


## erro (m) do portão (nó da malha do portão) x registro do jogo, em pontos a 1 m
func _erro_ram(reg: Array) -> float:
	var no: Node3D = p.get_node_or_null("Pivo/Portao")
	if no == null:
		return INF
	var e := 0.0
	for k in [Vector3.ZERO, Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)]:
		var jogo: Vector3 = reg[0] * k.x + reg[1] * k.y + reg[2] * k.z + reg[3]
		var nosso: Vector3 = no.global_transform * Vector3(-k.x, k.y, k.z)   # malha espelhada
		e = maxf(e, nosso.distance_to(Terrain.do_jogo(jogo)))
	return e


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
			p = main.objetos.portao if main.objetos else null
			if c == null or p == null:
				_falha("sem corrida (%s) ou sem portão (%s) na CL01" % [c, p])
				fase = 9
				return false
			if p.get_node_or_null("Pivo/Portao") == null:
				_falha("portão sem as partes (rode tools/rx01_objetos.py --pista cl01)")
			print("treino livre: estado %d, giro %.3f rad" % [p.estado, p.giro])
			if p.estado != Portao.NO_CHAO or absf(p.giro - 1.2) > 1e-4:
				_falha("no treino livre o portão fica no chão")
			seed(3)              # a semente da IA (e da espera do portão) sai do global
			c.comecar()
			c.comecar()          # pula a introdução
			p = main.objetos.portao          # o recomeço monta os objetos de novo
			if c.portao != p or p.estado != Portao.ESPERA_GO or p.giro != 0.0:
				_falha("na largada o portão fica de pé esperando o Go!")
			if p.espera < 0.0 or p.espera >= 2.0:
				_falha("espera %.3f fora de [0, 2)" % p.espera)
			for x in c.ia.rivais:
				var d: float = float(x.get("espera", -1.0)) - p.espera
				if x.get("espera", -1.0) < 0.0 or (d < 0.15 - 1e-4 and float(x.espera) > 0.0) or d >= 0.45:
					_falha("demora de %s: %.3f (espera %.3f + 0.3 +- 0.15)" % [x.nome, float(x.get("espera", -1.0)), p.espera])
				pos0[x.nome] = x.car.global_position
				x.espera_t = x.espera            # a ia.gd zera quando passa
			pos0["Você"] = main.car.global_position
			var e := _erro_ram(RAM_PE)
			print("espera do portão %.3f s; demoras dos rivais %s; de pé x RAM %.1f mm" % [
				p.espera, c.ia.rivais.map(func(x): return snappedf(x.espera, 0.001)), e * 1000.0])
			if e > 0.002:
				_falha("portão de pé longe do atv_cl01_largada: %.1f mm" % (e * 1000.0))
			fase = 2
			q = 0
		2:
			# contagem: ninguém ronca; o jogador acelera e vira tudo o tempo todo
			var contando: bool = c.estado == c.CONTANDO
			main.car.test_input = {"thr": 1.0, "brk": 0.0, "steer": 1.0 if contando else 0.0}
			if main.car.largada_trava and contando:
				# o quanto ele vira, separado pela velocidade: devagar só a
				# curvatura (0x6c8) viraria; acima do Speed_for_zero_sideslip o
				# alvo da derrapagem (0x20efa0) usa a direção crua 0x370, que a
				# 0x5b4 não zera (volta do portão a 15 mph: gira um pouco)
				var cr = main.car
				var fh: Vector3 = cr.global_transform.basis.z
				fh = Vector3(fh.x, 0.0, fh.z).normalized()
				var vh: Vector3 = cr.linear_velocity
				var mph: float = Vector2(vh.x, vh.z).length() / cr.MPH_G
				if rumo_ant != null:
					var dg: float = rad_to_deg((rumo_ant as Vector3).angle_to(fh))
					if maxf(mph, mph_ant) <= cr.P.ss_zero:
						giro_lento += dg
					else:
						giro_rapido += dg
				rumo_ant = fh
				mph_ant = mph
				t_trava += dt
				if t_trava > 1.0:
					dir_pil = maxf(dir_pil, absf(cr.piloto_atv.d))
				rol_pil = maxf(rol_pil, absf(cr.piloto_atv.r))
			if c.estado == c.CONTANDO:
				for x in c.ia.rivais:
					if x.car.test_input and float(x.car.test_input.thr) > 0.0:
						ronco += 1
				if c.t_desce <= 0.0:
					var dec: float = c.CONTAGEM - c.t_conta
					if dec < 1.0 - dt and (main.car.largada_trava or not main.car.largada_presa):
						presa_cedo += 1
					if dec > 1.0 + dt and (not main.car.largada_trava or main.car.largada_presa):
						solta_tarde += 1
					var fr: Vector3 = main.car.global_transform.basis.z
					avanco_max = maxf(avanco_max, (main.car.global_position - pos0["Você"]).dot(fr))
				return false
			if c.estado != c.CORRENDO:
				return false
			if batidas_go == 0:
				batidas_go = maxi(p.batidas, -1)
				print("contagem: jogador acelerando andou até %.2f m pra frente (o portão a ~3.4 m), %d batida(s); trava 0x205230 fora da hora: %d / %d passos" % [
					avanco_max, p.batidas, presa_cedo, solta_tarde])
				if p.batidas < 1:
					_falha("o jogador acelerando na contagem não bateu no portão")
				if avanco_max > 3.4:
					_falha("o jogador passou do portão (%.2f m)" % avanco_max)
				if presa_cedo > 0 or solta_tarde > 0:
					_falha("trava 0x205230 fora de 1 s da contagem (%d antes, %d depois sem)" % [presa_cedo, solta_tarde])
				print("virando tudo na trava: virou %.2f° devagar (até %.0f mph) e %.2f° mais rápido; direção do piloto %.4f, rolagem dele %.4f" % [
					giro_lento, main.car.P.ss_zero, giro_rapido, dir_pil, rol_pil])
				# devagar o giro é só das batidas no portão (sem a trava seriam
				# uns 25°): 0.22° com o raio pelo eixo, 0.35° com a roda-esfera
				if giro_lento > 0.5:
					_falha("virou %.2f° devagar na espera do portão (0x20ede8: a 0x5b4 zera a curvatura)" % giro_lento)
				if dir_pil > 1e-3:
					_falha("direção do piloto %.3f na espera do portão (0x3c4 = 0)" % dir_pil)
				if rol_pil < 1e-3:
					_falha("o piloto não inclinou (peso pro lado, 0x20e160)")
			if ronco > 0:
				_falha("rival acelerando na contagem (%d passos): com portão não ronca" % ronco)
			# Go!: o 0x543158 passa pro 1 nesse mesmo passo; solta depois da espera
			if not c.largou:
				if not main.car.largada_trava:
					_falha("jogador sem a trava do portão antes dele cair")
				if c.tempo() != 0.0:
					_falha("relógio do jogador andando antes da soltura")
				# no chão (o carro nasce 1.5 m acima e assenta): do Go! pra frente
				for x in c.ia.rivais:
					if not x.has("pos_go"):
						x.pos_go = x.car.global_position
					var d: Vector3 = x.car.global_position - x.pos_go
					preso_andou = maxf(preso_andou, Vector2(d.x, d.z).length())
				return false
			if t_solta < 0.0:
				t_solta = c.t0
				print("solto em %.3f s depois do Go! (espera %.3f); preso andou %.2f m" % [t_solta, p.espera, preso_andou])
				if t_solta < p.espera or t_solta > p.espera + 2.5 * dt:
					_falha("soltura em %.3f (esperado espera %.3f + 1 a 2 passos)" % [t_solta, p.espera])
				if main.car.largada_presa or main.car.largada_trava or c.ia.rivais.any(
						func(x): return x.car.largada_presa or x.car.largada_trava):
					_falha("alguém ainda preso depois da soltura")
				if preso_andou > 0.05:
					_falha("rival preso andou %.2f m antes da soltura" % preso_andou)
			if p.estado == Portao.CAINDO:
				passos_queda += 1
			if p.estado == Portao.NO_CHAO and t_chao < 0.0:
				t_chao = c.t
				var e := _erro_ram(RAM_DEITADO)
				print("deitou em %.2f s (%d passos de queda), giro %.4f rad; deitado x RAM %.1f mm" % [
					t_chao - t_solta, passos_queda, p.giro, e * 1000.0])
				if passos_queda != 16 or absf(p.giro - 1.2) > 1e-4:
					_falha("queda: %d passos (esperado 16 com o da soltura), giro %.4f" % [passos_queda, p.giro])
				if e > 0.002:
					_falha("portão deitado longe do atv_2rodas: %.1f mm" % (e * 1000.0))
			# rival acelerando antes da demora dele (1 passo de folga: a ordem
			# do teste x ia.gd no passo)
			for x in c.ia.rivais:
				if x.car.test_input and float(x.car.test_input.thr) > 0.0 and c.t < float(x.espera_t) - dt:
					cedo.append(x.nome)
			if c.t > p.espera + 1.5:
				if not cedo.is_empty():
					_falha("rivais acelerando antes da demora: %s" % str(cedo))
				var andaram: int = c.ia.rivais.filter(func(x): return x.car.global_position.distance_to(pos0[x.nome]) > 1.0).size()
				print("1.5 s depois do portão: %d de %d rivais andaram; tempo do jogador %.2f (relógio %.2f)" % [
					andaram, c.ia.rivais.size(), c.tempo(), c.t])
				if andaram < c.ia.rivais.size():
					_falha("rival parado depois do portão")
				if absf(c.tempo() - (c.t - t_solta)) > 1e-4:
					_falha("tempo do jogador não começa na soltura")
				fase = 3
				q = 0
		3:
			_batente()
			fase = 9
		9:
			if c:
				c.parar()
			print("teste_portao: %s" % ("ok" if falhas == 0 else "FALHA"))
			return true
	return false


## o batente do 0x5433c8, direto: portão de pé e o ATV com a frente do pneu
## da frente no meio da caixa
func _batente() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	p.armar(rng)
	var b0: int = p.batidas
	var car = main.car
	var xc: Transform3D = car.global_transform
	var frente: Vector3 = xc.basis.z.normalized()
	var w: Dictionary = car.wheels[0]
	var ponta: Vector3 = xc * Vector3(w.px, w.y0 + w.x, w.pz) + frente * float(w.r)
	var fora: Vector3 = car.global_position
	car.global_position = fora + p._xf.origin - ponta
	p.batente([car])
	var v: Vector3 = car.linear_velocity
	print("batente: %d batida(s), v %.3f m/s, v . frente %.3f, giro %.3f" % [
		p.batidas - b0, v.length(), v.dot(frente), car.angular_velocity.length()])
	if p.batidas - b0 != 1 or absf(v.dot(frente) + Portao.QUICA) > 1e-3 or car.angular_velocity.length() > 1e-6:
		_falha("batente: esperado 1 batida a -6.704 m/s sem giro")
	p.batente([car])
	if p.batidas - b0 != 1:
		_falha("bateu de novo sem sair da caixa")
	car.global_position = fora
	p.batente([car])
	car.global_position = fora + p._xf.origin - ponta
	p.batente([car])
	if p.batidas - b0 != 2:
		_falha("saiu e voltou pra caixa: esperado 2 batidas (%d)" % (p.batidas - b0))
	p.baixar()
	car.global_position = fora + p._xf.origin - ponta
	p.batente([car])
	if p.batidas - b0 != 2:
		_falha("portão no chão (estado 3) ainda bate")
	car.global_position = fora
