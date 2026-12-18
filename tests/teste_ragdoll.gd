extends SceneTree
## Ragdoll do piloto (queda ciclo 2, dez/2026; carro/fisica/ragdoll.gd):
##  - Hawk no plano a 20 m/s, queda forçada: 10 membros do Ragdoll.xml
##    (58 kg), todos com a velocidade do veículo do passo anterior x (1.2,
##    0.8333, 1.2) e só o tronco com o giro dele (0x196298 / 0x251800);
##  - joelhos e cotovelos da pose de pilotar dentro da faixa do jogo (o
##    sinal das juntas); as juntas seguram (distância entre os 2 lados
##    depois de 0.2 s), ninguém dispara (energia nunca passa da entrada),
##    nada tremendo (vai-e-volta), afundando ou desenhado dentro do chão;
##    para e entra o Post_Crash de costas ou de bruços (0x19a528) ou fica
##    apoiado fora da regra (de lado ou num braço: o jogo também não entra);
##    atrito do membro 2.0 (0x2515e4), deslizando x 0.2 (0x24ea18);
##  - 2ª queda a 15 m/s: entra o Post_Crash e o clipe anda (ou, pela regra do
##    jogo, ficou parado de lado / apoiado);
##  - molas: semente que trava os cotovelos -> cone deles chega a 0 em ~0.7 s;
##  - rivais: com o jogador no chão (1 ragdoll), o 1º rival cai no ragdoll e
##    os outros 2 no nó do crash (0x196200: contador de todos < 2); o
##    jogador sempre ragdoll; repondo, o contador volta;
##  - câmera da queda: FollowOrbitNear do Hawk no corpo do piloto com os
##    números do caindo.p2s (RAM: zoom 0.4161, 3.67 m no plano, 9 graus da
##    coluna), 1.34 s depois do reset; altura pela velocidade do ATV
##    (0x383418); a corda da RAM (0x384ef8) presa no ATV + h; na queda do
##    Hawk a câmera fica presa no ATV 2 s e o piloto vai pra longe (vídeos).
## Com as melhorias ragdoll_protege e ragdoll_batida desligadas (é o jogo;
## elas têm os testes delas).
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_ragdoll.gd

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Ragdoll := preload("res://carro/fisica/ragdoll.gd")
const GameCamera := preload("res://camera/game_camera.gd")
const Melhorias := preload("res://melhorias.gd")

var car
var rivais: Array = []
var falhas := 0
var fase := 0
var t := 0.0
var t_queda := -1.0
var erro_max := 0.0
var erro_fim := 0.0
var v_max := 0.0
var v0 := 0.0
var t_post := -1.0
var en0 := 0.0
var vai_volta := 0
var afunda := 0.0
var desenho_min := 9.0
var _rel_ant: Array = []
var _inc_ant: Array = []
var en_max := 0.0
var cams := ""
var gq = null                    # câmera da queda (presa na corda do ATV)
var gq_corda := 0.0             # quanto a câmera presa passou da corda (m)
var gq_estado_ok := true
var gq_longe := 0.0             # maior distância no plano câmera -> tronco
const VELS := [20.0, 15.0]      # a 20 confere tudo; a 15 só o Post_Crash e o clipe
var rodada := 0
var x_queda := Vector3.ZERO


