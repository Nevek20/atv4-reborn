extends "res://carro/carro_motor.gd"
## Pneus, derrapagem (powerslide e corte da recuperação), arrasto e atrito
## médio do chão (portados do exe; o C++ faz a mesma conta em
## fisica_cpp/src/pneus.cpp). Camada do car.gd: ... carro_motor -> ESTE ->
## carro_rodas -> carro_atv -> carro_dados -> car.gd.


## 0x20d568: médias do atrito (0x780) e do Damping (0x788) das rodas no chão.
## O jogo soma só as rodas com material e divide por todas as rodas no chão
## (roda sem material, -1, puxa a média pra baixo); sem roda no chão, 0. Sem
## terreno vale o material de reserva em todas.
func _material_medio() -> void:
	mu_medio = 0.0
	amort_medio = 0.0
	if grounded == 0:
		return
	for w in wheels:
		if w.hit and (terrain == null or w.mat >= 0):
			mu_medio += w.mu
			amort_medio += w.amort
	mu_medio /= grounded
	amort_medio /= grounded



## 0x20e5e8: tamanho do arrasto (N). Em kN = (Air_drag_coefficient x 0.00065 +
## Damping médio (0x788) x Ground_drag_coefficient x 0.01) x v², nunca mais do
## que para o carro neste passo. Água (veículo+0xae8): média d das
## profundidades das rodas (todas, se d > 0) soma Water_drag_coefficient x
## min(d / Water_drag_max_wheel_depth, 1) x 0.01 x v² (0.1 e 0.5 m nos XMLs:
## na poça do RX01, d ~0.17, ~95 N a 60 km/h, quase nada)
func _arrasto(spd: float, dt: float) -> float:
	var k: float = P.air_drag * 0.65 + amort_medio * P.ground_drag * 10.0
	if agua != null:
		var d := 0.0
		for i in mini(wheels.size(), agua_prof.size()):
			d += agua_prof[i]
		d /= float(wheels.size())
		if d > 0.0:
			var c: float = P.water_drag
			if d < P.water_depth:
				c *= d / P.water_depth
			k += c * 10.0
	return minf(k * spd * spd, mass * spd / dt)



## 0x211b58: altura da força lateral pela inclinação. s = seno da inclinação
## de lado em relação ao chão (|cima do carro (corpo+0xc0) · lateral do chão
## (corpo+0x3e0)|): Lateral_scale_std até o limiar, cai em linha reta até o
## Lateral_scale_at_maximum_roll no máximo. Nos XMLs (buggy e truck) vai de
## 0.09 a 0 entre 3° e 8°: inclinado, a força lateral para de tombar o carro.
## Até out/2026 o remake usava sempre o std (capotava mais que o jogo)
func _h_lat(left: Vector3) -> float:
	var s := absf(global_transform.basis.y.dot(left))
	if s > P.h_lat_s1:
		return P.h_lat_roll
	if s > P.h_lat_s0:
		return P.h_lat + (s - P.h_lat_s0) / (P.h_lat_s1 - P.h_lat_s0) * (P.h_lat_roll - P.h_lat)
	return P.h_lat



