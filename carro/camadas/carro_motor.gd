extends "res://carro/camadas/carro_efeitos.gd"
## Motor, câmbio, pedais e giro das rodas (portados do exe; o C++ faz a
## mesma conta em fisica_cpp/src/motor.cpp).
## Camadas do car.gd, de baixo pra cima (uma só chama as de baixo): carro_base,
## carro_materiais, carro_rodas_visual, carro_cabine, carro_modelo,
## carro_efeitos, carro_motor, carro_pneus, carro_rodas, carro_atv,
## carro_dados, car.gd.


func reset_drivetrain() -> void:
	drive_slip = 0.0
	v_ref = 0.0
	preso = false
	preso_t = 0.0
	for w in wheels:
		w.slip = 0.0
		w.sr = 0.0
		w.omega = 0.0
		w.abs = false
	gear = 1
	shift_to = 1
	rpm = P.get("idle", 1000.0)
	clutch = 0.0
	cstate = 0
	shift_flag = false
	shift_timer = 0.0
	lim_k = 1.0
	eng_torque = 0.0
	clutch_t = 0.0
	want_rev = false
	limiter = false
	throttle = 0.0
	brake_in = 0.0
	steer_cx = 0.0
	thr_cx = 0.0
	brk_cx = 0.0
	lean = 0.0
	lean_cx = 0.0
	flip_tras = 0
	flip_frente = 0
	esc_rolagem = 1.0
	esc_dir = 1.0
	esc_moto = 1.0
	empinando = false
	acel_frente = 0.0
	_v_passo = Vector3.ZERO
	bici = false
	bici_t = 0.0
	bici_rampa = 0.0
	rev_timer = 0.0
	ar_libera = false
	emb_in = 0.0
	ps_estado = 0
	ps_qtd = 0.0
	ps_esc = 0.0
	ps_emb_ant = 0.0
	rtc_patinou = false



func gear_label() -> String:
	if shift_to != gear:
		return "-"
	if gear == -1:
		return "R"
	if gear == 0:
		return "N"
	return str(gear)



func _engine_torque(r: float, thr: float) -> float:
	return thr * VehicleData.sample(drive_curve, r) * P.drive_scale - VehicleData.sample(fric_curve, r) * P.fric_scale



func _ratio(g: int) -> float:
	if g == -1:
		return P.gear_r * P.final
	if g <= 0:
		return 0.0
	return gears[g] * P.final



func _speed_at(g: int, r: float) -> float:
	return r * RPM2RAD / absf(_ratio(g)) * P.wheel_r



func _start_shift(to: int) -> void:
	# 0x247aa0: pedido de troca (manual). Só aceita sem outra troca em andamento
	if shift_timer > 0.0 or to == gear:
		return
	shift_to = to
	cstate = 2
	shift_flag = true



## 0x202df0: pedais do jogador no AutoManual (corpo+0x2d4 = 3, veículo+0xb14
## ligado), velocidades em mph (x 2.2374146):
##  - pra frente a mais de 1 mph: modo frente (corpo+0x2d8 = 0) e espera
##    de 0.1 s (veículo+0xb2c) pro freio virar ré;
##  - senão: soltar o freio zera a espera; freio apertado gasta a espera e
##    depois engata a ré com o freio virando acelerador; acelerador volta pra
##    frente (de ré a mais de 1 mph ele vira freio até parar);
##  - sem pedal nenhum e |v| < 0.2 mph o jogo segura no freio (1.0). É a
##    barra vermelha cheia na largada: ao acelerar o freio cai a 2/s;
##  - no ar (corpo+0x4e4 > 0) o acelerador fica cortado até ser solto uma vez
##    nesse voo (veículo+0xb30).
func _pedais_auto(dt: float, v_f: float, thr_raw: float, brk_raw: float) -> void:
	var v_mph := v_f / MPH_G
	if v_mph > 1.0 or largada_trava:        # 0x202df0: a 0xb38 conta como andando
		want_rev = false
		rev_timer = 0.1
	else:
		if rev_timer > 0.0 and brk_raw == 0.0:
			rev_timer = 0.0
		if brk_raw > 0.0:
			if rev_timer > 0.0:
				rev_timer -= dt
			else:
				want_rev = true
				thr_raw = brk_raw
				brk_raw = 0.0
		elif thr_raw > 0.0:
			if v_mph < -1.0 and want_rev:
				brk_raw = thr_raw
				thr_raw = 0.0
			else:
				want_rev = false
	if thr_raw == 0.0 and brk_raw == 0.0 and linear_velocity.length() / MPH_G < 0.2:
		brk_raw = 1.0
	if air_time == 0.0:
		ar_libera = false
	elif not ar_libera:
		if thr_raw == 0.0:
			ar_libera = true
		else:
			thr_raw = 0.0
	thr_cx = thr_raw
	brk_cx = brk_raw



