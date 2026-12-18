extends "res://carro/camadas/carro_atv.gd"
## Leitura dos dados do jogo: peças (pecas.json), vehicles.xml, a física do
## XML do veículo (P), o arquivo de pontos, e a ponte com o C++ (p_mudou,
## liga_cpp).
## Camadas do car.gd, de baixo pra cima (uma só chama as de baixo): carro_base,
## carro_materiais, carro_rodas_visual, carro_cabine, carro_modelo,
## carro_efeitos, carro_motor, carro_pneus, carro_rodas, carro_atv,
## carro_dados, car.gd.


## pecas.json (tools/gerar_buggies.py): modelo, peças e rodas do carro
func _load_pecas() -> void:
	var p := asset_dir.path_join("pecas.json")
	if asset_dir == "" or not FileAccess.file_exists(p):
		return
	pecas = JSON.parse_string(FileAccess.get_file_as_string(p))
	if pecas == null:
		pecas = {}
		return
	if not pecas.has("volante") and VOLANTE_SEM_MODELO.has(chave()):
		pecas["volante"] = VOLANTE_SEM_MODELO[chave()]
	_aplicar_chassi()
	var pc: Dictionary = pecas.get("pecas", {})
	if model_path == "" and pc.has("Body"):
		model_path = asset_dir.path_join(pc.Body)
	var rd: Dictionary = pecas.get("rodas", {})
	# pneu comprado (oficina, Upgrade): a roda inteira TYRE_<pneu>_<tamanho>
	# do jogo. De fábrica (DIRT_BUDGET) o jogo põe a TYRE_GENERIC (RAM: sem
	# cravos); aqui vai a TYRE_DIRT_BUDGET com cravos, a da tela de seleção
	# (melhoria NOSSA, DIRT_BUDGET_CRAVOS; sem ela no pecas.json, a genérica)
	var pn: Dictionary = pecas.get("pneus", {})
	var tire := String(pecas_escolhidas.get("Tire", ""))
	if tire == "" and DIRT_BUDGET_CRAVOS:
		tire = "DIRT_BUDGET"            # o de fábrica dos 48 (vehicles.xml DefaultConfig)
	if tire == "DIRT_BUDGET" and not DIRT_BUDGET_CRAVOS:
		tire = ""
	if pn.has(tire):
		rd = pn[tire]
	if wheel_front_file == "" and rd.has("FrontWheel"):
		wheel_front_file = asset_dir.path_join(rd.FrontWheel).simplify_path()
	if wheel_rear_file == "" and rd.has("RearWheel"):
		wheel_rear_file = asset_dir.path_join(rd.RearWheel).simplify_path()


## ATV (NOSSO, chassi_escolha): o chassi escolhido na oficina (Upgrade,
## linha Chassi) troca as peças do quadro pelas dele (pecas.json "chassis_atv",
## os 8 do catálogo; os 10 ATVs só usam o 01 e o 02) e os pontos dele entram
## por cima dos de fábrica (_pontos_chassi)
func _aplicar_chassi() -> void:
	pontos_chassi = ""
	corpo_fabrica = ""
	var ch := String(pecas_escolhidas.get("Chassis", ""))
	var lista: Dictionary = pecas.get("chassis_atv", {})
	if not lista.has(ch) or not _tem("chassi_escolha"):
		return
	var pc: Dictionary = pecas.get("pecas", {})
	if pc.has("Body"):
		corpo_fabrica = asset_dir.path_join(pc.Body)
	for pos: String in lista[ch].pecas:
		pc[pos] = lista[ch].pecas[pos]
	pontos_chassi = asset_dir.path_join(lista[ch].pontos).simplify_path()


## pontos do chassi escolhido por cima dos de fábrica. As rodas (WHEEL_*,
## física) ficam as de fábrica (nos 03 a 08 mudam menos de 5 mm), e o que o
## chassi antigo não tem (A_FRAME_FRONT_* e A_FRAME_END_*, a balança da
## frente do formato novo) também. O ARSE fica o de fábrica: o banco é a
## carenagem do ATV, que não troca com o chassi (no ARSE do 06 o piloto ia
## 18 cm pra trás, em cima do para-lama, de braço esticado; o Matheus: "pq o
## personagem ta tão pra tras?"). O do chassi vira ARSE_CHASSI: marca o motor
## dele (motor_treme.cofre_atv)
func _pontos_chassi(pts: Dictionary) -> void:
	var rot_fab := points_rot
	var novos := _load_points(pontos_chassi)
	var rot_novos := points_rot
	points_rot = rot_fab
	for k: String in novos:
		if k.begins_with("WHEEL_"):
			continue
		if k == "ARSE" and pts.has("ARSE"):
			pts["ARSE_CHASSI"] = novos[k]
			continue
		pts[k] = novos[k]
		points_rot[k] = rot_novos.get(k, Basis())


func _load_tuning() -> void:
	if not FileAccess.file_exists("res://data/vehicles.xml"):
		return
	var t := VehicleData.factory_tuning("res://data/vehicles.xml", "res://data/upgrades.xml",
		vehicle_id, pecas_escolhidas, _tem("atv_marchas"))
	TUNE_ENGINE = t.engine
	pneu = String(t.config.get("Tire", pneu))
	TUNE_BRAKE = t.brake
	TUNE_SUSP = t.susp
	TUNE_UNDERSTEER = t.understeer
	TUNE_FINAL = t.final
	TUNE_SHIFT = t.shift
	TUNE_MASS = t.mass
	TUNE_SPRING = t.spring
	TUNE_DAMPING = t.damping
	TUNE_GEARS = t.gears
	TUNE_FRONT_BIAS = t.front_bias
	for k in tune_override:
		if String(k) == "tire":
			pneu = String(tune_override[k])     # classe do pneu (override de atrito do chão)
		else:
			set("TUNE_" + String(k).to_upper(), tune_override[k])