func _tires(dt: float, v: Vector3, fwd: Vector3, left: Vector3, n: Vector3, com_w: Vector3,
		h: float, drive: float) -> float:
	var v_f := v.dot(fwd)                   # 0x418
	var v_l := v.dot(left)                  # 0x410 (+ = esquerda)
	var v_p := sqrt(v_f * v_f + v_l * v_l)  # 0x440 velocidade no plano do chão
	var mph := v_p / MPH_G
	var mu := mu_medio                      # 0x780 (_material_medio)
	var yaw := angular_velocity.dot(n)      # + = virando pra esquerda
	var sgn_v := -1.0 if v_f < 0.0 else 1.0
	stf_blend = 0.0

	# ângulo de derrapagem atual (0x6c0): direção da velocidade em relação ao bico
	sideslip = asin(clampf(v_l / v_p, -1.0, 1.0)) if v_p >= 0.316 else 0.0

	# ---- 0x20ede8: curvatura. Subesterço entra como U * v² * 0.001
	var delta: float = steer * VehicleData.sample(steer_curve, mph) * DEG
	# x 0x790 (escala do empinar / endo, 0x213fc8; 1 sem WheeliesAndEndos)
	var kappa: float = delta / ((P.axle_f - P.axle_r) + v_p * v_p * P.understeer_raw * mult_sub * 0.001) * esc_dir
	if absf(v_f) < 0.223472:
		kappa *= absf(v_f) / 0.223472

	# rodas no chão por eixo
	var nf := 0
	var nr := 0
	for w in wheels:
		w.fx = 0.0
		w.fz = 0.0
		if w.hit:
			if w.front:
				nf += 1
			else:
				nr += 1

	# O jogo divide as forças pelo número FIXO de rodas de cada eixo (0x3a0,
	# 0x3a4, 0x3a8), não pelas que estão no chão. Tração e freio só vão pras
	# rodas no chão (a parte da roda no ar some); a força da derrapagem vai pras
	# 4 rodas sempre, no chão ou não.
	var nf_s := 0
	var nr_s := 0
	for w in wheels:
		if w.front:
			nf_s += 1
		else:
			nr_s += 1

	# ---- 0x20e8d8: tração (só rodas motrizes no chão)
	var n_drive := nr_s if REAR_DRIVE else nf_s + nr_s
	if n_drive > 0:
		for w in wheels:
			if w.hit and (not w.front or not REAR_DRIVE):
				w.fz += drive / n_drive

	# ---- 0x20eb98: freio. Desaceleração máxima (mph/s) x escala do chão,
	# nunca mais do que o necessário pra parar neste passo. "Parar" é pela
	# velocidade PREVISTA (0x211e48): a de agora + (tração já somada nas rodas
	# + gravidade e arrasto do 0x1a0) x dt / massa. Assim o freio segura o
	# carro parado contra a tração (o freio automático da largada).
	var brk := brake_in                     # só o pedal (0x390): o jogo não tem freio de mão
	if brk > 0.0 and (nf + nr) > 0:
		var dmax: float = brk * MPH_G * P.brake_decel * VehicleData.triple(P.brake_fscale, mu)
		var f_prev: float = mass * get_gravity().dot(fwd) * gravity_scale
		var spd := v.length()
		if spd > 1e-6:
			f_prev -= _arrasto(spd, dt) * v_f / spd
		for w in wheels:
			f_prev += w.fz
		var v_prev := v_f + f_prev * dt / mass
		var dec: float = -v_prev / dt if absf(v_prev) < dmax * dt else dmax * -signf(v_prev)
		var dec_front: float = P.front_bias * dec
		for w in wheels:
			if not w.hit:
				w.abs = false
				continue
			# o ABS é do pedal (0x390) e lê a patinada medida (0x600)
			if P.abs_on:
				if w.sr < P.abs_eng:
					w.abs = true
				elif w.sr >= P.abs_dis:
					w.abs = false
			if w.abs:
				continue                    # ABS: sem freio nesta roda agora
			if w.front:
				w.fz += mass * dec_front / nf_s
			else:
				w.fz += mass * (dec - dec_front) / nr_s

	# ---- 0x20efa0: derrapagem
	rtc_patinou = false
	var f_cent: float = mass * v_p * v_p * kappa          # força centrípeta pedida
	var ss_deg := absf(sideslip) / DEG
	# alvo de derrapagem: acima de Speed_for_zero_sideslip o bico aponta pra dentro
	# (proporcional à direção); abaixo disso é a geometria do eixo traseiro
	var target := 0.0
	if mph > P.ss_full:
		target = P.ss_max * DEG * -steer
	elif mph > P.ss_zero:
		target = (mph - P.ss_zero) / (P.ss_full - P.ss_zero) * P.ss_max * DEG * -steer
	else:
		if v_p > 1e-6:
			target = asin(clampf(absf(P.axle_r) * kappa, -1.0, 1.0))
		target *= 1.0 - mph / P.ss_zero
		if v_f < 0.0:
			target = -target
	if mph < 5.0:
		target *= mph / 5.0
	target *= esc_dir                                      # 0x790
	var err := target - sideslip
	var w_err := sgn_v * v_p * kappa - yaw                 # falta de giro pra seguir a curva
	var low: bool = mph <= P.ss_zero
	var f_lat := 0.0
	var torque := 0.0
	var f_fwd := 0.0
	# forças externas no plano (gravidade na rampa + tração/freio já somados)
	var g_vec := Vector3.DOWN * 9.81 * gravity_scale * mass
	var sum_x: float = g_vec.dot(left)
	var sum_z: float = g_vec.dot(fwd)
	for w in wheels:
		sum_z += w.fz

	if sideslip * target >= 0.0 or low:
		if absf(sideslip) < absf(target):
			# A) derrapagem crescendo até o alvo
			f_lat = f_cent
			var path := 0.0
			if v_p > 1e-6:
				path = sgn_v * ((v_f * (f_cent + sum_x) - v_l * sum_z) / mass / (v_p * v_p) - yaw)
			var rate: float = VehicleData.fcurve_eval(P.yaw_inc, mu, mph) * DEG
			var acc: float = rate * signf(err) * sgn_v
			var err_deg := absf(err) / DEG
			if signf(path) == signf(err) and err_deg < P.tail_off:
				# chegando no alvo: rampa em cosseno (Increase_tail_off_threshold)
				acc *= (cos((P.tail_off - err_deg) / P.tail_off * PI) + 1.0) * 0.5
				# DAT_00550654 = 1: só com a direção crua e a suavizada do mesmo
				# lado (DAT_00550658 = 10°)
				if steer * steer_cx > 0.0:
					var k := maxf((10.0 - err_deg) / 10.0, 0.0)
					acc = (1.0 - k) * acc + k * (-w_err / dt)
			var step := -acc * dt
			if low:
				var s1 := signf(step + yaw)
				var s2 := signf(steer * sgn_v)
				if s1 == -s2:
					step = w_err
					if absf(yaw) >= 0.5 * DEG:
						step = -0.25 * yaw
			var cap: float = P.yaw_acc * dt
			step = clampf(step, -cap, cap)
			torque = inertia.y * step / dt
		else:
			# B) passou do alvo: segura a velocidade lateral no ângulo alvo
			var corte := _corte_recuperacao(dt, v_f, v_p, yaw)
			var decel: float = VehicleData.triple(P.side_std, mu) * MPH_G
			var vt := tan(target) * absf(v_f)
			var a: float = (vt - v_l) / dt if absf(vt - v_l) < decel * dt else decel * -signf(v_l)
			var f_side := mass * a
			f_fwd = _side_to_fwd(f_side, ss_deg)
			f_lat = f_cent + f_side
			var lim: float = dt * lerpf(VehicleData.fcurve_eval(P.yaw_dec_zero, mu, mph),
				VehicleData.fcurve_eval(P.yaw_dec_full, mu, mph), throttle) * DEG
			torque = inertia.y * clampf(w_err, -lim, lim) / dt
			torque *= 1.0 - corte
	else:
		# C) derrapando pro lado contrário (contra-esterço)
		var fc := f_cent
		fc = 0.0 if ss_deg > 5.0 else fc * (5.0 - ss_deg) / 5.0
		var decel: float = VehicleData.triple(P.side_cs, mu) * MPH_G
		var vv := v_l + fc / mass * dt
		var a: float = -vv / dt if absf(vv) < decel * dt else decel * -signf(vv)
		var f_side := mass * a
		f_fwd = _side_to_fwd(f_side, ss_deg)
		f_lat = fc + f_side
		var rate: float = signf(err) * VehicleData.fcurve_eval(P.yaw_dec_cs, mu, mph) * DEG
		var s := 1.0
		if ss_deg < P.cs_scale_ss:
			s = (ss_deg / P.cs_scale_ss) * (ss_deg / P.cs_scale_ss)
		s *= throttle
		var cap: float = P.yaw_acc * ((1.0 - s) + s * P.cs_scale)
		rate = clampf(rate, -cap, cap)
		if v_f < 0.0:
			rate = -rate
		torque = inertia.y * -rate
		torque *= 1.0 - _corte_recuperacao(dt, v_f, v_p, yaw)

	torque *= esc_dir                                      # 0x790
	# divide força lateral e torque entre os eixos (estática de bicicleta)
	var a_f: float = P.axle_f
	var b_r: float = P.axle_r
	var span := a_f - b_r
	if v_f < 0.0:
		f_fwd = 0.0
	var n_all := nf_s + nr_s
	for w in wheels:
		if w.front:
			w.fx += (-b_r / span) * (f_lat + torque / -b_r) / nf_s
		else:
			w.fx += (a_f / span) * (f_lat - torque / a_f) / nr_s
		w.fz += f_fwd / n_all

	# ---- 0x20cea0 -> 0x214610: powerslide (antes da elipse)
	_powerslide(dt, v_p)

	# ---- 0x2101e0: elipse de atrito por roda
	var lat_dem := 0.0
	var lat_got := 0.0
	for w in wheels:
		var e: Dictionary = P.ell_FrontWheels if w.front else P.ell_RearWheels
		# a elipse usa o atrito da própria roda, no máximo 1 (0x2101e0), e
		# desliga com atrito >= Disabling_friction
		var mu_w: float = minf(w.mu, 1.0)
		var W: float = w.grip * VehicleData.triple(e.w, mu_w) * P.width_scale * 1000.0
		var H: float = w.grip * VehicleData.triple(e.h, mu_w) * P.height_scale * 1000.0
		if w.mu >= P.ell_disable:
			W = INF
			H = INF
		var fx: float = w.fx
		var fz: float = w.fz
		var clamped := false
		if absf(fx) < 0.01:
			if absf(fz) > H:
				w.fz = fz * H / absf(fz)
				clamped = true
		elif absf(fz) < 0.01:
			if absf(fx) > W:
				w.fx = fx * W / absf(fx)
				clamped = true
		else:
			var t := fz / fx
			var lim := 1.0 / sqrt(1.0 / (W * W) + t * t / (H * H))
			if lim < absf(fx):
				var k := lim / absf(fx)
				w.fx = fx * k
				w.fz = fz * k
				clamped = true
		var min_scale: float = VehicleData.triple(e.ms, mu_w)
		if _motriz(w) and (ps_estado == 1 or ps_estado == 2):
			min_scale *= P.ps_ellipse          # powerslide: elipse de trás encolhe mais
		w.sat = clamped
		lat_dem += absf(fx)
		lat_got += absf(w.fx)
		if clamped:
			w.grip = maxf(w.grip - e.shrink * dt, min_scale)
		else:
			w.grip = minf(w.grip + e.recover * dt, 1.0)


	# ---- 0x2101e0: patinada de cada roda (0x610). Roda saturada na elipse:
	# empurrando pra frente, cresce (Growth_rate_during_wheel_spin) até onde o
	# motor consegue girar; freando (força contra o movimento, pedal > 0.1),
	# desce (Growth_rate_during_wheel_lock) até -1 (travada). Roda dentro da
	# elipse: volta pra 0 (Recovery_rate_during_wheel_spin / _lock).
	var lim_slip := -INF                    # sem marcha ou parado: não cresce
	if absf(_ratio(gear)) > 1e-6 and absf(v_f) > 0.5:
		# giro de referência do jogo: o máximo da curva do motor (9000); virando
		# forte abaixo de 40 mph, 95% do limitador
		var ref_rpm: float = drive_curve["max"]
		if absf(steer) > 0.5 and absf(v_f) < 40.0 * MPH:
			ref_rpm = P.lim_on * 0.95
		lim_slip = minf(ref_rpm * RPM2RAD * P.wheel_r / (absf(_ratio(gear)) * absf(v_f)) - 1.0, P.slip_max)
	drive_slip = -INF
	for w in wheels:
		if w.sat:
			var fl: float = w.fz * v_f
			if fl > 1e-6:
				if lim_slip > -INF:
					w.slip = minf(w.slip + P.slip_grow * dt, lim_slip)
			elif fl < -1e-6 and brake_in > 0.1:
				w.slip = maxf(w.slip - P.lock_grow * dt, -1.0)
		elif w.slip < 0.0:
			w.slip = minf(w.slip + P.lock_recover * dt, 0.0)
		elif not rtc_patinou:
			w.slip = maxf(w.slip - P.slip_recover * dt, 0.0)
		if not w.front or not REAR_DRIVE:
			drive_slip = maxf(drive_slip, w.slip)

	# ---- 0x210908: roda travando (pela patinada medida, 0x600). A força da
	# roda (mesmo tamanho) vira contra o deslize do contato: velocidade do
	# corpo com a frente trocada por -v_f * patinada (0x630, 0x20df58)
	if v_p > TRAVA_MPH * MPH_G:
		var v_up := v.dot(n)
		for w in wheels:
			if w.abs:
				continue
			var f := 0.0
			if w.sr < TRAVA_FIM:
				f = 1.0
			elif w.sr < TRAVA_INI:
				f = (w.sr - TRAVA_INI) / (TRAVA_FIM - TRAVA_INI)
			if f <= 0.0:
				continue
			var fv := Vector3(w.fx, 0.0, w.fz)
			var tam := fv.length()
			var desl := Vector3(v_l, v_up, -v_f * w.sr)
			if tam < 1e-6 or desl.length() < 1e-6:
				continue
			var fh := fv / tam
			var contra := -desl.normalized()
			var d := contra
			if f < 1.0:
				d = fh * (1.0 - f) + contra * f
				if d.length() > 1e-6:
					d = d.normalized()
				else:
					d = fh if f < 0.5 else contra
			w.fx = d.x * tam
			w.fz = d.z * tam

	# ---- 0x210ce0: limite da velocidade de derrapagem. Com as forças que
	# sobraram depois da elipse, calcula quão rápido o ângulo de derrapagem vai
	# mudar (curva da trajetória - giro do carro). Se passar do máximo do XML
	# (MaximumRate), o jogo mexe direto no giro do carro. É isso que segura o
	# carro de rodar quando a traseira solta.
	if grounded > 0:
		var sx := 0.0
		var sz := 0.0
		for w in wheels:
			sx += w.fx
			sz += w.fz
		var yaw_now := angular_velocity.dot(n)
		var beta_rate: float = -yaw_now * sgn_v
		if v_p > 1e-6:
			beta_rate = ((v_f * sx - v_l * sz) / mass / (v_p * v_p) - yaw_now) * sgn_v
		# baixa velocidade: o giro não passa de v / distância até a roda da frente
		if v_f > 0.0 and v_p < 30.0 * MPH_G and steer != 0.0 and yaw_now * steer > 0.0:
			var fw: Dictionary = wheels[0] if steer > 0.0 else wheels[1]
			var r_fw := Vector3(fw.px, 0.0, fw.pz) - Vector3(center_of_mass.x, 0.0, center_of_mass.z)
			var dir_loc := Vector3(v_l, 0.0, v_f).normalized()
			if dir_loc.dot(r_fw.normalized()) < 0.8660254:
				var cap_w: float = v_p / r_fw.length()
				if absf(yaw_now) > cap_w:
					angular_velocity += n * (signf(steer) * cap_w - yaw_now)
					yaw_now = signf(steer) * cap_w
		if absf(v_f) > 2.0:
			var ss_d: float = absf(sideslip) / DEG
			var growing: bool = beta_rate * sideslip > 0.0
			var mr: float = VehicleData.fcurve_eval(P.ss_rate_inc if growing else P.ss_rate_dec, mu, ss_d)
			# powerslide: mistura com a curva própria pela quantidade x escala
			var a_ps := ps_qtd * ps_esc
			if a_ps > 0.0 and growing:
				mr = (1.0 - a_ps) * mr + a_ps * VehicleData.sample(ps_rate, ss_d)
			if absf(beta_rate) > mr * DEG:
				var ex: float = beta_rate - signf(beta_rate) * mr * DEG
				if ex * yaw_now > 0.0:
					ex = 0.0
				elif absf(yaw_now) < absf(ex):
					ex = -yaw_now
				if absf(v_f) < 20.0:
					ex *= (absf(v_f) - 2.0) / 18.0
				if ex != 0.0:
					angular_velocity += n * (sgn_v * ex)

	# ---- 0x211b58: aplica as forças de cada roda. O jogo põe a força no meio
	# do eixo dela (na linha do carro), numa altura = soma das alturas do contato
	# das rodas desse eixo (em relação ao CoM) x a escala do XML. É daí que sai a
	# guinada (eixo da frente x eixo de trás) e o quanto o carro afunda/agacha.
	var sum_f := 0.0
	var sum_r := 0.0
	for w in wheels:
		var hy: float = w.y0 + w.x - w.r - center_of_mass.y
		if w.front:
			sum_f += hy
		else:
			sum_r += hy
	var hl: float = stf_blend * P.h_long_stf + (1.0 - stf_blend) * P.h_long
	var h_lat := _h_lat(left)
	var base := com_w - global_position
	var lat_sum := 0.0
	for w in wheels:
		var az: float = P.axle_f if w.front else P.axle_r
		var sy: float = sum_f if w.front else sum_r
		if w.fx != 0.0:
			if lateral_game:
				apply_force(left * w.fx, base + n * (sy * h_lat) + fwd * az)
			else:
				lat_sum += w.fx
		if w.fz != 0.0:
			apply_force(fwd * w.fz, base + n * (sy * hl) + fwd * az)
	if not lateral_game:
		# modo antigo (remendo da parte 1): lateral toda no CoM e a guinada que o
		# jogo pediu aplicada direto, cortada na proporção que a elipse cortou
		var keep := 1.0 if lat_dem < 1.0 else lat_got / lat_dem
		apply_force(left * lat_sum, base + n * (sum_r * h_lat))
		apply_torque(n * torque * keep)

	# atrito interno (só sem acelerar): o carro perde velocidade sozinho
	var f_int := 0.0
	if throttle < 0.05 and absf(v_f) > 0.1:
		# 0x20e5e8: abaixo da velocidade mínima vale a desaceleração mínima
		var k2 := clampf((absf(mph) - P.ifd_lo_speed) / (P.ifd_hi_speed - P.ifd_lo_speed), 0.0, 1.0)
		var dec2: float = lerpf(P.ifd_lo, P.ifd_hi, k2) * MPH
		f_int = -sgn_v * minf(dec2 * mass, mass * absf(v_f) / dt)
		apply_central_force(fwd * f_int)
	# forças pra frente deste passo (0x5c8 das rodas + o resto), pra 0x211e48
	for w in wheels:
		f_int += w.fz
	return f_int