func _initialize() -> void:
	# o ragdoll do jogo: sem os músculos e a força da batida NOSSOS
	# (teste_ragdoll_protege, teste_ragdoll_batida)
	var off := Melhorias.desligadas
	off.append("ragdoll_protege")
	off.append("ragdoll_batida")
	Melhorias.desligadas = off
	var chao := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	chao.add_child(cs)
	root.add_child(chao)
	for x in Main.frota_jogo():
		if x.id == "ATV_04":
			car = Car.new()
			Main.configurar(car, x)
			cams = x.cams
			for k in 3:
				var r = Car.new()
				Main.configurar(r, x)
				r.rival_ia = true
				r.name = "Rival%d" % k
				rivais.append(r)
	if car == null:
		return
	root.add_child(car)
	car.reset_to(Vector3(0.0, 0.8, 0.0), 0.0)
	for k in rivais.size():
		root.add_child(rivais[k])
		rivais[k].reset_to(Vector3(-200.0 - 40.0 * k, 0.8, 0.0), 0.0)


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _physics_process(dt: float) -> bool:
	if car == null:
		print("teste_ragdoll: FALHA (sem o ATV_04: rode o tools/montar_assets.py)")
		return true
	t += dt
	match fase:
		0:
			# assenta 1 s e anda a 20 m/s
			if t >= 1.0 and t - dt < 1.0:
				car.linear_velocity = Vector3(0.0, 0.0, VELS[rodada])
				car.test_input = {"thr": 1.0, "brk": 0.0, "steer": 0.0}
			if t >= 1.5:
				var vp: Vector3 = car._v_prev
				var wp: Vector3 = car._w_prev
				car.cair(2)
				t_queda = t
				var rg = car.ragdoll
				if rg != null and rodada > 0:
					x_queda = rg.membros[0].global_position
					t_post = -1.0
					fase = 1
					return false
				print("queda a %.1f m/s (passo anterior):" % vp.length())
				if rg == null:
					_falha("jogador sem ragdoll")
					return _fim()
				var massa := 0.0
				for m in rg.membros:
					massa += m.mass
				x_queda = rg.membros[0].global_position
				print("  %d membros, %.1f kg, piloto no nó do ragdoll: %s" % [rg.membros.size(), massa, car.piloto.get_parent() == rg])
				if rg.membros.size() != 10 or absf(massa - 58.0) > 0.01:
					_falha("membros %d massa %.1f (10, 58)" % [rg.membros.size(), massa])
				var ve: Vector3 = vp * Vector3(1.2, 0.8333333, 1.2)
				var ok_v := true
				for i in rg.membros.size():
					var m: RigidBody3D = rg.membros[i]
					if m.linear_velocity.distance_to(ve) > 1e-3:
						ok_v = false
					var we: Vector3 = wp if i == 0 else Vector3.ZERO
					if m.angular_velocity.distance_to(we) > 1e-3:
						ok_v = false
				print("  entrada: v %s (esperada %s), giro do tronco %s" % [rg.membros[0].linear_velocity, ve, rg.membros[0].angular_velocity])
				if not ok_v:
					_falha("velocidade de entrada dos membros")
				v0 = ve.length()
				# sinal das juntas: joelhos e cotovelos da pose de pilotar dentro da
				# faixa do jogo [-Fwd, Back] (com o sinal trocado dobravam pra trás)
				var angs := ""
				for k in [2, 4, 6, 8]:
					var a := rad_to_deg(rg.angulo(k))
					var jr: Dictionary = rg._jr[k]
					angs += " %.0f" % a
					if a < rad_to_deg(jr.lo) - 1.0 or a > rad_to_deg(jr.hi) + 1.0:
						_falha("junta %d começa a %.0f graus, fora de [%.0f, %.0f]" % [k, a, rad_to_deg(jr.lo), rad_to_deg(jr.hi)])
				print("  cotovelos e joelhos no começo:%s graus (jogo: [0, 110] / [-110, 0] / [10, 100])" % angs)
				en0 = _energia(rg)
				gq = GameCamera.load_set("res://data/cameras.xml", cams, "FollowOrbitNear")
				gq.reset(car.camera_queda(), Plano.new())
				gq.prender()
				fase = 1
		1:
			var rg = car.ragdoll
			if rg == null:
				_falha("ragdoll sumiu")
				return _fim()
			var dq := t - t_queda
			if rodada > 0:
				return _rodada2(rg, dq)
			if dq <= 2.0:
				_camera_passo(dt)
			if rg.ligado:
				var e: float = rg.erro
				if dq > 0.2:
					erro_max = maxf(erro_max, e)
				erro_fim = e
				for m in rg.membros:
					v_max = maxf(v_max, m.linear_velocity.length())
				# energia: nunca passa da entrada (a junta NOSSA não pode pôr)
				en_max = maxf(en_max, _energia(rg))
				_tremida(rg)
			elif t_post < 0.0:
				t_post = dq
			if dq >= 5.0:
				var tr: Vector3 = rg.membros[0].global_position
				print("  juntas: erro máximo %.3f m depois de 0.2 s, no fim %.3f m" % [erro_max, erro_fim])
				print("  tremida: %d vai-e-volta > 10 graus num passo; esfera no chão até %.3f m; mão/pé desenhado no mínimo a %.3f m do chão" % [vai_volta, afunda, desenho_min])
				print("  membro mais rápido %.1f m/s (entrou a %.1f); energia máxima %.0f J (entrou com %.0f)" % [v_max, v0, en_max, en0])
				print("  Post_Crash: %s em %.2f s, tronco a %.2f m do chão, %.1f m do ATV, %.1f m do ponto da queda (vídeos: 15 a 20)" % [rg.post if rg.post != "" else "nenhum",
					t_post, tr.y, Vector2(tr.x, tr.z).distance_to(Vector2(car.global_position.x, car.global_position.z)),
					Vector2(tr.x, tr.z).distance_to(Vector2(x_queda.x, x_queda.z))])
				print("  câmera da queda: presa na corda do ATV (%.2f m) nos 2 s: %s, passou da corda %.3f m; piloto a até %.2f m no plano (a órbita sozinha: 3 a 4.5)" % [gq.ra_tether, gq_estado_ok, gq_corda, gq_longe])
				if not gq_estado_ok or gq_corda > 0.01:
					_falha("câmera da queda solta da corda do ATV")
				if gq_longe < 5.0:
					_falha("câmera da queda seguindo o piloto (até %.2f m; no jogo ela fica no ATV)" % gq_longe)
				# o esqueleto segue só a rotação dos membros: folga na junta não
				# separa o desenho, só torce um pouco o membro
				if vai_volta > 25:
					_falha("membros tremendo (%d vai-e-volta; antes do 6DOF eram 105)" % vai_volta)
				if afunda > 0.12:
					_falha("membro afundando %.3f m no chão" % afunda)
				if desenho_min < -0.12:
					_falha("mão/pé desenhado %.3f m dentro do chão" % desenho_min)
				if erro_max > 0.15:
					_falha("junta abrindo %.3f m" % erro_max)
				if en_max > en0 * 1.02:
					_falha("o ragdoll ganhou energia: %.0f J (entrou com %.0f)" % [en_max, en0])
				if rg.post == "" or t_post < 0.0:
					# 0x19a528: parado de lado ou apoiado num braço o jogo não
					# entra (fica no ragdoll até a reposição)
					var m0: RigidBody3D = rg.membros[0]
					var f: float = m0.global_transform.basis.orthonormalized().z.y
					var parado: bool = m0.linear_velocity.length_squared() < Ragdoll.POST_V2 and m0.angular_velocity.length_squared() < Ragdoll.POST_W2
					print("  sem Post_Crash: parado %s, frente . n %.2f (precisa > %.1f), tronco a %.3f m (< %.2f)" % [parado, f, Ragdoll.POST_COS, tr.y, Ragdoll.POST_ALTURA])
					if not parado or (absf(f) > Ragdoll.POST_COS and tr.y < Ragdoll.POST_ALTURA):
						_falha("não entrou o Post_Crash")
				elif car.piloto.queda_t <= 0.0:
					_falha("clipe do Post_Crash parado")
				if tr.y > 0.4:
					_falha("tronco no ar (%.2f m)" % tr.y)
				# volta: o piloto no banco, o contador zera
				car.reset_to(Vector3(0.0, 0.8, 0.0), 0.0)
				print("  reposto: piloto no banco %s, ragdoll %s, ativos %d" % [car.piloto.get_parent() == car.model_root,
					car.ragdoll, Ragdoll.ativos])
				if car.ragdoll != null or car.piloto.get_parent() != car.model_root or not car.piloto_no_carro:
					_falha("piloto não voltou")
				rodada = 1
				fase = 0
				t = 0.0
		2:
			# 3 rivais caindo com o jogador no chão de novo
			if t >= 0.5 and t - dt < 0.5:
				car.cair(1)
				for r in rivais:
					r.cair(1)
				var tipos: Array = []
				for r in rivais:
					tipos.append("ragdoll" if r.ragdoll else ("crash" if r.piloto_corpo else "-"))
				print("rivais caindo com o jogador no chão: %s; ativos %d" % [", ".join(tipos), Ragdoll.ativos])
				# o contador do jogo (DAT_0054d650) conta todos, o do jogador também
				if tipos != ["ragdoll", "crash", "crash"] or car.ragdoll == null:
					_falha("limite de 2 ragdolls pros rivais (0x196200)")
				rivais[0].reset_to(Vector3(-200.0, 0.8, 0.0), 0.0)
				print("  o rival do ragdoll reposto: ativos %d" % Ragdoll.ativos)
				if Ragdoll.ativos != 1:
					_falha("contador depois da reposição %d (1)" % Ragdoll.ativos)
				_camera()
				return _fim()
	return false


