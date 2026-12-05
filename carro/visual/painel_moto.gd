extends Node3D
## Painel de moto no guidão do ATV (melhoria nossa, "painel_moto"; o Matheus
## pediu, dez/2026, com 2 fotos de painel de moto e 1 de câmera de capacete
## num quadriciclo, com o painelzinho em cima da mesa do guidão). No jogo o
## guidão do ATV não tem painel nenhum.
##
## Desenho nosso, sem marca, em 3 estilos (um por ATV, como os volantes):
##   analogico  conta-giros de ponteiro (mostrador claro, faixa vermelha do
##              limitador) e LCD vermelho com a marcha e a velocidade
##   digital    LCD azul: conta-giros em barra subindo da esquerda pra
##              direita, marcha na caixa "GEAR" e a velocidade grande
##   compacto   caixinha preta com LCD cinza-esverdeado sem luz forte:
##              conta-giros em barra no alto, velocidade grande e a marcha
## Dígitos de 7 segmentos com os apagados aparecendo de leve (como LCD).
##
## Valores: rpm do motor (car.rpm, escala até o limitador + 1000 como o
## painel.gd), velocidade = |v pra frente| em km/h (o do HUD do jogo no PAL,
## 1.0x), marcha do car.gear_label(). Luz de troca no Change_up_rpm, pisca no
## limitador. Redesenha no máximo PASSO por segundo e só se mudou.
##
## Fica preso na malha do guidão (gira junto), sentado na mesa do guidão (o
## ponto mais alto da malha perto do meio), com a tela virada pro olho da
## câmera do guidão (MountOnHandlebars). Frame do jogo (dentro do espelho).
## PAINEL_MOTO=analogico|digital|compacto troca o estilo;
## PAINEL_MOTO_FIXO=6200,57,3 mostra rpm, km/h e marcha fixos (prints).

# tela (m) de cada estilo; a textura é 256 x 128 (2:1)
const TAMANHOS := {"analogico": Vector2(0.17, 0.085), "digital": Vector2(0.17, 0.085),
	"compacto": Vector2(0.14, 0.07)}
const PASSO := 30.0                        # redesenhos por segundo, no máximo
# PosOffset do MountOnHandlebars (ATVCamSet_Generic, frame do jogo): o painel
# vira pra cá
const OLHO := Vector3(0.0, 1.6, -0.38)
const ACIMA := 0.004                       # folga entre a mesa do guidão e a tela (m)
const ESTILO := {"ATV_01": "analogico", "ATV_02": "digital", "ATV_03": "compacto",
	"ATV_04": "analogico", "ATV_05": "digital", "ATV_06": "compacto", "ATV_07": "analogico",
	"ATV_08": "digital", "ATV_09": "compacto", "ATV_10": "compacto"}

var car
var tam := Vector2(0.17, 0.085)
var tela: Tela
var vp: SubViewport
var _acc := 0.0


