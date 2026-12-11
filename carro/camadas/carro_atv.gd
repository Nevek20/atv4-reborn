extends "res://carro/camadas/carro_rodas.gd"
## O que é do ATV no corpo: escalas pelo ângulo, empinar e endo, peso do
## piloto, Bicycling, botões das manobras e a queda do piloto.
## Camadas do car.gd, de baixo pra cima (uma só chama as de baixo): carro_base,
## carro_materiais, carro_rodas_visual, carro_cabine, carro_modelo,
## carro_efeitos, carro_motor, carro_pneus, carro_rodas, carro_atv,
## carro_dados, car.gd.


## 0x213fc8: escalas pelo ângulo do corpo em relação ao chão. 0x78c some
## deitando de lado; 0x790 (derrapagem) e 0x794 (moto) vão pro valor do
## empinar (bico pra cima) ou do endo entre os dois senos da arfagem.
func _escalas_atv(n: Vector3, b: Basis) -> void:
	var s_rol := absf(b.x.dot(n))
	if s_rol > P.sc_roll1:
		esc_rolagem = 0.0
	elif s_rol > P.sc_roll0:
		esc_rolagem = (P.sc_roll1 - s_rol) / (P.sc_roll1 - P.sc_roll0)
	else:
		esc_rolagem = 1.0
	var s_arf := b.z.dot(n)             # + = bico pra cima
	var cima := s_arf > 0.0
	var a := absf(s_arf)
	var alvo_dir: float = P.sc_st_wh if cima else P.sc_st_endo
	var alvo_moto: float = P.sc_moto_wh if cima else P.sc_moto_endo
	if a > P.sc_sin1:
		esc_dir = alvo_dir
		esc_moto = alvo_moto
	elif a <= P.sc_sin0:
		esc_dir = 1.0
		esc_moto = 1.0
	else:
		var k: float = (a - P.sc_sin0) / (P.sc_sin1 - P.sc_sin0)
		esc_dir = k * (alvo_dir - 1.0) + 1.0
		esc_moto = k * (alvo_moto - 1.0) + 1.0



## 0x2138e8 equilíbrio da moto (BikeBalancing), com roda no chão e o piloto
## em cima, antes do empinar (0x20cdd8; o 0x794 é o do passo anterior).
## 1) as molas não tombam: soma o torque delas (r x n x força) e tira só o
## eixo da frente do corpo. 2) alvo de rolagem (graus) = curva(|v lateral|)
## com o sinal da derrapagem + curva(mph) x direção x 0x794 (de ré 3.0),
## preso no máximo. 3) torque no eixo da frente do chão (0x400) =
## (-(sen(alvo) + esquerda.y) x acel - amort x giro z local) x I. O frame
## espelhado troca os dois sinais juntos: a conta fica a do jogo (como a
## rolagem no ar do car.gd).
func _equilibrio_moto(v: Vector3, fwd: Vector3, left: Vector3, n: Vector3, b: Basis, com_w: Vector3) -> void:
	var tau := Vector3.ZERO
	for w in wheels:
		if w.hit:
			var attach: Vector3 = global_transform * Vector3(w.px, w.y0, w.pz)
			tau += (attach - com_w).cross(w.normal * w.f)
	apply_torque(-tau.dot(b.z) * b.z)
	var mph_l := v.dot(left) / MPH_G                          # -0x410
	var mph_p := (v - n * v.dot(n)).length() / MPH_G         # 0x440
	var lado: float = VehicleData.sample(P.bb_lado, absf(mph_l)) * P.bb_lado.scale
	if mph_l > 0.0:
		lado = -lado
	var k: float = VehicleData.sample(P.bb_dir, mph_p) * P.bb_dir.scale
	if v.dot(fwd) < 0.0:                                      # 0x418 < 0: de ré
		k = 3.0
	var alvo := clampf(lado + k * steer * esc_moto, -P.bb_max, P.bb_max)
	var acc: float = VehicleData.sample(P.bb_acc, mph_p) * P.bb_acc.scale
	var amort: float = VehicleData.sample(P.bb_amort, mph_p) * P.bb_amort.scale
	var wl := b.transposed() * angular_velocity
	var t := (-(sin(deg_to_rad(alvo)) + b.x.y) * acc - amort * wl.z) * inertia.z
	apply_torque(fwd * t)
	bb_alvo = alvo