func _load_physics() -> void:
	_load_tuning()
	var d = VehicleData.new()
	d.load_files(data_files)
	if vehicle_id.begins_with("ATV") and _tem("atv_marchas"):
		d.marchas_atv()          # NOSSO: marchas ajustáveis (no jogo são fixas)

	mass = d.tuned("RigidBody", "Mass", TUNE_MASS) * 1000.0
	var bw := d.f("RigidBody", "Inertia_dimensions_width", 2.0)
	var bh := d.f("RigidBody", "Inertia_dimensions_height", 1.5)
	var bl := d.f("RigidBody", "Inertia_dimensions_length", 4.0)
	inertia = Vector3(bh * bh + bl * bl, bw * bw + bl * bl, bw * bw + bh * bh) * mass / 12.0
	P.ang_res = Vector3(d.f("RigidBody/Angular_resistance_3d", "X", 1.0),
		d.f("RigidBody/Angular_resistance_3d", "Y", 0.1),
		d.f("RigidBody/Angular_resistance_3d", "Z", 2.5))
	var pm := PhysicsMaterial.new()
	pm.friction = d.f("RigidBody", "Friction", 0.2)
	pm.bounce = d.f("RigidBody", "Restitution", 0.2)
	physics_material_override = pm
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.0
	continuous_cd = true

	var com := Vector3(d.f("Stability/General/Centre_of_mass", "X"),
		d.f("Stability/General/Centre_of_mass", "Y", 0.6),
		d.f("Stability/General/Centre_of_mass", "Z"))
	# o centro de massa do XML está nas coordenadas do modelo (no jogo, a origem
	# do modelo fica em corpo - CoM, 0x20ca88); aqui o modelo foi deslocado
	# por model_offset, então o CoM anda junto (e passa pro frame do Godot)
	com = corpo(com)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = com

	# motor
	P.idle = d.f("Engine", "Idle_rpm", 1000.0)
	P.lim_on = d.tuned("Engine", "Rev_limiter_engage_rpm", TUNE_ENGINE)
	P.max_rpm = d.tuned("Engine", "Max_rpm", TUNE_ENGINE)   # só o HUD (MAXREVS do conta-giros, motor+0xc)
	P.lim_off = d.tuned("Engine", "Rev_limiter_disengage_rpm", TUNE_ENGINE)
	P.lim_rate_on = d.f("Engine", "Rev_limiter_engage_rate", 15.0)
	P.lim_rate_off = d.f("Engine", "Rev_limiter_disengage_rate", 15.0)
	P.eng_inertia = d.tuned("Engine", "Inertia", TUNE_ENGINE) * 1000.0   # N·m por (rpm/s)
	P.drive_scale = d.tuned("Engine", "Drive_torque", TUNE_ENGINE) * 1000.0
	P.fric_scale = d.tuned("Engine", "Friction_torque", TUNE_ENGINE) * 1000.0
	drive_curve = d.curve("Engine/Drive_torque_vs_rpm")
	fric_curve = d.curve("Engine/Friction_torque_vs_rpm")

	# câmbio
	var n := int(d.f("Gearbox", "Number_of_forward_gears", 5))
	gears.resize(n + 1)
	for g in range(1, n + 1):
		gears[g] = d.tuned("Gearbox/Ratios", "Gear_%d" % g, TUNE_GEARS[g - 1])
	P.gear_r = d.f("Gearbox/Ratios", "Gear_R", -15.0)
	P.final = d.tuned("Gearbox/Ratios", "Final_drive", TUNE_FINAL)
	P.up_rpm = d.f("Gearbox/AutoManual", "Change_up_rpm", 7000.0)
	var dd := PackedFloat32Array()
	dd.resize(n + 1)
	for g in range(2, n + 1):
		dd[g] = d.f("Gearbox/AutoManual", "Change_down_speed_difference_gear_%d" % g, 10.0)
	P.down_diff = dd
	P.clutch_dis_rate = d.f("Gearbox/AutoManual", "Clutch_disengagement_rate", 10.0)
	P.clutch_eng_rate = d.f("Gearbox/AutoManual", "Clutch_engagement_rate", 2.0)
	P.clutch_thr_mod = d.f("Gearbox/AutoManual", "Clutch_rate_throttle_modifier", 1.0)
	P.clutch_dis_rpm = d.f("Gearbox/AutoManual", "Clutch_disengagement_rpm", 1050.0)
	# ClutchTorque vem das peças de motor (mesma soma do torque), não do Clutch_Level:
	# no save state do Renegade a embreagem vale 0.6127 = lerp(0.445, 0.652, 0.81)
	P.clutch_max = d.tuned("Gearbox/AutoManual", "Maximum_clutch_torque", TUNE_ENGINE) * 1000.0
	P.clutch_rpm_lo = d.f("Gearbox/AutoManual", "Clutch_engagement_rpm_no_throttle", 1000.0)
	P.clutch_rpm_hi = d.f("Gearbox/AutoManual", "Clutch_engagement_rpm_full_throttle", 1000.0)
	P.clutch_lock_diff = d.f("Gearbox/AutoManual", "Clutch_lock_rpm_difference", 100.0)
	P.up_thr_mod = d.f("Gearbox/AutoManual", "Change_rpm_throttle_modifier", 1.0)
	P.auto_time = d.tuned("Gearbox/AutoManual", "Change_time", TUNE_SHIFT)
	P.manual_time = d.tuned("Gearbox/Manual", "Change_time", TUNE_SHIFT)

	# comandos (taxas de subida/descida do acelerador, freio e direção)
	P.thr_up = d.f("InputRates/Throttle", "Digital_increase_rate", 2.0)
	P.thr_down = d.f("InputRates/Throttle", "Digital_decrease_rate", 2.0)
	P.brk_up = d.f("InputRates/Footbrake", "Digital_increase_rate", 2.0)
	P.brk_down = d.f("InputRates/Footbrake", "Digital_decrease_rate", 2.0)
	P.st_up = d.f("InputRates/Steer", "Digital_increase_rate", 6.0)
	P.st_down = d.f("InputRates/Steer", "Digital_decrease_rate", 4.0)
	P.st_opp = d.f("InputRates/Steer", "Digital_opposite_rate", 6.0)
	P.st_damp = d.f("InputRates/Steer", "Digital_damp_increase_rate", 0.0)   # "true" = 1
	P.pt_up = d.f("InputRates/Pitch", "Digital_increase_rate", 4.0)
	P.pt_down = d.f("InputRates/Pitch", "Digital_decrease_rate", 4.0)
	P.pt_opp = d.f("InputRates/Pitch", "Digital_opposite_rate", 4.0)
	P.pt_damp = d.f("InputRates/Pitch", "Digital_damp_increase_rate", 0.0)

	# arrasto e freio
	P.air_drag = d.f("Misc", "Air_drag_coefficient", 1.0)
	P.ground_drag = d.f("Misc", "Ground_drag_coefficient", 2.0)
	P.water_drag = d.f("Misc", "Water_drag_coefficient", 0.1)
	P.water_depth = d.f("Misc", "Water_drag_max_wheel_depth", 0.5)
	P.ifd_lo_speed = d.f("Misc", "Internal_friction_drag_lower_speed", 5.0)
	P.ifd_hi_speed = d.f("Misc", "Internal_friction_drag_upper_speed", 80.0)
	P.ifd_lo = d.f("Misc", "Internal_friction_drag_lower_speed_decel", 3.0)
	P.ifd_hi = d.f("Misc", "Internal_friction_drag_upper_speed_decel", 5.0)
	P.brake_decel = d.tuned("Footbrake", "Maximum_deceleration", TUNE_BRAKE)
	P.rev_cut = d.f("ReverseSpeedLimit", "Drive_cut_speed_threshold", 25.0)
	P.rev_limit = d.f("ReverseSpeedLimit", "Speed_limit", 30.0)

	# elipse de atrito por eixo (kN -> N)
	var ws := d.tuned("FrictionEllipse", "Width_scale", 0.0)
	var hs := d.tuned("FrictionEllipse", "Height_scale", 0.0)
	P.ell_w_f = d.f("FrictionEllipse/FrontWheels/HalfWidth", "Maximum_friction_half_width", 10.0) * ws * 1000.0
	P.ell_w_r = d.f("FrictionEllipse/RearWheels/HalfWidth", "Maximum_friction_half_width", 10.0) * ws * 1000.0
	P.ell_h_f = d.f("FrictionEllipse/FrontWheels/HalfHeight", "Maximum_friction_half_height", 5.0) * hs * 1000.0
	P.ell_h_r = d.f("FrictionEllipse/RearWheels/HalfHeight", "Maximum_friction_half_height", 5.0) * hs * 1000.0

	# direção
	steer_curve = d.curve("BasicSteering/Angle_vs_speed")
	P.vis_steer = deg_to_rad(d.f("BasicSteering", "Maximum_visual_steer_angle_zero_speed", 30.0))
	P.understeer = deg_to_rad(d.tuned("BasicSteering", "Understeer_coefficient", TUNE_UNDERSTEER)) / G
	P.yaw_acc = deg_to_rad(d.f("BasicSteering/MaximumYawAcceleration", "Standard_value", 2000.0))

	# derrapagem
	P.ss_zero = d.f("Sideslip", "Speed_for_zero_sideslip", 5.0)
	P.ss_full = d.f("Sideslip", "Speed_for_maximum_sideslip", 100.0)
	P.ss_max = d.f("Sideslip", "Maximum_sideslip_angle", 10.0)
	P.side_to_fwd = d.f("Sideslip", "Side_deceleration_to_fwd_acceleration", 0.75)
	P.side_to_fwd_min = d.f("Sideslip", "Side_deceleration_to_fwd_acceleration_min_sideslip", 5.0)
	P.side_to_fwd_max = d.f("Sideslip", "Side_deceleration_to_fwd_acceleration_max_sideslip", 30.0)
	var fmax := d.f("Sideslip/SideVelocityDecelerationStandard", "Maximum_friction", 1.0)
	var fmin := d.f("Sideslip/SideVelocityDecelerationStandard", "Minimum_friction", 0.1)
	mu_t = clampf((SURFACE_MU - fmin) / maxf(fmax - fmin, 0.01), 0.0, 1.0)
	P.side_decel = lerpf(d.f("Sideslip/SideVelocityDecelerationStandard", "Minimum_friction_deceleration", 10.0),
		d.f("Sideslip/SideVelocityDecelerationStandard", "Maximum_friction_deceleration", 30.0), mu_t)
	P.tail_off = d.f("Sideslip", "Increase_tail_off_threshold", 10.0)
	var sp := "Sideslip/SideslipIncreaseYawAcceleration/"
	ss_inc_curve = d.curve(sp + "Maximum_friction_acceleration_vs_speed")
	ss_inc_min = d.curve(sp + "Minimum_friction_acceleration_vs_speed")
	sp = "Sideslip/SideslipDecreaseYawAccelerationStandard/"
	ss_dec_zero = d.curve(sp + "ZeroThrottle/Maximum_friction_acceleration_vs_speed")
	ss_dec_zero_min = d.curve(sp + "ZeroThrottle/Minimum_friction_acceleration_vs_speed")
	ss_dec_full = d.curve(sp + "FullThrottle/Maximum_friction_acceleration_vs_speed")
	ss_dec_full_min = d.curve(sp + "FullThrottle/Minimum_friction_acceleration_vs_speed")
	sp = "Sideslip/MaximumRate/"
	rate_inc_max = d.curve(sp + "Maximum_increase_rate_vs_sideslip/Maximum_friction_rate_vs_sideslip")
	rate_inc_min = d.curve(sp + "Maximum_increase_rate_vs_sideslip/Minimum_friction_rate_vs_sideslip")
	rate_dec_max = d.curve(sp + "Maximum_decrease_rate_vs_sideslip/Maximum_friction_rate_vs_sideslip")
	rate_dec_min = d.curve(sp + "Maximum_decrease_rate_vs_sideslip/Minimum_friction_rate_vs_sideslip")
	ps_rate = d.curve("Powerslide/Maximum_sideslip_rate_vs_sideslip")
	ps_scale = d.curve("Powerslide/Scale_vs_speed")
	P.ps_ellipse = d.f("Powerslide", "Scale_of_min_friction_ellipse_scale", 0.8)
	var rt := "Sideslip/RecoveryTorqueCutting"
	# o 0x2120c0 só roda com a elipse ligada (FrictionEllipse Enabled, 0x430)
	P.rtc_on = d.f(rt, "Enabled", 0.0) != 0.0 and d.f("FrictionEllipse", "Enabled", 1.0) != 0.0
	P.rtc_front = d.f(rt, "Maximum_increased_front_slip_ratio", 0.0)
	P.rtc_rear = d.f(rt, "Maximum_increased_rear_slip_ratio", 0.0)
	P.rtc_steer = d.f(rt, "Steering_dependent", 0.0) != 0.0
	rtc_th = d.curve(rt + "/Threshold_angle_vs_speed")
	rtc_max = d.curve(rt + "/Maximum_angle_vs_speed")
	rtc_cut = d.curve(rt + "/Maximum_cut_vs_speed")

	# ---- parte 1: pneus e derrapagem, como no executável (funções 0x20ede8,
	# 0x20eb98, 0x20efa0 e 0x2101e0). Detalhes nos comentários do _tires().
	P.understeer_raw = d.tuned("BasicSteering", "Understeer_coefficient", TUNE_UNDERSTEER)
	P.width_scale = d.tuned("FrictionEllipse", "Width_scale", 0.0)
	P.height_scale = d.tuned("FrictionEllipse", "Height_scale", 0.0)
	P.ell_disable = d.f("FrictionEllipse", "Disabling_friction", 2.0)   # params+0x43c
	for ax in ["FrontWheels", "RearWheels"]:
		var fe: String = "FrictionEllipse/" + ax
		P["ell_" + ax] = {"w": d.ftriple(fe + "/HalfWidth", "half_width"),
			"h": d.ftriple(fe + "/HalfHeight", "half_height"),
			"ms": d.ftriple(fe + "/MinimumScale", "minimum_scale"),
			"shrink": d.f(fe, "Shrink_rate", 1.0), "recover": d.f(fe, "Recovery_rate", 1.0)}
	P.front_bias = d.tuned("Footbrake", "Front_bias", TUNE_FRONT_BIAS)
	P.brake_fscale = d.ftriple("Footbrake", "scale")
	P.side_std = d.ftriple("Sideslip/SideVelocityDecelerationStandard", "deceleration")
	P.side_cs = d.ftriple("Sideslip/SideVelocityDecelerationCounterSteer", "deceleration")
	P.yaw_inc = d.fcurves("Sideslip/SideslipIncreaseYawAcceleration")
	P.yaw_dec_zero = d.fcurves("Sideslip/SideslipDecreaseYawAccelerationStandard/ZeroThrottle")
	P.yaw_dec_full = d.fcurves("Sideslip/SideslipDecreaseYawAccelerationStandard/FullThrottle")
	P.yaw_dec_cs = d.fcurves("Sideslip/SideslipDecreaseYawAccelerationCounterSteer")
	P.cs_scale = d.f("BasicSteering/MaximumYawAcceleration", "Counter_steer_maximum_scale", 1.0)
	P.cs_scale_ss = d.f("BasicSteering/MaximumYawAcceleration", "Counter_steer_maximum_scale_sideslip", 60.0)
	P.ps_side_to_fwd = d.f("Powerslide", "Side_deceleration_to_fwd_acceleration", 1.0)
	P.ps_growth = d.f("Powerslide", "Growth_rate", 60.0)
	P.ps_decay = d.f("Powerslide", "Decay_rate", 1.0)
	P.ps_air = d.f("Powerslide", "Maximum_air_time", 0.1)
	P.emb_up = d.f("InputRates/Clutch", "Digital_increase_rate", 8.0)
	P.emb_down = d.f("InputRates/Clutch", "Digital_decrease_rate", 8.0)
	P.ss_rate_inc = d.fcurves("Sideslip/MaximumRate/Maximum_increase_rate_vs_sideslip", "rate_vs_sideslip")
	P.ss_rate_dec = d.fcurves("Sideslip/MaximumRate/Maximum_decrease_rate_vs_sideslip", "rate_vs_sideslip")
	P.slip_grow = d.f("SlipRatio", "Growth_rate_during_wheel_spin", 3.0)
	P.slip_recover = d.f("SlipRatio", "Recovery_rate_during_wheel_spin", 4.0)
	P.slip_max = d.f("SlipRatio", "Maximum", 10.0)
	P.lock_grow = d.f("SlipRatio", "Growth_rate_during_wheel_lock", 2.0)
	P.lock_recover = d.f("SlipRatio", "Recovery_rate_during_wheel_lock", 2.0)
	# ABS (0x20eb98): solta o freio da roda com patinada < engagement e volta
	# com patinada >= disengagement
	P.abs_on = d.f("Footbrake", "Enable_ABS", 0.0) != 0.0
	P.abs_eng = d.f("Footbrake", "ABS_engagement_slip_ratio", -0.2)
	P.abs_dis = d.f("Footbrake", "ABS_disengagement_slip_ratio", -0.01)

	# estabilidade e ar
	P.h_long = d.f("Stability/WheelForceHeightScales", "Longitudinal_scale_std", 0.5)
	P.h_long_stf = d.f("Stability/WheelForceHeightScales", "Longitudinal_scale_side_decel_to_fwd_accel", 0.5)
	P.h_lat = d.f("Stability/WheelForceHeightScales", "Lateral_scale_std", 0.1)
	P.h_lat_roll = d.f("Stability/WheelForceHeightScales", "Lateral_scale_at_maximum_roll", P.h_lat)
	P.h_lat_s0 = d.f("Stability/WheelForceHeightScales", "Lateral_scale_sine_threshold_roll", 1.0)
	P.h_lat_s1 = d.f("Stability/WheelForceHeightScales", "Lateral_scale_sine_maximum_roll", 1.0)
	P.grav_up = d.f("Stability/InAir", "Gravity_scale_moving_up", 1.0)
	P.grav_down = d.f("Stability/InAir", "Gravity_scale_moving_down", 1.0)
	P.air_yaw_time = d.f("Stability/InAir/Yaw_control", "Minimum_time", 0.3)
	P.air_yaw_acc = deg_to_rad(d.f("Stability/InAir/Yaw_control", "Yaw_acceleration", 60.0))
	P.air_yaw_max = deg_to_rad(d.f("Stability/InAir/Yaw_control", "Maximum_yaw_velocity", 30.0))
	P.air_brk_acc = deg_to_rad(d.f("Stability/InAir/Brake_pitch_control", "Acceleration", 0.0))
	P.air_brk_max = deg_to_rad(d.f("Stability/InAir/Brake_pitch_control", "Maximum_pitch_velocity", 0.0))
	P.air_nt_acc = deg_to_rad(d.f("Stability/InAir/No_throttle_pitch_control", "Acceleration", 0.0))
	P.air_nt_max = deg_to_rad(d.f("Stability/InAir/No_throttle_pitch_control", "Maximum_pitch_velocity", 0.0))
	P.air_pitch_torque = d.f("Stability/InAir", "Pitch_torque", 0.0) * 1000.0
	# só o ATV usa (buggy/truck: 0, ou escala 1): 0x20e160 e 0x2129c0
	P.lb_time = d.f("Stability/InAir", "Lean_back_gravity_minimum_time", 0.3)
	P.lb_scale = d.f("Stability/InAir", "Lean_back_gravity_scale", 1.0)
	P.air_lean_acc = deg_to_rad(d.f("Stability/InAir/Lean_pitch_control", "Acceleration", 0.0))
	P.air_lean_max = deg_to_rad(d.f("Stability/InAir/Lean_pitch_control", "Maximum_pitch_velocity", 0.0))
	P.flip_time = d.f("Stability/InAir/Flip_control", "Maximum_time", 0.0)
	P.flip_lo = d.f("Stability/InAir/Flip_control", "Pitch_input_lower_threshold", 0.0)
	P.flip_hi = d.f("Stability/InAir/Flip_control", "Pitch_input_upper_threshold", 0.0)
	P.flip_acc = deg_to_rad(d.f("Stability/InAir/Flip_control", "Acceleration", 0.0))
	P.flip_max = deg_to_rad(d.f("Stability/InAir/Flip_control", "Maximum_pitch_velocity", 0.0))
	P.roll_cos = d.f("Stability/InAir/Roll_control", "Cosine_upright_angle_threshold", 0.0)
	P.roll_sin = d.f("Stability/InAir/Roll_control", "Sine_maximum_roll_angle", 0.0)
	P.roll_acc = deg_to_rad(d.f("Stability/InAir/Roll_control", "Acceleration", 0.0))
	P.roll_damp = d.f("Stability/InAir/Roll_control", "Damping", 0.0)
	# peso do piloto (0x20e160), empinar / endo (0x213c00, 0x213fc8) e
	# Bicycling (0x214af8): buggy/truck têm 0 ou Enable false. Torques do
	# jogo em kN·m (massa em t): x 1000
	P.dwt_lat = d.f("Stability/DriverWeightTransfer", "Lateral_distance", 0.0)
	P.dwt_vmax = d.f("Stability/DriverWeightTransfer", "Lateral_maximum_speed", 50.0)
	P.dwt_long = d.f("Stability/DriverWeightTransfer", "Longitudinal_distance", 0.0)
	# PreLoad (0x217148 lê, 0x213438 usa; buggy/truck: Enable false)
	P.pl_on = d.f("PreLoad", "Enable", 0.0) != 0.0
	P.pl_sin = d.f("PreLoad", "Sine_minimum_look_elevation_angle", 0.0871)
	P.pl_vmin = d.f("PreLoad", "Minimum_speed", 20.0)
	P.pl_tempo = d.f("PreLoad", "Build_up_time_scale", 0.048)
	P.pl_dir = d.f("PreLoad", "Build_up_steer_scale", 1.0)
	P.pl_comp = d.f("PreLoad", "Compressed_suspension_scale", 0.1)
	P.pl_espera = d.f("PreLoad", "Wait_time", 0.3)
	P.pl_grav = d.f("PreLoad", "Gravity_scale", 0.85)
	P.pl_graca = d.f("PreLoad", "In_air_grace_time", 0.051)
	pl_curva = d.curve("PreLoad/Force_vs_speed")
	P.we_on = d.f("WheeliesAndEndos", "Enable", 0.0) != 0.0
	# BikeBalancing (params +0xd3c..+0xe28; só a moto liga): curvas pelo
	# 0x61cf28 = escala x interpolação (VehicleData.sample x scale)
	P.bb_on = d.f("BikeBalancing", "Enable", 0.0) != 0.0
	P.bb_max = d.f("BikeBalancing", "Maximum_roll_angle", 55.0)
	P.bb_lado = d.curve("BikeBalancing/Roll_angle_vs_side_speed")
	P.bb_dir = d.curve("BikeBalancing/Roll_angle_steer_depedence_vs_speed")
	P.bb_acc = d.curve("BikeBalancing/Roll_acceleration_vs_speed")
	P.bb_amort = d.curve("BikeBalancing/Roll_damping_vs_speed")
	P.we_thr = d.f("WheeliesAndEndos", "Wheelie_minimum_throttle", 0.2)
	P.we_tail = d.f("WheeliesAndEndos", "Wheelie_tail_off_speed", 2.0)
	P.we_acc0 = d.f("WheeliesAndEndos", "Wheelie_acceleration_zero_speed", 0.0)
	P.we_acc1 = d.f("WheeliesAndEndos", "Wheelie_acceleration_upper_speed", 0.0)
	P.we_vmax = d.f("WheeliesAndEndos", "Wheelie_upper_speed", 100.0)
	P.we_damp = d.f("WheeliesAndEndos", "Wheelie_damping", 0.0)
	P.endo_brk = d.f("WheeliesAndEndos", "Endo_minimum_footbrake", 0.5)
	P.endo_vmin = d.f("WheeliesAndEndos", "Endo_minimum_speed", 5.0)
	P.endo_tail = d.f("WheeliesAndEndos", "Endo_tail_off_speed", 15.0)
	P.endo_acc = d.f("WheeliesAndEndos", "Endo_acceleration", 0.0)
	P.endo_damp = d.f("WheeliesAndEndos", "Endo_damping", 0.0)
	P.sc_sin0 = d.f("WheeliesAndEndos", "Steer_scale_sine_pitch_threshold", 1.0)
	P.sc_sin1 = d.f("WheeliesAndEndos", "Steer_scale_sine_pitch_maximum", 1.0)
	P.sc_st_wh = d.f("WheeliesAndEndos", "Steer_scale_wheelie", 1.0)
	P.sc_st_endo = d.f("WheeliesAndEndos", "Steer_scale_endo", 1.0)
	P.sc_moto_wh = d.f("WheeliesAndEndos", "Bike_roll_scale_wheelie", 1.0)
	P.sc_moto_endo = d.f("WheeliesAndEndos", "Bike_roll_scale_endo", 1.0)
	P.sc_roll0 = d.f("WheeliesAndEndos", "Wheelie_endo_scale_sine_roll_threshold", 1.0)
	P.sc_roll1 = d.f("WheeliesAndEndos", "Wheelie_endo_scale_sine_roll_maximum", 1.0)
	P.bi_thr = d.f("Bicycling", "Steer_threshold", 0.8)
	P.bi_torque = d.f("Bicycling", "Torque", 0.0) * 1000.0
	P.bi_damp = d.f("Bicycling", "Damping", 0.0) * 1000.0
	P.bi_ang = deg_to_rad(d.f("Bicycling", "Angle", 0.0))
	P.bi_stop = deg_to_rad(d.f("Bicycling", "Stop_angle", 0.0))
	P.bi_tail = d.f("Bicycling", "Tail_off_speed", 10.0)
	P.bi_rthr = deg_to_rad(d.f("Bicycling", "Steer_torque_roll_angle_threshold", 30.0))
	P.bi_back = d.f("Bicycling", "Steer_roll_back_torque", 0.0) * 1000.0
	P.bi_over = d.f("Bicycling", "Steer_roll_over_torque", 0.0) * 1000.0
	P.bi_vmax = d.f("Bicycling", "Steer_max_speed", 50.0)
	P.bi_ar = d.f("Bicycling", "Max_off_ground_time", 0.1)
	P.bi_wob = d.f("Bicycling", "Wobble_increase_rate", 0.0) * 1000.0
	P.bi_wobf = d.f("Bicycling", "Wobble_frequency", 0.0)
	P.air_lat_time = d.f("Stability/InAir/Lateral_control", "Minimum_time", 0.3)
	P.air_lat_tail = d.f("Stability/InAir/Lateral_control", "Tail_off_time", 2.0)
	P.air_lat_thr = d.f("Stability/InAir/Lateral_control", "Steer_threshold", 0.3)
	P.air_lat_change = d.f("Stability/InAir/Lateral_control", "Steer_change_scale", 0.15)
	P.air_lat_force = d.f("Stability/InAir/Lateral_control", "Maximum_force", 0.0) * 1000.0
	P.ap_th = d.f("Stability/AntiPitch", "Sine_threshold_angle", 0.087)
	P.ap_max = d.f("Stability/AntiPitch", "Sine_maximum_angle", 0.174)
	P.ap_acc = d.f("Stability/AntiPitch", "Acceleration", 0.0)

	# rodas: esquerda = +X (o carro anda pra +Z). Com o arquivo de pontos do
	# jogo, a roda fica onde o jogo põe (WHEEL_FRONT_LEFT...), passada pro frame
	# do Godot por corpo(): a esquerda do jogo (x < 0) vira +X. Sem ele, no chute.
	wheels.clear()
	var pts := _load_points(points_file)
	if pontos_chassi != "":
		_pontos_chassi(pts)
	escape_jogo.clear()
	if ESCAPE_NOSSO.has(vehicle_id):
		for k in pts.keys():
			if String(k).begins_with("EXHAUST"):
				escape_jogo[k] = pts[k]
				pts.erase(k)
				points_rot.erase(k)
		var e: Array = ESCAPE_NOSSO[vehicle_id]
		for k in e.size():
			var nm: String = "EXHAUST" if k == 0 else "EXHAUST%d" % (k + 1)
			var dz: Vector3 = e[k][1].normalized()
			var dx := Vector3.UP.cross(dz).normalized()
			pts[nm] = e[k][0]
			points_rot[nm] = Basis(dx, dz.cross(dx), dz)    # linha 2 = direção, como no _points.bin
	elif pts.has("EXHAUST") and not boca_escape_peca().is_empty():
		# ATV (NOSSO): a boca na ponta da peça Body/Exhaust (o ponto do jogo
		# fica na frente do abafador); o do jogo segue no escape_jogo
		var b := boca_escape_peca()
		escape_jogo["EXHAUST"] = pts["EXHAUST"]
		var dz: Vector3 = b[1].normalized()
		var dx := Vector3.UP.cross(dz).normalized()
		pts["EXHAUST"] = b[0]
		points_rot["EXHAUST"] = Basis(dx, dz.cross(dx), dz)
	for pref: String in LUZES_NOSSAS.get(chave(), {}):
		for k in pts.keys():
			if String(k).begins_with(pref):
				pts.erase(k)
				points_rot.erase(k)
		var lista: Array = LUZES_NOSSAS[chave()][pref]
		for i in lista.size():
			var nm: String = pref if i == 0 else "%s~n%d" % [pref, i]
			pts[nm] = lista[i]
			points_rot[nm] = Basis()
	points = pts
	update_eye()
	var wpos := {}
	for k in ["FRONT_LEFT", "FRONT_RIGHT", "REAR_LEFT", "REAR_RIGHT"]:
		if pts.has("WHEEL_" + k):
			var pp: Vector3 = corpo(pts["WHEEL_" + k])
			var side := "Left" if k.ends_with("LEFT") else "Right"
			var key: String = ("Front" if k.begins_with("FRONT") else "Rear") + side
			wpos[key] = pp
	# moto: o .pts só tem WHEEL_FRONT_LEFT e WHEEL_REAR_LEFT (x ~ 0) e o jogo
	# monta 2 rodas (corpo+0x250 = 2); as Wheels/FrontRight e RearRight do
	# BIKE.xml sobram
	var infos := [["FrontLeft", 1, 1], ["FrontRight", -1, 1], ["RearLeft", 1, -1], ["RearRight", -1, -1]]
	if wpos.has("FrontLeft") and wpos.has("RearLeft") and not wpos.has("FrontRight") and not wpos.has("RearRight"):
		infos = [["FrontLeft", 1, 1], ["RearLeft", 1, -1]]
	var from_points := wpos.size() == infos.size()
	var com_z := com.z
	var wb := WHEEL_Z * 2.0
	var fz := 0.0                           # z médio dos eixos pelos pontos
	var rz := 0.0
	if from_points:
		for info in infos:
			if info[2] > 0:
				fz += wpos[info[0]].z
			else:
				rz += wpos[info[0]].z
		var n_eixo := infos.size() / 2
		fz /= n_eixo
		rz /= n_eixo
		wb = fz - rz
	P.wheelbase = wb
	P.wheels_from_points = from_points
	var por_eixo := 1.0 / (infos.size() / 2)   # o peso do eixo se divide pelas rodas dele
	for info in infos:
		var path: String = "Wheels/" + info[0]
		var w := {}
		w.front = info[2] > 0
		w.left = info[1] > 0                # esquerda do jogo = +X no Godot
		w.px = WHEEL_X * info[1]
		w.pz = WHEEL_Z * info[2]
		if from_points:
			w.px = wpos[info[0]].x
			w.pz = wpos[info[0]].z
		w.r = d.f(path, "Radius", 0.45)
		w.largura = d.f(path, "Width", 0.25)             # W+0x34: largura da marca de pneu
		w.k = d.tuned(path, "Spring_rate", TUNE_SPRING)
		w.c = d.tuned(path, "Damping_coefficient", TUNE_DAMPING)
		w.min = d.f(path, "Minimum_position", -0.2)
		w.max = d.tuned(path, "Maximum_position", TUNE_SUSP)
		w.vmax = d.f(path, "Maximum_velocity", 10.0)
		w.kc = d.curve(path + "/Normalised_spring_rate_vs_position")
		w.dc = d.curve(path + "/Normalised_damping_coeff_vs_velocity")
		w.mw = d.f(path, "Mass", 0.05) * 1000.0           # massa da roda (kg)
		w.inercia = w.mw * w.r * w.r * 0.5                # W+0x3c (kg·m²; RAM 0.00625 t·m²)
		w.cos_max = d.f(path, "Cosine_maximum_collision_angle", 0.643)
		# peso parado nessa roda -> quanto a mola afunda. y0 = cubo com a mola
		# solta (x = 0); assim o cubo fica em WHEEL_Y com o carro parado
		var share: float = (WHEEL_Z + com_z) / wb if w.front else (WHEEL_Z - com_z) / wb
		var x_static := _solve_static(w, mass * G * share * por_eixo)
		w.y0 = WHEEL_Y - x_static
		w.xs = x_static                     # curso parado (corpo+0x4c0; pedras.gd)
		# curso parado com o peso dividido pelos pontos das rodas (o share de
		# cima usa o WHEEL_Z fixo e erra até 4 cm: parado medido BUGGY_01 0.136
		# x 0.139 aqui, TRUCK_11 0.402 x 0.405, ATV_07 0.117 x xs 0.200). Só a
		# vista usa (para-lama aberto, carro_modelo._rodas_paradas)
		w.xp = x_static
		if from_points:
			var sh: float = (com_z - rz) / (fz - rz) if w.front else (fz - com_z) / (fz - rz)
			w.xp = _solve_static(w, mass * G * sh * por_eixo)
		if from_points:
			w.y0 = wpos[info[0]].y          # cubo com a mola solta = ponto do jogo
		w.x = 0.0                           # curso (0x0e8): + = comprimida, - = esticada
		w.v = 0.0                           # velocidade do curso (0x0f4)
		w.f = 0.0                           # força da mola no carro (N, 0x0fc)
		w.hit = false
		w.jit = 0.0                         # tremida visual do curso (m)
		w.mat = -1                          # material do chão embaixo da roda (W+0x140)
		w.point = Vector3.ZERO
		w.normal = Vector3.UP
		w.spin = 0.0                        # ângulo da roda (W+0x4c, 0..2π)
		w.omega = 0.0                       # giro (W+0x48, rad/s, + = rolando pra frente)
		w.sr = 0.0                          # patinada medida (0x600)
		w.grip = 1.0                        # escala da elipse (encolhe patinando)
		w.mu = SURFACE_MU                   # atrito do chão nesta roda (0x750)
		w.amort = SURFACE_AMORT             # Damping do chão nesta roda (0x758)
		w.slip = 0.0                        # patinada (0x610): + girando, - travando (até -1)
		w.abs = false                       # ABS soltando o freio desta roda (0x620)
		w.sat = false
		w.fx = 0.0                          # força lateral do passo (N, + = esquerda)
		w.fz = 0.0                          # força longitudinal do passo (N)
		wheels.append(w)
	P.wheel_r = wheels[1 if wheels.size() == 2 else 2].r     # a 1ª de trás
	# ordem do jogo (corpo+0x254): FL, RL, FR, RR
	jit_order = []
	for fl in [[true, true], [false, true], [true, false], [false, false]]:
		for i in wheels.size():
			var w: Dictionary = wheels[i]
			if w.front == fl[0] and w.left == fl[1]:
				jit_order.append(i)
	jit_seed = Time.get_ticks_msec() & 0x3FFFFFFF   # o jogo semeia com o relógio
	# 0x20bf58: o jogo mede os eixos a partir da ORIGEM DO MODELO, não do CoM
	# (a média do z das rodas, antes de descontar o centro de massa). Esses
	# valores entram na curvatura, na divisão da força lateral entre os eixos e
	# no ponto onde ela é aplicada (CoM + frente x eixo).
	var soma := [0.0, 0.0]
	for w in wheels:
		soma[0 if w.front else 1] += w.pz
	P.axle_f = soma[0] / (wheels.size() / 2) - model_offset.z
	P.axle_r = soma[1] / (wheels.size() / 2) - model_offset.z
	reset_drivetrain()
	if usar_cpp:
		cpp = ClassDB.instantiate("FisicaCarro")
		p_mudou()



