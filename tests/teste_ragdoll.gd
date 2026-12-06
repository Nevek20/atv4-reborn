extends SceneTree
## Ragdoll do piloto (queda ciclo 2, dez/2026; carro/fisica/ragdoll.gd):
##  - Hawk no plano a 20 m/s, queda forçada: 10 membros do Ragdoll.xml
##    (58 kg), todos com a velocidade do veículo do passo anterior x (1.2,
##    0.8333, 1.2) e só o tronco com o giro dele (0x196298 / 0x251800);
##  - as juntas seguram (erro das restrições depois de 0.2 s), ninguém
##    dispara (energia nunca passa da entrada), para e entra o Post_Crash de
##    costas ou de bruços (0x19a528) com o piloto no chão;
##  - molas: semente que trava os cotovelos -> cone deles chega a 0 em ~0.7 s;
##  - rivais: com o jogador no chão (1 ragdoll), o 1º rival cai no ragdoll e
##    os outros 2 no nó do crash (0x196200: contador de todos < 2); o
##    jogador sempre ragdoll; repondo, o contador volta;
##  - câmera da queda: FollowOrbitNear do Hawk no corpo do piloto com os
##    números do caindo.p2s (RAM: zoom 0.4161, 3.67 m no plano, 9 graus da
##    coluna), 1.34 s depois do reset; altura pela velocidade do ATV
##    (0x383418), a da RAM (2.66) só aparece.
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_ragdoll.gd

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Ragdoll := preload("res://carro/fisica/ragdoll.gd")
const GameCamera := preload("res://camera/game_camera.gd")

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
var en_max := 0.0
var cams := ""


func _initialize() -> void:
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


## maior erro das restrições das juntas agora (distância - máximo)
func _erro(rg) -> float:
	var e := 0.0
	for c in rg._cons:
		var a: RigidBody3D = rg.membros[c.a]
		var b: RigidBody3D = rg.membros[c.b]
		var pa: Vector3 = a.global_transform * (c.ra as Vector3)
		var pb: Vector3 = b.global_transform * (c.rb as Vector3)
		e = maxf(e, pa.distance_to(pb) - float(c.L))
	return e


func _physics_process(dt: float) -> bool:
	if car == null:
		print("teste_ragdoll: FALHA (sem o ATV_04: rode o tools/montar_assets.py)")
		return true
	t += dt
	match fase:
		0:
			# assenta 1 s e anda a 20 m/s
			if t >= 1.0 and t - dt < 1.0:
				car.linear_velocity = Vector3(0.0, 0.0, 20.0)
				car.test_input = {"thr": 1.0, "brk": 0.0, "steer": 0.0}
			if t >= 1.5:
				var vp: Vector3 = car._v_prev
				var wp: Vector3 = car._w_prev
				car.cair(2)
				t_queda = t
				var rg = car.ragdoll
				print("queda a %.1f m/s (passo anterior):" % vp.length())
				if rg == null:
					_falha("jogador sem ragdoll")
					return _fim()
				var massa := 0.0
				for m in rg.membros:
					massa += m.mass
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
				en0 = _energia(rg)
				fase = 1
		1:
			var rg = car.ragdoll
			if rg == null:
				_falha("ragdoll sumiu")
				return _fim()
			var dq := t - t_queda
			if rg.ligado:
				var e: float = rg.erro
				if dq > 0.2:
					erro_max = maxf(erro_max, e)
				erro_fim = e
				for m in rg.membros:
					v_max = maxf(v_max, m.linear_velocity.length())
				# energia: nunca passa da entrada (a junta NOSSA não pode pôr)
				en_max = maxf(en_max, _energia(rg))
			elif t_post < 0.0:
				t_post = dq
			if dq >= 5.0:
				var tr: Vector3 = rg.membros[0].global_position
				print("  juntas: erro máximo %.3f m depois de 0.2 s, no fim %.3f m" % [erro_max, erro_fim])
				print("  membro mais rápido %.1f m/s (entrou a %.1f); energia máxima %.0f J (entrou com %.0f)" % [v_max, v0, en_max, en0])
				print("  Post_Crash: %s em %.2f s, tronco a %.2f m do chão, %.1f m da queda" % [rg.post if rg.post != "" else "nenhum",
					t_post, tr.y, Vector2(tr.x, tr.z).distance_to(Vector2(car.global_position.x, car.global_position.z))])
				# o esqueleto segue só a rotação dos membros: folga na junta não
				# separa o desenho, só torce um pouco o membro
				if erro_max > 0.15:
					_falha("junta abrindo %.3f m" % erro_max)
				if en_max > en0 * 1.02:
					_falha("o ragdoll ganhou energia: %.0f J (entrou com %.0f)" % [en_max, en0])
				if rg.post == "" or t_post < 0.0:
					_falha("não entrou o Post_Crash")
				if tr.y > 0.4:
					_falha("tronco no ar (%.2f m)" % tr.y)
				if car.piloto.queda_t <= 0.0:
					_falha("clipe do Post_Crash parado")
				# volta: o piloto no banco, o contador zera
				car.reset_to(Vector3(0.0, 0.8, 0.0), 0.0)
				print("  reposto: piloto no banco %s, ragdoll %s, ativos %d" % [car.piloto.get_parent() == car.model_root,
					car.ragdoll, Ragdoll.ativos])
				if car.ragdoll != null or car.piloto.get_parent() != car.model_root or not car.piloto_no_carro:
					_falha("piloto não voltou")
				_molas()
				fase = 2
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
	# (12.29 - 1) / 99 = 1.76; a RAM tem 2.66 (o Y da câmera vem do salto de
	# antes, 1.86 s sem chão: um save só não mostra), então ela só aparece
	var alt: float = g.pos_off.y + (3.0 - g.pos_off.y) * (12.288 - 1.0) / 99.0
	print("câmera da queda (1.34 s): zoom %.4f (RAM 0.4161), %.2f m no plano (3.67), %.2f m acima (RAM 2.66, conta do exe %.2f), %.0f graus da coluna (9)" % [
		g.zoom, plano.length(), off.y, alt, ang])
	if absf(g.zoom - 0.4161) > 0.02 or absf(plano.length() - 3.67) > 0.6 or absf(off.y - alt) > 0.1 or ang > 20.0:
		_falha("câmera da queda longe da RAM")


class Plano:
	func height_at(_x: float, _z: float) -> float:
		return -0.2


func _fim() -> bool:
	print("teste_ragdoll: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	return true