## 0x213c00 empinar e endo (WheeliesAndEndos), torque no eixo lateral do
## chão (+ = bico pra baixo, o mesmo número do jogo no nosso frame).
## Empinar: todas as de trás no chão, andando pra frente, puxando (lean < 0).
## Endo: todas as da frente no chão, empurrando, freando e desacelerando.
## 0x700 (empinando): o lado que está no ar caindo de volta, sem a
## resistência angular X.
func _empinar(v: Vector3, fwd: Vector3, left: Vector3, n: Vector3, b: Basis) -> void:
	empinando = false
	if largada_presa or largada_trava:
		return                  # 0x213c00: com o 0x5ac ou o 0x5b4 volta antes (nem as escalas)
	var nf := 0
	var nr := 0
	var nf_tot := 0
	var nr_tot := 0
	for w in wheels:
		if w.front:
			nf_tot += 1
			if w.hit:
				nf += 1
		else:
			nr_tot += 1
			if w.hit:
				nr += 1
	_escalas_atv(n, b)
	var mph_f := v.dot(fwd) / MPH_G                           # 0x418
	var mph_p := (v - n * v.dot(n)).length() / MPH_G          # 0x440
	var wx := (b.transposed() * angular_velocity).x
	if nr == nr_tot and mph_f > 0.0:
		var t := 0.0
		if lean < 0.0:
			var acc: float = P.we_acc1
			if mph_f <= P.we_vmax:
				acc = P.we_acc0 + mph_f / P.we_vmax * (P.we_acc1 - P.we_acc0)
			t = acc * inertia.x * lean * esc_rolagem
		if nf < 1:
			if wx > 0.0:
				empinando = true
			else:
				t -= P.we_damp * wx * inertia.x
		elif throttle < P.we_thr or emb_in > 0.1:
			t = 0.0
		if mph_p < P.we_tail:
			t *= mph_p / P.we_tail
		apply_torque(left * t)
	if nf != nf_tot:
		return
	if lean > 0.0 and brake_in > P.endo_brk and acel_frente < 0.0 and mph_p > P.endo_vmin:
		var t: float = lean * -acel_frente * P.endo_acc
		if nr < nr_tot:
			if wx > 0.0:
				t -= wx * P.endo_damp
			if mph_p < P.endo_tail:
				t *= mph_p / P.endo_tail
		apply_torque(left * t * inertia.x)
	if nr == 0 and wx < 0.0:
		empinando = true



## 0x20e160 peso do piloto (DriverWeightTransfer): a gravidade vai num ponto
## r fora do CoM, pro lado da curva (some até Lateral_maximum_speed) e pra
## frente / trás com a inclinação (x 0x78c). Devolve o torque r x m g.
func _peso_piloto(v: Vector3, fwd: Vector3, left: Vector3, n: Vector3) -> Vector3:
	var mph_p := (v - n * v.dot(n)).length() / MPH_G
	var lat := 0.0
	if mph_p < P.dwt_vmax:
		lat = steer * P.dwt_lat * (1.0 - mph_p / P.dwt_vmax)
	var r: Vector3 = left * lat + fwd * (lean * P.dwt_long * esc_rolagem)
	return r.cross(Vector3.DOWN * mass * G)