## O C++ guarda o P, as curvas e as rodas no _ready: quem mexer no P depois
## (testes) chama isto pra ele reler.
func p_mudou() -> void:
	if cpp:
		cpp.configurar(self)



## liga/desliga tudo que tem C++ neste carro (física, piloto, suspensão, som)
## conforme o usar_cpp (main.gd F3: comparar na hora, no mesmo lugar). O
## estado mora nas variáveis do GDScript: trocar no meio da corrida não pula.
func liga_cpp() -> void:
	cpp = null
	if usar_cpp:
		cpp = ClassDB.instantiate("FisicaCarro")
		cpp.configurar(self)
	if piloto:
		piloto._liga_cpp()
	if susp_vis:
		susp_vis.liga_cpp()
	if sfx:
		sfx.liga_cpp()
	if som and som.has_method("liga_cpp"):
		som.liga_cpp()
	if poeira and poeira.has_method("liga_cpp"):
		poeira.liga_cpp()



## Arquivo de pontos do modelo: "POINT 1.00", contagem em 0x10, entradas de
## 0x50 bytes a partir de 0x14: nome (0x00..0x20), posição x, y, z (0x20) e
## matriz 3x3 em linhas (0x2c, escala 0.01; o jogo usa normalizada). A linha
## 2 da matriz do A_FRAME_* é o eixo da balança (suspension_visual.gd).
## Nome repetido: o último fica com o nome (como sempre foi), os outros NOME~k.
func _load_points(path: String) -> Dictionary:
	var out := {}
	points_rot = {}
	if path == "" or not FileAccess.file_exists(path):
		return out
	var buf := FileAccess.get_file_as_bytes(path)
	if buf.size() < 0x60 or buf.slice(0, 5).get_string_from_ascii() != "POINT":
		push_warning("%s não é um arquivo de pontos" % path)
		return out
	var off := 0x14
	while off + 0x50 <= buf.size():
		var nm := buf.slice(off, off + 0x20).get_string_from_ascii()
		# nome repetido (os 2 EXHAUST dos trucks, TAIL_LIGHT do Trident, estepe
		# do Chimera): o último fica com o nome, os de antes viram NOME~1, NOME~2
		if out.has(nm):
			var k := 1
			while out.has("%s~%d" % [nm, k]):
				k += 1
			out["%s~%d" % [nm, k]] = out[nm]
			points_rot["%s~%d" % [nm, k]] = points_rot[nm]
		out[nm] = Vector3(buf.decode_float(off + 0x20), buf.decode_float(off + 0x24), buf.decode_float(off + 0x28))
		var rows := []
		for r in 3:
			var o := off + 0x2c + r * 12
			rows.append(Vector3(buf.decode_float(o), buf.decode_float(o + 4), buf.decode_float(o + 8)).normalized())
		points_rot[nm] = Basis(rows[0], rows[1], rows[2])
		off += 0x50
	return out