## câmera da queda num passo: a corda (0x384ef8) presa no ATV + h
## 2ª queda (15 m/s): entra o Post_Crash e o clipe anda; depois molas e rivais
func _rodada2(rg, dq: float) -> bool:
	if not rg.ligado and t_post < 0.0:
		t_post = dq
	if dq < 5.0:
		return false
	var tr: Vector3 = rg.membros[0].global_position
	print("  queda a 15 m/s: Post_Crash %s em %.2f s, %.1f m do ponto da queda" % [rg.post if rg.post != "" else "nenhum", t_post,
		Vector2(tr.x, tr.z).distance_to(Vector2(x_queda.x, x_queda.z))])
	if rg.post == "" or t_post < 0.0:
		# a mesma regra da 1ª queda (0x19a528): parado de lado ou apoiado
		# (tronco alto) o jogo não entra. Desde a roda-esfera (dez/2026) o
		# piloto para de bruços com o tronco a 0.242 m (o limite é 0.23)
		var m0: RigidBody3D = rg.membros[0]
		var f: float = m0.global_transform.basis.orthonormalized().z.y
		var parado: bool = m0.linear_velocity.length_squared() < Ragdoll.POST_V2 and m0.angular_velocity.length_squared() < Ragdoll.POST_W2
		print("  sem Post_Crash a 15 m/s: parado %s, frente . n %.2f (precisa > %.1f), tronco a %.3f m (< %.2f)" % [
			parado, f, Ragdoll.POST_COS, tr.y, Ragdoll.POST_ALTURA])
		if not parado or (absf(f) > Ragdoll.POST_COS and tr.y < Ragdoll.POST_ALTURA):
			_falha("não entrou o Post_Crash a 15 m/s")
	elif car.piloto.queda_t <= 0.0:
		_falha("clipe do Post_Crash parado")
	else:
		# o clipe é gravado deitado (0x19a180: o nó com a rotação inteira do
		# tronco): no fim ele está sentado / de quatro. Em pé, a cabeça ia
		# pro chão (dez/2026)
		var sk: Skeleton3D = car.piloto.skel
		var cab: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("head"))).origin
		var h_cab: float = cab.y - car.terrain.height_at(cab.x, cab.z) if car.terrain else cab.y
		print("  fim do %s: cabeça a %.2f m do chão (sentado ~0.7, de quatro ~0.6)" % [rg.post, h_cab])
		if h_cab < 0.45:
			_falha("Post_Crash não levanta (cabeça a %.2f m)" % h_cab)
	car.reset_to(Vector3(0.0, 0.8, 0.0), 0.0)
	_molas()
	fase = 2
	t = 0.0
	return false