## Motor e câmbio portados do executável:
##   0x20c558  giro vem das rodas (W+0x48) quando a embreagem está travada,
##             com roda de trás no chão e o carro não está preso; embreagem
##             forçada aberta; durante a troca o acelerador cai junto com ela
##   0x2474a0  câmbio AutoManual (embreagem com 4 estados, troca por velocidade)
##   0x2470c0  câmbio Manual (mesma embreagem, sem troca sozinho)
##   0x20c808  carga que a embreagem põe no motor
##   0x246858  motor: torque = acelerador x limitador x curva - atrito; giro
##             integra pela inércia; limitador é uma rampa (15/s), não corte seco
## Marchas aqui: -1 = ré (0 no jogo), 0 = neutro (6 no jogo), 1..5.
func _drivetrain(dt: float, v_f: float, driven_on_ground: bool, forced_open: bool) -> float:
	var ratio := _ratio(gear)
	# ---- 0x20c558: embreagem forçada aberta (0x31c): botão da embreagem > 0.1; mais de 1 s
	# no ar abaixo do giro de desengate (câmbio+0x90); ou pedal de freio > 0.9
	# com roda de tração travando (0x600 < DAT_0055067c = -0.9)
	var forced := forced_open
	if air_time > 1.0:
		forced = forced or rpm < P.clutch_dis_rpm
	elif brake_in > 0.9:
		for w in wheels:
			if _motriz(w) and w.sr < -0.9:
				forced = true
	# 0x304: giro da roda de tração mais rápida (com sinal), em rpm, e o lado
	# de fora da embreagem
	var w_tr := 0.0
	for w in wheels:
		if _motriz(w) and absf(w_tr) < absf(w.omega):
			w_tr = w.omega
	var out_rpm: float = w_tr / RPM2RAD * ratio

	var integrate := true
	if cstate == 3 and driven_on_ground and not preso:
		rpm = maxf(out_rpm, P.idle)
		integrate = false
	var thr_eng := throttle
	if cstate != 3 and shift_flag:
		thr_eng *= clutch

	# ---- câmbio (usa o torque do motor do passo anterior, como o jogo)
	var ct := _gearbox(dt, v_f, out_rpm, driven_on_ground, forced)

	# ---- 0x20c808 + 0x246858
	var e_load := 0.0 if cstate == 3 else ct
	if rpm > P.lim_on:
		lim_k = maxf(lim_k - P.lim_rate_on * dt, 0.0)
	elif rpm < P.lim_off:
		lim_k = minf(lim_k + P.lim_rate_off * dt, 1.0)
	limiter = lim_k < 0.999
	som_carga = thr_eng * lim_k
	eng_torque = thr_eng * lim_k * VehicleData.sample(drive_curve, rpm) * P.drive_scale \
		- VehicleData.sample(fric_curve, rpm) * P.fric_scale
	if integrate:
		rpm += (eng_torque - e_load) * dt / P.eng_inertia
	if rpm < P.idle:
		rpm = P.idle
	if rpm <= P.idle and eng_torque < 0.0:
		eng_torque = 0.0

	# torque na roda -> força (0x20e8d8), com o corte de velocidade da ré
	var f: float = ct * _ratio(gear) / P.wheel_r
	var v_mph := v_f / MPH
	if v_mph < -P.rev_limit:
		f = 0.0
	elif v_mph < -P.rev_cut:
		f *= (v_mph + P.rev_limit) / (P.rev_limit - P.rev_cut)
	return f



func _motriz(w: Dictionary) -> bool:
	return not w.front or not REAR_DRIVE



## 0x20df58: patinada medida de cada roda (0x600) = giro x raio / v - 1, com v
## a velocidade pra frente do carro (0x418; DAT_00550680 = 0, não usa a do
## ponto da roda). Quase parado (|v| <= 1e-6) vale 0.1 x giro; roda no ar, 0.
func _razao_patinada(v_f: float) -> void:
	for w in wheels:
		if not w.hit:
			w.sr = 0.0
		elif absf(v_f) > 1e-6:
			w.sr = w.omega * w.r / v_f - 1.0
		else:
			w.sr = 0.1 * w.omega