## Modelo anterior (palpites meus), mantido pra comparar com o portado.
## Tecla P alterna entre os dois.
func _tires_legacy(dt: float, v: Vector3, fwd: Vector3, left: Vector3, ground_n: Vector3,
		com_w: Vector3, h: float, drive: float, handbrake: bool) -> void:
	var v_f := v.dot(fwd)
	var v_l := v.dot(left)
	var spd := v.length()
	var spd_mph := spd / MPH
	var front_g := 0
	var rear_g := 0
	for w in wheels:
		if w.hit:
			if w.front:
				front_g += 1
			else:
				rear_g += 1
	var frac_f := front_g * 0.5
	var frac_r := rear_g * 0.5
	var cap_long: float = P.ell_h_f * frac_f + P.ell_h_r * frac_r
	var cap_drive: float = P.ell_h_r * frac_r if REAR_DRIVE else cap_long
	var cap_lat: float = P.ell_w_f * frac_f + P.ell_w_r * frac_r * (P.ps_ellipse * 0.6 if handbrake else 1.0)
	var f_long := clampf(drive, -cap_drive, cap_drive)
	var brk := brake_in if not handbrake else maxf(brake_in, 0.4)
	if brk > 0.0:
		var fb: float = P.brake_decel * MPH * mass * brk
		fb = minf(fb, mass * absf(v_f) / dt)
		f_long -= signf(v_f) * fb
	var f_lat := -mass * v_l / dt
	var lat_max: float = P.legacy_side_decel * mass * (grounded / 4.0)
	f_lat = clampf(f_lat, -lat_max, lat_max)
	var ex := f_long / maxf(cap_long, 1.0)
	var ey := f_lat / maxf(cap_lat, 1.0)
	var e := sqrt(ex * ex + ey * ey)
	if e > 1.0:
		f_long /= e
		f_lat /= e
	var ss_l := atan2(-v_l, absf(v_f)) if spd > 1.0 else 0.0
	sideslip = -ss_l
	var ss := absf(ss_l)
	var stf_min := deg_to_rad(P.side_to_fwd_min)
	var stf_max := deg_to_rad(P.side_to_fwd_max)
	if throttle > 0.0 and ss > stf_min and v_f > 0.0:
		var k := clampf((ss - stf_min) / (stf_max - stf_min), 0.0, 1.0)
		f_long += absf(f_lat) * P.side_to_fwd * k * throttle
	if throttle < 0.05 and absf(v_f) > 0.1:
		var k2 := clampf((spd_mph - P.ifd_lo_speed) / (P.ifd_hi_speed - P.ifd_lo_speed), 0.0, 1.0)
		var dec: float = lerpf(P.ifd_lo, P.ifd_hi, k2) * MPH
		dec *= clampf(spd_mph / P.ifd_lo_speed, 0.3, 1.0)
		f_long -= signf(v_f) * minf(dec * mass, mass * absf(v_f) / dt)
	apply_force(fwd * f_long, com_w - ground_n * h * P.h_long - global_position)
	apply_force(left * f_lat, com_w - ground_n * h * _h_lat(left) - global_position)

	var ang: float = deg_to_rad(VehicleData.sample(steer_curve, spd_mph)) * steer
	var yaw_target: float = v_f * ang / (P.wheelbase + P.understeer * v_f * v_f)
	var yaw_rate := angular_velocity.dot(ground_n)
	var acc_max: float = P.yaw_acc
	if spd > 2.0 and v_f > 0.0:
		var ss_lim: float = deg_to_rad(P.ss_max) * clampf((spd_mph - P.ss_zero) / (P.ss_full - P.ss_zero), 0.0, 1.0)
		var w_path := (f_lat / mass) / maxf(v_f, 1.0)
		var s_deg := rad_to_deg(ss)
		var dir := signf(yaw_target)
		if dir != 0.0:
			var into := ss_l * dir
			var into_deg := rad_to_deg(maxf(into, 0.0))
			var rate: float
			if handbrake:
				rate = deg_to_rad(VehicleData.sample(ps_rate, into_deg) * VehicleData.sample(ps_scale, spd_mph))
			else:
				rate = deg_to_rad(lerpf(VehicleData.sample(rate_inc_min, into_deg), VehicleData.sample(rate_inc_max, into_deg), mu_t)) * lerpf(1.0, 0.65, 0.5)
				if into > ss_lim:
					rate *= clampf(1.0 - (into - ss_lim) / (deg_to_rad(P.tail_off) * 0.65), 0.0, 1.0)
			var allowed := maxf(0.0, w_path * dir + rate)
			yaw_target = dir * minf(absf(yaw_target), allowed)
		if ss > 0.01:
			var sg := signf(ss_l)
			var dec_rate := deg_to_rad(lerpf(VehicleData.sample(rate_dec_min, s_deg), VehicleData.sample(rate_dec_max, s_deg), mu_t))
			if sg * yaw_target < sg * w_path - dec_rate:
				yaw_target = w_path - sg * dec_rate
		var dw0 := yaw_target - yaw_rate
		if signf(dw0) == signf(ss_l) and ss > 0.01:
			acc_max = minf(acc_max, deg_to_rad(lerpf(VehicleData.sample(ss_inc_min, spd_mph), VehicleData.sample(ss_inc_curve, spd_mph), mu_t)))
		elif ss > 0.01:
			var dz := lerpf(VehicleData.sample(ss_dec_zero_min, spd_mph), VehicleData.sample(ss_dec_zero, spd_mph), mu_t)
			var df := lerpf(VehicleData.sample(ss_dec_full_min, spd_mph), VehicleData.sample(ss_dec_full, spd_mph), mu_t)
			acc_max = minf(acc_max, deg_to_rad(lerpf(dz, df, throttle)))
	var step := clampf(yaw_target - yaw_rate, -acc_max * dt, acc_max * dt)
	apply_torque(ground_n * inertia.y * step / dt * (grounded / 4.0))