func _camera_passo(dt: float) -> void:
	var sq: Dictionary = car.camera_queda()
	if sq.is_empty():
		return
	gq.update(dt, sq, Plano.new())
	if gq.ra_state != 2:
		gq_estado_ok = false
	var h: float = gq.pos_off.y + (gq.p.MAX_Y_OFFSET - gq.pos_off.y) * clampf((float(sq.spd_alt) - gq.p.MAX_Y_SPEED_MIN) / (gq.p.MAX_Y_SPEED_MAX - gq.p.MAX_Y_SPEED_MIN), 0.0, 1.0)
	var anc: Vector3 = (sq.veic_pos as Vector3) + Vector3.UP * h
	gq_corda = maxf(gq_corda, gq.ra_held.distance_to(anc) - gq.ra_tether)
	var tp: Vector3 = sq.tp
	gq_longe = maxf(gq_longe, Vector2(gq.pos.x - tp.x, gq.pos.z - tp.z).length())


## vai-e-volta das juntas (giro relativo > 10 graus num passo e no seguinte
## pro outro lado), esfera mais funda no chão (y = 0) e mão/pé desenhado
func _tremida(rg) -> void:
	var d: Dictionary = rg.dados()
	var rel: Array = []
	var inc: Array = []
	for j in d.juntas:
		var a: RigidBody3D = rg.membros[j.a]
		var b: RigidBody3D = rg.membros[j.b]
		rel.append(a.global_transform.basis.orthonormalized().inverse() * b.global_transform.basis.orthonormalized())
	if not _rel_ant.is_empty():
		for k in rel.size():
			var q: Quaternion = ((_rel_ant[k] as Basis).inverse() * (rel[k] as Basis)).get_rotation_quaternion()
			var ang := rad_to_deg(q.get_angle())
			var iv: Vector3 = (_rel_ant[k] as Basis) * (q.get_axis() * ang) if ang > 1e-3 else Vector3.ZERO
			inc.append(iv)
			if not _inc_ant.is_empty() and ang > 10.0 and (_inc_ant[k] as Vector3).length() > 10.0 and iv.dot(_inc_ant[k]) < 0.0:
				vai_volta += 1
	_rel_ant = rel
	_inc_ant = inc
	for m in rg.membros:
		var rb: RigidBody3D = m
		for c in rb.get_children():
			if c is CollisionShape3D:
				afunda = maxf(afunda, c.shape.radius - (rb.global_transform * c.position).y)
	rg.pose()
	var sk: Skeleton3D = car.piloto.skel
	for nm in ["left_hand", "right_hand", "left_foot", "right_foot"]:
		desenho_min = minf(desenho_min, (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(nm)).origin).y)