## PreLoad (0x213438, chamado pelo 0x20cc90 na fase dos pneus, antes da
## gravidade do 0x20e160; só com Enable, ATV e moto). Liberado (pl_ok) no chão
## ou fora dele há no máximo In_air_grace_time, numa subida (frente do chão
## .y > Sine_minimum_look_elevation_angle) e acima de Minimum_speed: puxar o
## analógico (inclinação crua < mínimo guardado) arma (1), voltar dele passa
## a empurrar (2) e, quando a inclinação desce do máximo pra frente (> 0),
## solta (|mín| + máx) / 2 x Build_up_time_scale / tempo empurrando, entre 0
## e 1. Fora do chão depois da graça, puxando, solta Compressed_suspension_
## scale x |inclinação|. Soltou: Wait_time de espera e o 0x213820 (só com o
## piloto em cima, 0x4e8): força solta x Force_vs_speed(mph) pra cima do chão
## (0x3f0, kN) e gravidade x (1 + solta (Gravity_scale - 1)) até começar a
## cair. pl_pendente = o 0x6f0 (a IA do jogo pede a carga por ele).
func _preload(dt: float, t_ar: float, inc: float, sobe: float, spd: float, vy: float, n: Vector3) -> void:
	var graca: float = P.pl_graca
	pl_ok = t_ar <= graca and sobe > P.pl_sin and spd / MPH_G > P.pl_vmin
	if t_ar > graca and vy <= 0.0:
		pl_grav = 1.0
	if pl_espera > 0.0:
		pl_espera -= dt
		return
	pl_solta = 0.0
	if not pl_ok and grounded > 0:
		pl_estado = 0
		pl_grav = 1.0
		return
	match pl_estado:
		0:
			pl_t = 0.0
			if t_ar > graca:
				return
			if pl_ok:
				if pl_pendente > 0.0:
					pl_solta = minf(pl_pendente, 1.0)
					pl_pendente = 0.0
				elif inc < pl_min or inc == -1.0:
					pl_min = inc        # o mínimo não zera ao desarmar (0x6e4): fiel
					pl_estado = 1
		1:
			pl_t = 0.0
			if t_ar <= graca:
				if not pl_ok:
					pl_estado = 0
				elif inc <= pl_min:
					pl_min = inc
				else:
					pl_max = pl_min
					pl_estado = 2
			else:
				pl_solta = P.pl_comp * absf(inc)
		2:
			pl_t += dt
			if t_ar > graca:
				if inc < 0.0:
					pl_solta = P.pl_comp * absf(inc)
				else:
					pl_estado = 0
			elif pl_max < inc:
				pl_max = inc
			elif pl_max <= 0.0:
				pl_t = 0.0
				pl_min = inc
				pl_estado = 1
			else:
				pl_solta = clampf((absf(pl_min) + pl_max) * 0.5 * (P.pl_tempo / pl_t), 0.0, 1.0)
	if pl_solta > 0.0:
		pl_espera = P.pl_espera
		if piloto_no_carro:
			var f: float = pl_solta * VehicleData.sample(pl_curva, spd / MPH_G) * float(pl_curva["scale"])
			apply_central_force(n * f * 1000.0)
			pl_grav = pl_solta * (P.pl_grav - 1.0) + 1.0
		pl_t = 0.0
		pl_min = 0.0
		pl_max = 0.0
		if t_ar > graca:
			pl_solta = 0.0
		pl_estado = 0


## 0x213408: zera o PreLoad (reposição, 0x20bc98)
func _preload_zerar() -> void:
	pl_pendente = 0.0
	pl_grav = 1.0
	pl_estado = 0
	pl_ok = false
	pl_solta = 0.0
	pl_t = 0.0
	pl_min = 0.0
	pl_max = 0.0
	pl_espera = 0.0