## 0x2113e0: torque em cada roda (W+0x44); 0x2484c8: giro += torque x dt /
## inércia, ângulo += giro x dt.
##  - roda solta no chão: giro = v_ref x (1 + 0x610) / raio;
##  - roda solta no ar: perde max(180°/s², freio / inércia) até parar;
##  - tração com roda de trás no chão (0x3cc): igual à solta no chão, ou, com o
##    carro preso, giro do motor x embreagem / relação;
##  - tração sem roda de trás no chão: embreagem travada, giro do motor /
##    relação; senão motor (embreagem x relação x torque / rodas de tração)
##    contra o freio, sem passar do giro do motor.
## O "torque" do freio aqui é desaceleração x parte do eixo / rodas x raio, sem
## a massa (o jogo divide pela inércia em t·m²; com a inércia em kg·m² entra
## x1000). Motor x corpo+0x720 (mult_pot: catchup dos rivais, 1 no jogador).
func _giro_rodas(dt: float, v_f: float, rear_g: int) -> void:
	# 0x2113e0: preso. Acelerando (botão da embreagem em 0) a menos de 0,5 m/s e o
	# carro não sai de 3 cm (0.0009 m²) por 0,33 s
	preso = false
	var v_r := v_ref
	if thr_cx > 0.0 and emb_in == 0.0 and absf(v_f) < 0.5:
		if preso_t == 0.0:
			preso_t = dt
			preso_pos = global_position
		elif (global_position - preso_pos).length_squared() < 0.0009:
			preso_t += dt
			if preso_t > 0.33:
				preso = true
				# 0x880: velocidade pelo deslocamento do último passo
				v_r = (global_position - pos_ant).dot(global_transform.basis.z) / dt
		else:
			preso_t = 0.0
	else:
		preso_t = 0.0

	var nf_s := 0
	var nr_s := 0
	var n_tr := 0
	for w in wheels:
		if w.front:
			nf_s += 1
		else:
			nr_s += 1
		if _motriz(w):
			n_tr += 1
	var ratio := _ratio(gear)
	var w_mot := rpm * RPM2RAD / ratio if ratio != 0.0 else 0.0     # giro do motor na roda
	var dmax: float = brake_in * MPH_G * P.brake_decel * VehicleData.triple(P.brake_fscale, mu_medio)
	var d_fr: float = P.front_bias * dmax
	for w in wheels:
		var I: float = w.inercia
		var t_mot := clutch * ratio * eng_torque * mult_pot / n_tr if _motriz(w) else 0.0
		var t_frei: float = (d_fr / nf_s if w.front else (dmax - d_fr) / nr_s) * w.r * 1000.0
		var t: float
		if not _motriz(w):
			if w.hit:
				t = I * (v_r * (1.0 + w.slip) / w.r - w.omega) / dt
			else:
				t = _freio_livre(w, maxf(GIRO_LIVRE, t_frei / I), dt)
		elif rear_g >= 1:
			var alvo: float = v_r * (1.0 + w.slip) / w.r
			if preso:
				alvo = w_mot * clutch
			t = I * (alvo - w.omega) / dt
		elif cstate == 3:
			t = I * (w_mot - w.omega) / dt
		else:
			var s_w := -1.0 if w.omega < 0.0 else 1.0
			var liq: float = t_mot - s_w * t_frei
			if absf(liq) > 1e-6:
				var dw: float = liq * dt / I
				t = liq
				if absf(t_mot) < absf(t_frei):
					if absf(w.omega) < absf(dw):
						t = -I * w.omega / dt                    # o freio para a roda
				elif (-1.0 if w_mot < 0.0 else 1.0) == (-1.0 if dw < 0.0 else 1.0) \
						and absf(w_mot - w.omega) < absf(dw):
					t = I * (w_mot - w.omega) / dt               # não passa do motor
			else:
				t = _freio_livre(w, GIRO_LIVRE, dt)
		# 0x2484c8
		w.omega += t * dt / I
		w.spin = fposmod(w.spin + w.omega * dt, TAU)



## 0x2113e0: roda solta perdendo giro a uma taxa a (rad/s²). Como no jogo,
## perto de parar usa giro / dt com sinal (girando pra trás ela dobra antes
## de parar; pra frente para certinho).
func _freio_livre(w: Dictionary, a: float, dt: float) -> float:
	if absf(w.omega) < a * dt:
		a = w.omega / dt
	return w.inercia * a * -(-1.0 if w.omega < 0.0 else 1.0)