## 0x214610: powerslide ("Clutch Turn" do treino: "tap ... to initiate a
## clutch turn"). Só com Powerslide/Growth_rate > 0 (todos os buggies).
##  0 nada: virando (direção suavizada != 0), acelerando e a embreagem
##    SOLTANDO (menor que no passo anterior) -> 1;
##  1 crescendo: quantidade += Growth_rate x dt até 1 (-> 2); apertou a
##    embreagem de novo ou soltou o acelerador -> 3;
##  2 ativo: apertou a embreagem de novo -> 0 (a quantidade fica); soltou o
##    acelerador ou contra-esterçou (direção x derrapagem >= 0) -> 3;
##  3 sumindo: quantidade -= Decay_rate x dt até 0 (-> 0).
## Mais de Maximum_air_time no ar zera tudo. Em 1 e 2 a elipse das rodas de
## tração vai pro mínimo dela x Scale_of_min_friction_ellipse_scale. A
## quantidade x Scale_vs_speed (0x748) mistura a curva de taxa de derrapagem
## (0x210ce0). Decay_drive_force_scale e Decay_boost_acceleration (estado 3)
## são 1 e 0 nos buggies: sem efeito, não portados.
func _powerslide(dt: float, v_p: float) -> void:
	if air_time > P.ps_air:
		ps_qtd = 0.0
		ps_estado = 0
	elif ps_estado == 0:
		if absf(steer) > 0.0 and throttle > 0.0 and emb_in < ps_emb_ant:
			ps_estado = 1
	elif ps_estado == 1:
		if ps_emb_ant < emb_in or throttle == 0.0:
			ps_estado = 3
		else:
			ps_qtd += P.ps_growth * dt
			if ps_qtd > 1.0:
				ps_qtd = 1.0
				ps_estado = 2
	elif ps_estado == 2:
		# direção e derrapagem têm o sinal trocado nos dois no remake: o produto é o do jogo
		if ps_emb_ant < emb_in:
			ps_estado = 0
		elif throttle == 0.0 or steer * sideslip >= 0.0:
			ps_estado = 3
	elif ps_estado == 3:
		ps_qtd -= P.ps_decay * dt
		if ps_qtd < 0.0:
			ps_qtd = 0.0
			ps_estado = 0
	ps_esc = VehicleData.sample(ps_scale, v_p / MPH_G)
	ps_emb_ant = emb_in
	if ps_estado == 1 or ps_estado == 2:
		for w in wheels:
			if _motriz(w):
				var e: Dictionary = P.ell_FrontWheels if w.front else P.ell_RearWheels
				w.grip = VehicleData.triple(e.ms, minf(w.mu, 1.0)) * P.ps_ellipse