## 0x214af8 Bicycling: botão apertado virando forte (|direção crua| >
## Steer_threshold) levanta o lado de dentro até Angle. Segura enquanto o
## botão está apertado, com menos de 3 rodas no chão depois de 0.5 s, e
## depois de 2 s solta se deitou menos que Stop_angle. A direção depois de
## deitar mais que Steer_torque_roll_angle_threshold empurra (tombando) ou
## puxa de volta, mais o balanço (Wobble). A conta vai nos números do jogo
## (direção e lado trocados, x pra direita) e o torque volta espelhado.
func _bicicleta(dt: float, v: Vector3, fwd: Vector3, left: Vector3, n: Vector3, b: Basis, btn: bool) -> void:
	if air_time >= P.bi_ar:             # 0x4e4: tempo sem roda no chão
		bici = false
		bici_btn_ant = btn
		return
	var s_rol := -b.x.y                 # 0xb4: y do eixo da direita do jogo
	if not bici:
		bici_t = 0.0
		if btn and not bici_btn_ant and absf(steer_cx) > P.bi_thr:
			bici_lado = -1.0 if -steer_cx > 0.0 else 1.0
			bici = true
			bici_rampa = 0.0
	elif not btn:
		bici = false
	elif bici_t <= 0.5 or grounded < 3:
		if bici_t > 2.0 and absf(s_rol) < sin(P.bi_stop):
			bici = false
		else:
			bici_t += dt
	else:
		bici = false
	if not bici:
		bici_btn_ant = btn
		return
	var w_frente := -angular_velocity.dot(fwd)    # giro no z do chão, no jogo
	var t: float = P.bi_torque * (-bici_lado * sin(P.bi_ang) - s_rol) - w_frente * P.bi_damp
	if bici_rampa == 0.0:
		if absf(s_rol) > sin(P.bi_rthr):
			bici_rampa += dt
	elif bici_rampa < 1.0:
		bici_rampa = minf(bici_rampa + dt, 1.0)
	var k := 0.0
	if bici_rampa > 0.0:
		var sl := _sinal(bici_lado)
		var sg := _sinal(-steer)
		var sgc := _sinal(-steer_cx)
		if sg == sl and sgc == sl:
			k = P.bi_back                  # virando pro outro lado: volta
		elif sg != sl and sgc != sl:
			k = P.bi_over                  # virando pro mesmo lado: tomba
		k *= bici_rampa
	if k != 0.0:
		var mph_p := (v - n * v.dot(n)).length() / MPH_G
		k *= -steer * absf(steer)
		if mph_p < P.bi_vmax:
			k *= mph_p / P.bi_vmax
		t += k
	t += P.bi_wob * bici_t * sin(P.bi_wobf * bici_t)
	var mph_f := absf(v.dot(fwd)) / MPH_G
	if mph_f < P.bi_tail:
		t *= mph_f / P.bi_tail
	apply_torque(fwd * -t)              # z do jogo -> o nosso (espelho)
	bici_btn_ant = btn



## botões e direção das manobras do jogador. Controle: Triangle = Y (em
## cima), Circle = B (na direita), direção = analógico esquerdo ou
## direcional (0x397610, config. 0). Teclado (o Matheus aprovou, nov/2026):
## a direção de dirigir + J / K / L (com WASD) ou Z / X / C (com as setas);
## L e C = os dois juntos (TriangleCircle). A câmera foi pro V (o Matheus)
var _mb_b := 0
func _botoes_manobra(d: PackedFloat32Array) -> PackedFloat32Array:
	_mb_b = 0
	var os_dois := Input.is_physical_key_pressed(KEY_L) or Input.is_physical_key_pressed(KEY_C)
	if Input.is_physical_key_pressed(KEY_J) or Input.is_physical_key_pressed(KEY_Z) or os_dois:
		_mb_b |= Manobras.TRI
	if Input.is_physical_key_pressed(KEY_K) or Input.is_physical_key_pressed(KEY_X) or os_dois:
		_mb_b |= Manobras.CIR
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		d[0] = 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		d[1] = 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		d[2] = 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		d[3] = 1.0
	if Input.get_connected_joypads().size() > 0:
		if Input.is_joy_button_pressed(0, JOY_BUTTON_Y):
			_mb_b |= Manobras.TRI
		if Input.is_joy_button_pressed(0, JOY_BUTTON_B):
			_mb_b |= Manobras.CIR
		var ax := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
		var ay := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
		d[0] = maxf(d[0], clampf(-ay, 0.0, 1.0))
		d[1] = maxf(d[1], clampf(ay, 0.0, 1.0))
		d[2] = maxf(d[2], clampf(-ax, 0.0, 1.0))
		d[3] = maxf(d[3], clampf(ax, 0.0, 1.0))
		if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_UP):
			d[0] = 1.0
		if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_DOWN):
			d[1] = 1.0
		if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_LEFT):
			d[2] = 1.0
		if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_RIGHT):
			d[3] = 1.0
	return d