## Devolve o torque que passa pela embreagem (lado do motor).
func _gearbox(dt: float, v_f: float, out_rpm: float, auto_ok: bool, forced: bool) -> float:
	var n_g := gears.size() - 1
	var rev_now := gear == -1
	var t2 := thr_cx * thr_cx              # câmbio+0xc = acelerador cru (0x20c7a8)
	var dis: float = P.clutch_dis_rate
	var eng: float = P.clutch_eng_rate
	var rpm_thr: float = P.clutch_rpm_lo
	var plain := (want_rev if not manual else rev_now)
	if not plain:
		dis *= 1.0 + t2 * (P.clutch_thr_mod - 1.0)
		eng *= 1.0 + t2 * (P.clutch_thr_mod - 1.0)
		rpm_thr = lerpf(P.clutch_rpm_lo, P.clutch_rpm_hi, t2)
	var diff := rpm - out_rpm
	var change_time: float = P.manual_time if manual else P.auto_time

	var open_path := false
	var engage := false
	if not manual:
		# 0x2474a0 (AutoManual)
		if P.clutch_dis_rpm < rpm or gear > 1:
			if absf(v_f) < _down_speed(2) and gear > 1:
				open_path = true
			elif want_rev and gear != -1 and shift_to != -1:
				open_path = true
			elif not want_rev and gear == -1 and shift_to == -1:
				open_path = true
			elif forced:
				open_path = true
			elif shift_to != gear:
				_shift_step(dt, dis, change_time, diff)
			elif rpm > rpm_thr:
				engage = true
			elif cstate == 1 or cstate == 3:
				engage = true
			elif thr_cx < 0.01 and absf(v_f) > 5.0 * MPH:
				engage = true
		else:
			open_path = true
	else:
		# 0x2470c0 (Manual)
		if P.clutch_dis_rpm <= rpm and not forced:
			if shift_to != gear:
				_shift_step(dt, dis, change_time, diff)
			elif rpm > rpm_thr or cstate == 1 or cstate == 3:
				engage = true
		else:
			open_path = true

	if open_path:
		cstate = 2
		clutch = maxf(clutch - dis * dt, 0.0)
		if clutch <= 0.0:
			cstate = 0
			if not forced:
				shift_timer = 0.0
				if manual:
					gear = shift_to
				else:
					gear = -1 if want_rev else 1
					shift_to = gear
			shift_flag = false
	elif engage:
		if clutch < 1.0:
			if cstate != 1:
				slip_sign = diff
			cstate = 1
			clutch = minf(clutch + eng * dt, 1.0)
		if clutch > 0.0 and cstate != 3:
			if absf(diff) < P.clutch_lock_diff or signf(diff) != signf(slip_sign):
				cstate = 3
				clutch = 1.0
				shift_flag = false
		# troca automática por velocidade (só com as rodas de tração no chão)
		if cstate == 3 and not manual and not want_rev and auto_ok and gear >= 1:
			var k: float = 1.0 + thr_cx * (P.up_thr_mod - 1.0)
			if v_f > k * _up_speed(gear) and gear < n_g:
				shift_to = gear + 1
				cstate = 2
				shift_flag = true
			elif gear > 1 and v_f < k * _down_speed(gear):
				shift_to = gear - 1
				cstate = 2
				shift_flag = true

	# torque que a embreagem passa (câmbio+0x38 = torque do motor x 0x720, 0x20c7a8)
	var t_m := eng_torque * mult_pot
	if clutch <= 0.0 or gear == 0:
		clutch_t = 0.0
	elif cstate == 3:
		clutch_t = t_m
	elif cstate == 2:
		var cap: float = clutch * P.clutch_max
		clutch_t = 0.0 if t_m <= 0.0 else minf(cap, t_m)
	elif cstate == 1:
		clutch_t = signf(diff) * clutch * P.clutch_max
	return clutch_t



func _shift_step(dt: float, dis: float, change_time: float, diff: float) -> void:
	# embreagem abre; aberta, conta o tempo da troca; aí engata a marcha nova
	if clutch > 0.0:
		clutch -= dis * dt
		if clutch < 0.0:
			clutch = 0.0
			cstate = 0
	else:
		shift_timer += dt
		if shift_timer >= change_time:
			shift_timer = 0.0
			cstate = 1
			slip_sign = diff
			gear = shift_to



## velocidades de troca do jogo (0x246d88), em m/s
func _up_speed(g: int) -> float:
	return P.up_rpm * P.wheel_r * RPM2RAD / (gears[g] * P.final)



func _down_speed(g: int) -> float:
	if g <= 1:
		return 0.0
	if g == 2:
		return maxf(_up_speed(1) * 0.1, _up_speed(1) - P.down_diff[2] * MPH)
	var a := _up_speed(g - 2)
	var b := _up_speed(g - 1)
	return maxf(a + (b - a) * 0.1, b - P.down_diff[g] * MPH)