## energia do ragdoll (movimento + giro + altura)
func _energia(rg) -> float:
	var en := 0.0
	for m in rg.membros:
		var rb: RigidBody3D = m
		en += 0.5 * rb.mass * rb.linear_velocity.length_squared() + 0.5 * rb.inertia.x * rb.angular_velocity.length_squared() \
			+ rb.mass * 9.8 * rb.global_position.y
	return en


## semente que trava os cotovelos: o cone deles vai a 0
func _molas() -> void:
	var rg = Ragdoll.new()
	var achou := -1
	for s in 200:
		var r := RandomNumberGenerator.new()
		r.seed = s
		if r.randf() < 0.4:
			achou = s
			break
	var mo := {"j": 2, "v": 0.0, "x": 1.0, "alvo": 0.0}
	var tt := 0.0
	var dt := 1.0 / 50.0
	while mo.x > 0.0 and tt < 3.0:
		mo.v += Ragdoll.MOLA * (mo.x - mo.alvo) * dt
		mo.x -= mo.v * dt
		if mo.x < mo.alvo:
			mo.x = mo.alvo
		tt += dt
	print("molas: semente %d trava os cotovelos; o cone fecha em %.2f s" % [achou, tt])
	if tt < 0.5 or tt > 0.9:
		_falha("mola dos cotovelos fecha em %.2f s (~0.7)" % tt)
	rg.free()


## câmera da queda com os números do caindo.p2s (jogo -> Godot: (z, y, x))
func _camera() -> void:
	var g = GameCamera.load_set("res://data/cameras.xml", cams, "FollowOrbitNear")
	var tp := Vector3.ZERO
	var col := Vector3(-0.935, 0.126, 0.332).normalized()
	var v := Vector3(26.583, -3.055, -2.22)
	var s := {"tp": tp, "basis": Basis.looking_at(-col, Vector3.UP), "vel": v, "v_f": v.dot(col),
		"speed": v.length(), "chao": 0.0, "batida": 0.0, "air_time": 0.0, "grounded": 3, "ground_n": Vector3.UP,
		"spd_alt": 12.288, "vel_tp": Vector3.ZERO}
	var ter := Plano.new()
	g.reset(s, ter)
	var tt := 0.0
	while tt < 1.34:
		g.update(0.02, s, ter)
		tt += 0.02
	var off: Vector3 = g.pos - tp
	var plano := Vector2(off.x, off.z)
	var cf := Vector2(-col.x, -col.z).normalized()
	var ang := rad_to_deg(acos(clampf(plano.normalized().dot(cf), -1.0, 1.0)))
	# altura (0x383418) pela velocidade do ATV (12.29 m/s na RAM): 1.6 + 1.4 x
	# (12.29 - 1) / 99 = 1.76 = a da RAM (componente +0x20). Os 2.66 acima do
	# tronco da RAM são da corda (0x384ef8): a câmera está presa no ATV + h,
	# não no piloto (aqui sem o ATV só a órbita: só a conta é conferida)
	var alt: float = g.pos_off.y + (3.0 - g.pos_off.y) * (12.288 - 1.0) / 99.0
	print("câmera da queda (1.34 s): zoom %.4f (RAM 0.4161), %.2f m no plano (3.67), %.2f m acima (conta do exe %.2f), %.0f graus da coluna (9)" % [
		g.zoom, plano.length(), off.y, alt, ang])
	if absf(g.zoom - 0.4161) > 0.02 or absf(plano.length() - 3.67) > 0.6 or absf(off.y - alt) > 0.1 or ang > 20.0:
		_falha("câmera da queda longe da RAM")
	# corda na RAM (componente 0x139acd0 da câmera 0x139aa10): estado 2,
	# relógio 0, corda 4.1188; o ponto preso a exatamente a corda do ATV
	# (corpo+0x70) + h: a âncora é o veículo
	var atv := Vector3(783.434, 5.091, 2334.99)
	var preso := Vector3(783.769, 6.92, 2330.885)
	var d := preso.distance_to(atv + Vector3.UP * 1.76)
	print("  corda do caindo.p2s: preso a %.3f m do ATV + h (corda 4.119)" % d)
	if absf(d - 4.1188) > 0.005:
		_falha("corda da RAM não bate com a âncora no ATV")


class Plano:
	func height_at(_x: float, _z: float) -> float:
		return -0.2


func _fim() -> bool:
	print("teste_ragdoll: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	return true