## 0x159978 (o veículo 0x203e88 e o piloto 0x183320): o piloto sai do carro
## (piloto+0x2b8 = 0, veículo+0xa78 = 0), a manobra acaba (0x1ab760) e ele é
## jogado (nó do crash 0x195760). Vale pro jogador e pros rivais (o controle
## da IA é o modo 2; só o modo 4 não cai pela física). Depois de 2 s no chão
## pede a reposição (repor_queda)
func cair(motivo: int) -> void:
	if not piloto_no_carro:
		return
	piloto_no_carro = false
	caido_t = 0.0
	motivo_queda = motivo
	if QUEDA_LOG:
		var o = contato_forte.get("outro")
		print("queda: %s motivo %d (%s) a %.1f m/s, quadro %d, contato %s" % [name, motivo,
			queda.ultimo if queda and motivo != 3 else "manobra", linear_velocity.length(),
			Engine.get_physics_frames(), (str(o.get_path()) if is_instance_valid(o) else "chão") if not contato_forte.is_empty() else "-"])
	if manobras:
		manobras.terminar()
	_jogar_piloto()
	caiu.emit(motivo)



const BATIDA := "ragdoll_batida"
const BATIDA_FORTE := 20.0       # m/s perdidos: o dobro da perda num passo que derruba (queda.PERDA)
var forca_batida := 1.0          # NOSSO: f da última queda (testes)
var batida_antes := Vector3.ZERO  # testes: v antes e agora na última queda
var batida_agora := Vector3.ZERO
static var QUEDA_LOG: bool = OS.has_environment("QUEDA_LOG")   # imprime cada queda (quem, motivo, regra)
const CAIDO_REPOR := 2.0         # mCrashTimeBoredomThreshold (root.xml DefaultValues)
const LEVANTAR_MAX := 2.0        # s a mais no máximo esperando o levantar (NOSSO, levantar_espera)
## o corpo do piloto jogado (piloto+0x60): 5 esferas de 0.2 m (0x195bc0).
## A massa é a soma dos 10 membros do Ragdoll.xml (Torso 20, Head 4, braços
## 2 x (5 + 2.5), pernas 2 x (5 + 4.5)); o atrito e o quique são os do Godot
## (NOSSO até o ragdoll, ciclo 2)
const PILOTO_MASSA := 58.0
const PILOTO_RAIO := 0.2
const PILOTO_V_LADO := 1.2       # 0x195760: velocidade x (1.2, 0.8333, 1.2) + 3 pra cima
const PILOTO_V_CIMA := 0.8333333
const PILOTO_PULO := 3.0
const PILOTO_GIRO := 4.0         # rad/s no eixo da direita: + caindo pra frente, - pra trás


## 0x201f30 a cada passo (ATV e moto) e o relógio do piloto no chão (0x1833d8)
func _queda_passo(dt: float) -> void:
	if queda == null:
		return
	var m: int = queda.passo(dt, self)
	if m > 0:
		cair(m)
	elif not piloto_no_carro:
		caido_t += dt
		if caido_t > CAIDO_REPOR and not _levantando():
			repor_queda.emit()
	if ragdoll:
		ragdoll.passo(dt)


## levantar_espera (NOSSO): o jogo pede a reposição 2 s depois da queda e não
## espera o levantar (Post_Crash, 0x1833d8 x 0x19a528); o que começava perto
## dos 2 s sumia na tela preta. Com a melhoria o pedido espera o clipe acabar
## (até LEVANTAR_MAX a mais). Só o jogador: o rival segue o jogo (a corrida
## não muda)
func _levantando() -> bool:
	return not rival_ia and caido_t < CAIDO_REPOR + LEVANTAR_MAX and _tem("levantar_espera") \
		and piloto != null and piloto.post_falta() > 0.0