## 0x2120c0 (Sideslip/RecoveryTorqueCutting): quanto do torque que ENDIREITA
## o carro (modos B e C do 0x20efa0) é cortado, 0 a 1. Com Steering_dependent,
## passou do Threshold_angle (12°) e o volante está pra dentro da curva (sinal
## contrário ao da derrapagem) ou solto, o corte é o acelerador suavizado: no
## fundo, o carro NÃO volta sozinho. Contra-esterçando, o corte cai com o
## volante (1 - |volante|, o Maximum_cut dos buggies é 0). Volante solto e o
## carro girando mais rápido que v / (distância da roda FL ao CoM): rodando,
## sem corte. Com corte > 0.01 a patinada de cada roda sobe (Growth_rate da
## SlipRatio) até Maximum_increased_*_slip_ratio x corte (trás 0.2, frente 0).
func _corte_recuperacao(dt: float, v_f: float, v_p: float, yaw: float) -> float:
	if not P.rtc_on or v_p / MPH_G <= P.ss_zero or v_f <= 0.0:
		return 0.0
	var ang := absf(sideslip) / DEG
	var mph_f := v_f / MPH_G
	var th: float = VehicleData.sample(rtc_th, mph_f)
	var mx: float = VehicleData.sample(rtc_max, mph_f)
	var cut: float = VehicleData.sample(rtc_cut, mph_f)
	if mx - th < 0.1:
		mx = th + 0.1
	var f := 0.0
	if ang > mx:
		f = cut * throttle
	elif ang > th:
		f = (ang - th) / (mx - th) * cut * throttle
	var rodando := false
	if P.rtc_steer and ang > th:
		# direção e derrapagem têm o sinal trocado nos dois no remake: o produto é o do jogo
		if steer * sideslip < 0.0 or absf(steer) < 1e-6:
			if absf(steer) < 1e-6:
				var fl: Dictionary = wheels[jit_order[0]]
				var r := Vector2(fl.px - center_of_mass.x, fl.pz - center_of_mass.z).length()
				rodando = v_p / r < absf(yaw)
			f = throttle
		else:
			f = (f - 1.0) * absf(steer) + 1.0
	if f > 0.01:
		for w in wheels:
			var lim: float = minf((P.rtc_front if w.front else P.rtc_rear) * f, P.slip_max)
			if w.slip > -0.1 and w.slip < lim:
				rtc_patinou = true
				w.slip = minf(w.slip + P.slip_grow * dt, lim)
	return 0.0 if rodando else f



func _side_to_fwd(f_side: float, ss_deg: float) -> float:
	# parte da desaceleração lateral vira aceleração pra frente (com acelerador)
	var frac := 0.0
	if ss_deg > P.side_to_fwd_max:
		frac = 1.0
	elif ss_deg > P.side_to_fwd_min:
		frac = (ss_deg - P.side_to_fwd_min) / (P.side_to_fwd_max - P.side_to_fwd_min)
	if frac <= 0.0:
		return 0.0
	# no powerslide (qualquer estado) vale o Side_deceleration_to_fwd dele
	var k: float = P.side_to_fwd if ps_estado == 0 else P.ps_side_to_fwd
	stf_blend = throttle * frac * k     # 0x474: muda a altura da força longitudinal
	return throttle * absf(f_side) * frac * k