func montar(c) -> bool:
	car = c
	var sv = car.susp_vis
	if sv == null or not sv.truck.has("Handlebar"):
		return false
	var mi: MeshInstance3D = sv.truck.Handlebar.mi
	# mesa do guidão: o ponto mais alto da malha a menos de 6 cm do meio
	var topo := Vector3(0.0, -INF, 0.0)
	for s in mi.mesh.get_surface_count():
		for v in (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			if absf(v.x) < 0.06 and v.y > topo.y:
				topo = Vector3(0.0, v.y, v.z)
	if topo.y == -INF:
		return false
	var estilo: String = ESTILO.get(car.chave(), "compacto")
	if OS.has_environment("PAINEL_MOTO"):
		estilo = OS.get_environment("PAINEL_MOTO")
	if not TAMANHOS.has(estilo):
		estilo = "compacto"
	tam = TAMANHOS[estilo]
	tela = Tela.new()
	tela.estilo = estilo
	tela.rpm_max = ceilf(car.P.get("lim_on", 8000.0) / 1000.0) + 1.0
	tela.limite = car.P.get("lim_on", 8000.0) / 1000.0
	tela.troca = car.P.get("up_rpm", 7000.0) / 1000.0
	vp = SubViewport.new()
	vp.size = Vector2i(256, 128)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.add_child(tela)
	add_child(vp)
	# tela virada pro olho (inclinada pra trás até a normal apontar pra ele),
	# com a borda de baixo na mesa; a caixa vai pra trás dela, pra dentro da mesa
	var n := (OLHO - topo).normalized()
	var b := _base(n)
	var centro := topo + Vector3(0.0, ACIMA, 0.0) + b.y * (tam.y * 0.5 + 0.007)
	transform = Transform3D(b, centro)
	mi.add_child(self)
	_caixa(estilo)
	return true


## x = direita de quem olha, y = cima, z = pro olho. Dentro do espelho isso
## dá determinante -1, que o espelho desfaz: o texto sai certo (painel.gd)
static func _base(n: Vector3) -> Basis:
	var z := n.normalized()
	var x := -Vector3.UP.cross(z).normalized()
	var y := (Vector3.UP - z * Vector3.UP.dot(z)).normalized()
	return Basis(x, y, z)


func _caixa(estilo: String) -> void:
	var q := QuadMesh.new()
	q.size = tam
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = vp.get_texture()
	mat.emission_enabled = true                  # tela com luz de fundo
	mat.emission_texture = vp.get_texture()
	mat.emission_energy_multiplier = 0.35 if estilo == "compacto" else 0.8   # LCD sem luz forte
	mat.roughness = 0.25
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var face := MeshInstance3D.new()
	face.name = "Tela"
	face.mesh = q
	face.material_override = mat
	face.position = Vector3(0.0, 0.0, 0.001)
	add_child(face)
	var preto := StandardMaterial3D.new()
	preto.albedo_color = Color(0.05, 0.05, 0.055)
	preto.roughness = 0.55
	# carcaça atrás da tela (pra dentro da mesa do guidão) e a aba de cima
	var cx := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(tam.x + 0.014, tam.y + 0.014, 0.04)
	cx.mesh = bx
	cx.position = Vector3(0.0, 0.0, -0.0203)
	cx.material_override = preto
	add_child(cx)
	var aba := MeshInstance3D.new()
	var ba := BoxMesh.new()
	ba.size = Vector3(tam.x + 0.014, 0.006, 0.016)
	aba.mesh = ba
	aba.position = Vector3(0.0, tam.y * 0.5 + 0.004, 0.005)
	aba.material_override = preto
	add_child(aba)


func atualizar(delta: float) -> void:
	_acc += delta
	if _acc < 1.0 / PASSO:
		return
	var dt := _acc
	_acc = 0.0
	tela.t += dt
	var rpm: float = car.rpm / 1000.0
	var kmh: int = int(absf(car.linear_velocity.dot(car.global_transform.basis.z)) * 3.6)
	var g: String = car.gear_label()
	if OS.has_environment("PAINEL_MOTO_FIXO"):
		var f := OS.get_environment("PAINEL_MOTO_FIXO").split(",")
		rpm = float(f[0]) / 1000.0
		kmh = int(f[1]) if f.size() > 1 else 0
		g = f[2] if f.size() > 2 else g
	var luz := 0
	if rpm >= tela.limite - 0.05:
		luz = 2 if fmod(tela.t, 0.12) < 0.06 else 0       # pisca no limitador
	elif rpm >= tela.troca:
		luz = 1
	if absf(rpm - tela.rpm) > 0.02 or kmh != tela.kmh or g != tela.marcha or luz != tela.luz:
		tela.rpm = rpm
		tela.kmh = kmh
		tela.marcha = g
		tela.luz = luz
		tela.queue_redraw()
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE


# ---------------------------------------------------------------- desenho
class Tela extends Node2D:
	var estilo := "digital"
	var rpm_max := 9.0
	var limite := 8.0
	var troca := 7.0
	var rpm := 0.0
	var kmh := 0
	var marcha := "N"
	var luz := 0                     # 0 apagada, 1 troca, 2 limitador (aceso)
	var t := 0.0

	# segmentos a b c d e f g (bit 0 = a): de cima, horário, o do meio por último
	const DIGITOS := {"0": 0x3f, "1": 0x06, "2": 0x5b, "3": 0x4f, "4": 0x66, "5": 0x6d,
		"6": 0x7d, "7": 0x07, "8": 0x7f, "9": 0x6f, "N": 0x54, "R": 0x50, "-": 0x40, " ": 0x00}

	func _draw() -> void:
		match estilo:
			"analogico":
				_analogico()
			"digital":
				_digital()
			_:
				_compacto()

	## dígito de 7 segmentos em r (inclinado pra direita de "incl" x altura)
	func _digito(r: Rect2, c: String, aceso: Color, apagado: Color, incl := 0.08) -> void:
		var m: int = DIGITOS.get(c, 0)
		var w := r.size.x
		var h := r.size.y
		var e := minf(w, h) * 0.2                      # espessura
		var o := r.position
		var meio := h * 0.5
		# [início, fim] de cada segmento no retângulo (sem a inclinação)
		var segs := [
			[Vector2(e * 0.6, e * 0.5), Vector2(w - e * 0.6, e * 0.5)],          # a
			[Vector2(w - e * 0.5, e * 0.6), Vector2(w - e * 0.5, meio - e * 0.3)],  # b
			[Vector2(w - e * 0.5, meio + e * 0.3), Vector2(w - e * 0.5, h - e * 0.6)],  # c
			[Vector2(e * 0.6, h - e * 0.5), Vector2(w - e * 0.6, h - e * 0.5)],  # d
			[Vector2(e * 0.5, meio + e * 0.3), Vector2(e * 0.5, h - e * 0.6)],    # e
			[Vector2(e * 0.5, e * 0.6), Vector2(e * 0.5, meio - e * 0.3)],        # f
			[Vector2(e * 0.6, meio), Vector2(w - e * 0.6, meio)],                 # g
		]
		for i in 7:
			var p0: Vector2 = segs[i][0]
			var p1: Vector2 = segs[i][1]
			var d := (p1 - p0).normalized()
			var n := Vector2(-d.y, d.x) * e * 0.5
			var pts := PackedVector2Array([p0, p0 + d * e * 0.5 + n, p1 - d * e * 0.5 + n, p1,
				p1 - d * e * 0.5 - n, p0 + d * e * 0.5 - n])
			for k in pts.size():
				var q: Vector2 = pts[k]
				pts[k] = o + Vector2(q.x + (h - q.y) * incl, q.y)
			draw_colored_polygon(pts, aceso if (m >> i) & 1 else apagado)

	func _numero(r: Rect2, txt: String, n: int, aceso: Color, apagado: Color, folga := 0.18) -> void:
		var w := r.size.x / (n + (n - 1) * folga)
		var s := txt.lpad(n).right(n)
		for i in n:
			_digito(Rect2(r.position + Vector2(i * w * (1.0 + folga), 0.0), Vector2(w, r.size.y)),
				s[i], aceso, apagado)

	func _arredondado(r: Rect2, raio: float, cor: Color) -> void:
		draw_rect(Rect2(r.position + Vector2(raio, 0), r.size - Vector2(raio * 2, 0)), cor)
		draw_rect(Rect2(r.position + Vector2(0, raio), r.size - Vector2(0, raio * 2)), cor)
		for c in [r.position + Vector2(raio, raio), r.position + Vector2(r.size.x - raio, raio),
				r.position + Vector2(raio, r.size.y - raio), r.end - Vector2(raio, raio)]:
			draw_circle(c, raio, cor)

	func _texto(p: Vector2, s: String, tam: int, cor: Color, larg := 60.0) -> void:
		draw_string(ThemeDB.fallback_font, p, s, HORIZONTAL_ALIGNMENT_CENTER, larg, tam, cor)

	func _luz_troca(c: Vector2, r: float) -> void:
		var cor := Color(0.25, 0.08, 0.04)
		if luz == 1:
			cor = Color(1.0, 0.55, 0.1)
		elif luz == 2:
			cor = Color(1.0, 0.15, 0.1)
		draw_circle(c, r + 1.5, Color(0.02, 0.02, 0.02))
		draw_circle(c, r, cor)

	# ------------------------------------------------ analógico + LCD vermelho
	func _analogico() -> void:
		var s := Vector2(256, 128)
		_arredondado(Rect2(Vector2.ZERO, s), 18.0, Color(0.06, 0.06, 0.065))
		# conta-giros: 240° de baixo à esquerda (0) até baixo à direita (máximo)
		var c := Vector2(66, 66)
		var r := 57.0
		draw_circle(c, r + 3.0, Color(0.16, 0.16, 0.17))
		draw_circle(c, r, Color(0.88, 0.88, 0.86))
		var ang := func(v: float) -> float: return deg_to_rad(150.0 + 240.0 * clampf(v / rpm_max, 0.0, 1.0))
		draw_arc(c, r - 6.0, ang.call(limite), ang.call(rpm_max), 24, Color(0.85, 0.1, 0.08), 9.0)
		var tinta := Color(0.12, 0.12, 0.13)
		var meio := 0.0
		while meio <= rpm_max + 0.01:
			var a: float = ang.call(meio)
			var dv := Vector2(cos(a), sin(a))
			var inteiro := is_equal_approx(meio, roundf(meio))
			var cor := Color(0.8, 0.08, 0.06) if meio >= limite else tinta
			draw_line(c + dv * (r - (13.0 if inteiro else 7.0)), c + dv * (r - 2.0), cor, 3.0 if inteiro else 1.5)
			if inteiro and int(meio) % 2 == 0:
				_texto(c + dv * (r - 25.0) + Vector2(-15, 7), str(int(meio)), 19, cor, 30.0)
			meio += 0.5
		_texto(c + Vector2(-35, 30), "x1000 r/min", 10, tinta, 70.0)
		var an: float = ang.call(rpm)
		var dn := Vector2(cos(an), sin(an))
		var ld := Vector2(-dn.y, dn.x)
		draw_colored_polygon(PackedVector2Array([c + dn * (r - 8.0), c + ld * 2.5 - dn * 10.0,
			c - ld * 2.5 - dn * 10.0]), Color(0.9, 0.1, 0.05))
		draw_circle(c, 8.0, Color(0.1, 0.1, 0.1))
		# LCD vermelho: marcha em cima, velocidade embaixo
		var lcd := Rect2(Vector2(134, 16), Vector2(110, 96))
		_arredondado(lcd.grow(3.0), 6.0, Color(0.02, 0.02, 0.02))
		_arredondado(lcd, 5.0, Color(0.2, 0.02, 0.02))
		var aceso := Color(1.0, 0.3, 0.15)
		var apagado := Color(0.29, 0.05, 0.04)
		_texto(lcd.position + Vector2(4, 16), "GEAR", 10, aceso, 40.0)
		_digito(Rect2(lcd.position + Vector2(52, 6), Vector2(28, 44)), marcha, aceso, apagado)
		_luz_troca(lcd.position + Vector2(96, 12), 5.0)
		# neutro: o "N" verde de moto
		draw_circle(lcd.position + Vector2(20, 34), 7.0, Color(0.1, 0.9, 0.2) if marcha == "N" else Color(0.06, 0.15, 0.06))
		_texto(lcd.position + Vector2(10, 38), "N", 10, Color(0.0, 0.1, 0.0), 20.0)
		_numero(Rect2(lcd.position + Vector2(10, 58), Vector2(62, 30)), str(kmh), 3, aceso, apagado)
		_texto(lcd.position + Vector2(70, 88), "km/h", 11, aceso, 40.0)

	# ---------------------------------------------------------- LCD azul
	func _digital() -> void:
		var s := Vector2(256, 128)
		_arredondado(Rect2(Vector2.ZERO, s), 22.0, Color(0.06, 0.06, 0.065))
		var lcd := Rect2(Vector2(10, 9), Vector2(236, 110))
		_arredondado(lcd, 14.0, Color(0.02, 0.05, 0.13))
		var aceso := Color(0.62, 0.86, 1.0)
		var apagado := Color(0.07, 0.13, 0.24)
		# conta-giros em barra: 36 gomos subindo da esquerda pra direita
		var n := 36
		var x0 := 22.0
		var x1 := 234.0
		var acesos := int(round(clampf(rpm / rpm_max, 0.0, 1.0) * n))
		for i in n:
			var f := float(i) / (n - 1)
			var x := lerpf(x0, x1, f)
			var base_y := 56.0 - 18.0 * f * f              # a curva sobe
			var alt := 6.0 + 8.0 * f
			var v := rpm_max * (i + 0.5) / n
			var cor := apagado
			if i < acesos:
				cor = Color(1.0, 0.35, 0.3) if v >= limite else aceso
			elif v >= limite:
				cor = Color(0.25, 0.07, 0.09)
			draw_rect(Rect2(Vector2(x, base_y - alt), Vector2((x1 - x0) / n - 1.5, alt)), cor)
		for k in range(1, int(rpm_max) + 1):
			var f := float(k) / rpm_max
			var x := lerpf(x0, x1, f) - 6.0
			_texto(Vector2(x - 6.0, 56.0 - 18.0 * f * f - 8.0 - 8.0 * f - 3.0), str(k), 9,
				Color(1.0, 0.45, 0.4) if k > limite else aceso, 24.0)
		_texto(Vector2(66, 66), "x1000r/min", 8, aceso, 60.0)
		# marcha
		var cx := Rect2(Vector2(20, 62), Vector2(42, 50))
		draw_rect(cx, aceso, false, 1.5)
		_texto(cx.position + Vector2(-9, 11), "GEAR", 8, aceso, 60.0)
		_digito(Rect2(cx.position + Vector2(10, 15), Vector2(20, 31)), marcha, aceso, apagado)
		# velocidade
		_numero(Rect2(Vector2(76, 70), Vector2(118, 42)), str(kmh), 3, Color(0.85, 0.95, 1.0), apagado)
		_texto(Vector2(194, 110), "km/h", 12, aceso, 44.0)
		_luz_troca(Vector2(222, 80), 6.0)

	# ------------------------------------------------- compacto (LCD cinza)
	func _compacto() -> void:
		var s := Vector2(256, 128)
		_arredondado(Rect2(Vector2.ZERO, s), 16.0, Color(0.05, 0.05, 0.055))
		var lcd := Rect2(Vector2(14, 12), Vector2(228, 86))
		_arredondado(lcd.grow(2.0), 6.0, Color(0.02, 0.02, 0.02))
		draw_rect(lcd, Color(0.58, 0.63, 0.52))
		var aceso := Color(0.07, 0.09, 0.07)
		var apagado := Color(0.52, 0.57, 0.47)
		# conta-giros em barra no alto do LCD (rpm em número ficava ilegível)
		var n := 24
		var acesos := int(round(clampf(rpm / rpm_max, 0.0, 1.0) * n))
		var larg := (lcd.size.x - 16.0) / n
		for i in n:
			var v := rpm_max * (i + 0.5) / n
			var cor := aceso if i < acesos else apagado
			if v >= limite and i < acesos:
				cor = Color(0.35, 0.05, 0.03)
			draw_rect(Rect2(lcd.position + Vector2(8.0 + i * larg, 6.0), Vector2(larg - 2.0, 10.0)), cor)
		# velocidade grande à esquerda, km/h do lado; marcha à direita
		_numero(Rect2(lcd.position + Vector2(8, 24), Vector2(116, 54)), str(kmh), 3, aceso, apagado)
		_texto(lcd.position + Vector2(122, 78), "km/h", 14, aceso, 46.0)
		_texto(lcd.position + Vector2(170, 36), "GEAR", 12, aceso, 50.0)
		_digito(Rect2(lcd.position + Vector2(182, 40), Vector2(26, 38)), marcha, aceso, apagado)
		# luz de troca (LED fora do LCD) e os 2 botões embaixo
		_luz_troca(Vector2(232, 110), 4.5)
		for x in [100.0, 156.0]:
			draw_circle(Vector2(x, 112), 7.0, Color(0.13, 0.13, 0.14))
			draw_circle(Vector2(x, 111), 5.0, Color(0.2, 0.2, 0.21))