## voz de dor e raspão do piloto caído (0x36ee70, som/sfx_carro.piloto_passo):
## só o jogador (o piloto da câmera da 1ª tela), com ele fora (veículo+0xa78
## = 0) e no ragdoll (piloto+0x2e8)
func _dor_passo() -> void:
	var rg = ragdoll if not piloto_no_carro and is_instance_valid(ragdoll) and ragdoll.ligado else null
	if rg:
		sfx.piloto_passo(1.0 / JIT_HZ, true, rg.contato_tronco, rg.vn_tronco, rg.n_tronco,
			(rg.membros[0] as RigidBody3D).linear_velocity, piloto_sexo == "f")
	else:
		sfx.piloto_passo(1.0 / JIT_HZ, false, false, 0.0, Vector3.ZERO, Vector3.ZERO, piloto_sexo == "f")



## 0x196298: o jogador cai no ragdoll; rival só se houver menos de 2
## (0x196200). Senão o nó do crash (0x195760, abaixo)
func _jogar_piloto() -> void:
	if piloto == null or not (piloto.atv or piloto.moto) or piloto_corpo != null or ragdoll != null or get_parent() == null:
		return
	quedas_n += 1
	if Ragdoll.pode(rival_ia):
		var rg = Ragdoll.new()
		rg.name = "Ragdoll" + name
		rg.terrain = terrain
		get_parent().add_child(rg)
		var ent := _entrada_piloto()
		if rg.comecar(piloto, ent[0], ent[1], self, hash(name) + quedas_n):
			ragdoll = rg
			return
		rg.queue_free()
	_jogar_corpo()


## velocidade e giro que vão pro ragdoll (ele multiplica por mRagdollImpactFactor).
## O jogo (0x196298) passa os do passo anterior à batida, forte ou fraca.
## NOSSO (ragdoll_batida, o Matheus pediu: "uma batidinha e ele voa pra
## frente"): pela força da batida, f = velocidade que o ATV perdeu /
## BATIDA_FORTE. Daí pra cima = o jogo; sem perder nada (tombou, pousou
## girando) sai junto com o ATV, na velocidade de agora; no meio, mistura.
## Pela fração perdida não servia: no meio-fio a 15 m/s o ATV para (perde
## 11.5) e contava como batida forte.
func _entrada_piloto() -> Array:
	batida_antes = _v_prev
	batida_agora = linear_velocity
	forca_batida = 1.0
	if not _tem(BATIDA):
		return [_v_prev, _w_prev]
	forca_batida = clampf((_v_prev - linear_velocity).length() / BATIDA_FORTE, 0.0, 1.0)
	return [(linear_velocity / Ragdoll.IMPACTO).lerp(_v_prev, forca_batida), angular_velocity.lerp(_w_prev, forca_batida)]


## 0x195760: o piloto sai do banco num corpo próprio, com a velocidade do
## ponto dele no carro (x 1.2 no plano, x 0.8333 + 3 m/s pra cima) girando
## 4 rad/s pra frente (ou pra trás, se ia de ré em relação ao corpo dele)
func _jogar_corpo() -> void:
	var pts: PackedVector3Array = piloto.pontos_queda()
	if pts.is_empty():
		return
	var centro := Vector3.ZERO
	for p in pts:
		centro += p
	centro /= pts.size()
	var b := global_transform.basis.orthonormalized()
	var com := global_transform * center_of_mass
	var vp := linear_velocity + angular_velocity.cross(centro - com)
	var tras := b.z.dot(vp) < 0.0
	var vis_g: Transform3D = piloto.global_transform
	var corpo := RigidBody3D.new()
	corpo.name = "PilotoCaido"
	corpo.mass = PILOTO_MASSA
	corpo.collision_layer = 0
	corpo.collision_mask = 1
	corpo.continuous_cd = true
	get_parent().add_child(corpo)
	corpo.global_transform = Transform3D(b, centro)
	for p in pts:
		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = PILOTO_RAIO
		cs.shape = sp
		corpo.add_child(cs)
		cs.position = corpo.global_transform.affine_inverse() * p
	var vis := Node3D.new()
	vis.name = "Visual"
	corpo.add_child(vis)
	vis.transform = corpo.global_transform.affine_inverse() * vis_g
	piloto.get_parent().remove_child(piloto)
	vis.add_child(piloto)
	piloto.transform = Transform3D.IDENTITY
	corpo.add_collision_exception_with(self)
	corpo.linear_velocity = Vector3(vp.x * PILOTO_V_LADO, vp.y * PILOTO_V_CIMA + PILOTO_PULO, vp.z * PILOTO_V_LADO)
	corpo.angular_velocity = b.x * (-PILOTO_GIRO if tras else PILOTO_GIRO)
	corpo.reset_physics_interpolation()
	piloto.comecar_queda(tras)
	piloto_corpo = corpo



## 0x183268: o piloto de volta no banco (reposição)
func _piloto_volta() -> void:
	piloto_no_carro = true
	caido_t = 0.0
	motivo_queda = 0
	if piloto_corpo == null and ragdoll == null:
		return
	if piloto and is_instance_valid(piloto) and model_root:
		piloto.get_parent().remove_child(piloto)
		model_root.add_child(piloto)
		piloto.transform = Transform3D(Basis(), model_offset + banco() - piloto.root_pos)
		piloto.terminar_queda()
		piloto.reset_physics_interpolation()
	if is_instance_valid(piloto_corpo):
		piloto_corpo.queue_free()
	piloto_corpo = null
	if is_instance_valid(ragdoll):
		ragdoll.parar()
		ragdoll.queue_free()
	ragdoll = null



## sai da cena com o piloto no chão: o corpo jogado vai junto
func _exit_tree() -> void:
	if piloto_corpo and is_instance_valid(piloto_corpo):
		piloto_corpo.queue_free()
	piloto_corpo = null
	if ragdoll and is_instance_valid(ragdoll):
		ragdoll.parar()
		ragdoll.queue_free()
	ragdoll = null


## alvo da câmera da queda (main.gd): o controle de câmeras troca pra
## entrada 15 (0x139ae50 no caindo.p2s), uma FollowOrbitNear mirando o corpo
## do piloto (piloto+0x60 = tronco do ragdoll, 0x19a180). Frente = a coluna
## do tronco (linha +0x50) e a velocidade do corpo fica a da entrada: na RAM
## o zoom 0.4161 = |v . coluna| de 26.85 m/s e a câmera está a 9 graus da
## coluna. A corda, a altura e o amortecimento em Y usam o VEÍCULO do alvo
## (o ATV: posição, vy e rodas no chão). Vazio com o piloto em cima
func camera_queda() -> Dictionary:
	var t: Transform3D
	var v: Vector3
	var vt: Vector3
	var n := 0
	if ragdoll and not ragdoll.membros.is_empty():
		t = ragdoll.tronco()
		v = ragdoll.v_corpo
		vt = ragdoll.membros[0].linear_velocity
		n = ragdoll.contatos()
	elif piloto_corpo:
		t = piloto_corpo.get_global_transform_interpolated()
		v = piloto_corpo.linear_velocity
		vt = v
		n = piloto_corpo.get_contact_count()
	else:
		return {}
	var fr := t.basis.orthonormalized().y
	var cima := Vector3.UP if absf(fr.dot(Vector3.UP)) < 0.999 else Vector3.BACK
	return {"tp": t.origin, "basis": Basis.looking_at(-fr, cima), "vel": v, "v_f": v.dot(fr),
		"speed": v.length(), "chao": 0.0, "batida": 0.0, "air_time": 0.0, "grounded": n,
		"ground_n": Vector3.UP, "spd_alt": linear_velocity.length(), "vel_tp": vt,
		"veic_pos": get_global_transform_interpolated() * center_of_mass,
		"veic_vy": linear_velocity.y, "veic_rodas": grounded}
