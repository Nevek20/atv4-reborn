extends Node3D
## Painelzinho de moto no guidão do ATV e das motos de trilha (melhoria nossa,
## "painel_moto"; nas motos só nas que têm painel de verdade, car.PAINEL_MOTOS; o
## Matheus pediu, dez/2026, com a foto de uma câmera de capacete num
## quadriciclo: um LCD pequeno sentado na mesa do guidão). No jogo o guidão
## do ATV não tem painel. Pequeno de propósito: o HUD do jogo já tem
## velocímetro ("nada muito exagerado").
##
## Desenho nosso, sem marca: caixinha preta arredondada (afina pra trás), 2
## botões embaixo e LCD cinza-esverdeado sem luz forte com o conta-giros em
## barra no alto, a velocidade grande e a marcha. Dígitos de 7 segmentos com
## os apagados de leve. A 1ª versão (3 estilos, tela de 14 a 17 cm em cima
## do cabo atrás da mesa) foi reprovada: "quadradões" e flutuando.
##
## Valores: rpm do motor (car.rpm, barra até o limitador + 1000, os gomos
## depois do limitador em outra cor), velocidade = |v pra frente| em km/h
## (o do HUD do jogo no PAL, 1.0x), marcha do car.gear_label(). Redesenha no
## máximo PASSO por segundo e só se mudou.
##
## Preso na malha do guidão (gira junto), sentado na mesa (MESA), com a
## tela virada pro olho da câmera do guidão (MountOnHandlebars). Frame do
## jogo (dentro do espelho). PAINEL_MOTO_FIXO=6200,57,3 mostra rpm, km/h e
## marcha fixos (prints).

const PASSO := 30.0                        # redesenhos por segundo, no máximo
# mesa do guidão (a caixa cinza do meio, 11 cm): centro e normal da face de
# cima na malha do guidão dos ATVs (os 10 usam a mesma), vértices
# (±0.054, 1.042, 0.259) e (±0.054, 1.073, 0.314)
const MESA := Vector3(0.0, 1.0575, 0.2865)
const MESA_N := Vector3(0.0, 0.871, -0.491)
# PosOffset do MountOnHandlebars (ATVCamSet_Generic, frame do jogo): a tela
# vira pra cá
const OLHO := Vector3(0.0, 1.6, -0.38)
# moto de trilha: a borda de baixo senta no ponto do car.PAINEL_MOTOS (topo da
# máscara do farol ou protetor da barra; a máscara encosta na barra e não cabe
# nada entre as duas). Olho = PosOffset do MountOnHandlebars do BikeCamSet_Generic
const OLHO_MOTO := Vector3(0.0, 1.63, -0.20)
const CAIXA := Vector3(0.115, 0.056, 0.026)   # frente da caixinha (largura, altura) e fundo (m)
const RAIO := 0.014                        # canto arredondado da caixa (m)
const AFINA := 0.8                         # o fundo da caixa é menor que a frente
const LCD := Vector2(0.095, 0.039)         # tela (m); textura 256 de largura
const LCD_Y := 0.005                       # tela um pouco acima do meio (botões embaixo)

var car
var tela: Tela
var vp: SubViewport
var _acc := 0.0


func montar(c) -> bool:
	car = c
	var sv = car.susp_vis
	if sv == null or not sv.truck.has("Handlebar"):
		return false
	var mi: MeshInstance3D = sv.truck.Handlebar.mi
	tela = Tela.new()
	tela.rpm_max = ceilf(car.P.get("lim_on", 8000.0) / 1000.0) + 1.0
	tela.limite = car.P.get("lim_on", 8000.0) / 1000.0
	vp = SubViewport.new()
	vp.size = Vector2i(256, int(256.0 * LCD.y / LCD.x))
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.add_child(tela)
	add_child(vp)
	# tela virada pro olho; o fundo da caixa encosta na face de cima da mesa
	var moto: bool = car.piloto != null and car.piloto.moto
	var mesa: Vector3 = car.PAINEL_MOTOS.get(car.chave(), MESA) if moto else MESA
	var b := _base((OLHO_MOTO if moto else OLHO) - mesa)
	var centro := mesa + MESA_N * 0.004 + b.z * (CAIXA.z * 0.5) + b.y * 0.006
	if moto:      # a borda de baixo da caixa no ponto (não o meio)
		centro += b.y * (CAIXA.y * 0.5 - 0.006)
	transform = Transform3D(b, centro)
	mi.add_child(self)
	_caixa()
	return true


## x = direita de quem olha, y = cima, z = pro olho. Dentro do espelho isso
## dá determinante -1, que o espelho desfaz: o texto sai certo (painel.gd)
static func _base(n: Vector3) -> Basis:
	var z := n.normalized()
	var x := -Vector3.UP.cross(z).normalized()
	var y := (Vector3.UP - z * Vector3.UP.dot(z)).normalized()
	return Basis(x, y, z)


## contorno de retângulo arredondado (sentido anti-horário)
static func _contorno(tam: Vector2, r: float, k := 6) -> PackedVector2Array:
	var p := PackedVector2Array()
	var h := tam * 0.5 - Vector2(r, r)
	var cantos := [Vector2(h.x, h.y), Vector2(-h.x, h.y), Vector2(-h.x, -h.y), Vector2(h.x, -h.y)]
	for i in 4:
		for j in k + 1:
			var a := PI * 0.5 * (i + float(j) / k)
			p.append(cantos[i] + Vector2(cos(a), sin(a)) * r)
	return p


func _caixa() -> void:
	var preto := StandardMaterial3D.new()
	preto.albedo_color = Color(0.045, 0.045, 0.05)
	preto.roughness = 0.45
	preto.cull_mode = BaseMaterial3D.CULL_DISABLED
	# caixinha: frente arredondada em z = 0, fundo menor em z = -CAIXA.z
	var fr := _contorno(Vector2(CAIXA.x, CAIXA.y), RAIO)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := fr.size()
	var fundo := Vector3(0.0, 0.0, -CAIXA.z)
	for i in n:
		var a: Vector2 = fr[i]
		var c: Vector2 = fr[(i + 1) % n]
		var fa := Vector3(a.x, a.y, 0.0)
		var fc := Vector3(c.x, c.y, 0.0)
		var ta := Vector3(a.x * AFINA, a.y * AFINA, -CAIXA.z)
		var tc := Vector3(c.x * AFINA, c.y * AFINA, -CAIXA.z)
		for v in [Vector3.ZERO, fa, fc, fundo, tc, ta, fa, ta, tc, fa, tc, fc]:
			st.add_vertex(v)
	st.generate_normals()
	var cx := MeshInstance3D.new()
	cx.name = "Caixa"
	cx.mesh = st.commit()
	cx.material_override = preto
	add_child(cx)
	# 2 botões embaixo da tela
	var cinza := StandardMaterial3D.new()
	cinza.albedo_color = Color(0.16, 0.16, 0.17)
	cinza.roughness = 0.5
	for x in [-0.016, 0.016]:
		var bt := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.0035
		cy.bottom_radius = 0.004
		cy.height = 0.004
		cy.radial_segments = 12
		bt.mesh = cy
		bt.rotation.x = PI * 0.5
		bt.position = Vector3(x, -CAIXA.y * 0.5 + 0.0075, 0.0015)
		bt.material_override = cinza
		add_child(bt)
	# LCD (cantos transparentes na textura)
	var q := QuadMesh.new()
	q.size = LCD
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = vp.get_texture()
	mat.emission_enabled = true                  # LCD sem luz forte
	mat.emission_texture = vp.get_texture()
	mat.emission_energy_multiplier = 0.35
	mat.roughness = 0.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var face := MeshInstance3D.new()
	face.name = "Tela"
	face.mesh = q
	face.material_override = mat
	face.position = Vector3(0.0, LCD_Y, 0.001)
	add_child(face)


func atualizar(delta: float) -> void:
	_acc += delta
	if _acc < 1.0 / PASSO:
		return
	_acc = 0.0
	var rpm: float = car.rpm / 1000.0
	var kmh: int = int(absf(car.linear_velocity.dot(car.global_transform.basis.z)) * 3.6)
	var g: String = car.gear_label()
	if OS.has_environment("PAINEL_MOTO_FIXO"):
		var fx := OS.get_environment("PAINEL_MOTO_FIXO").split(",")
		rpm = float(fx[0]) / 1000.0
		kmh = int(fx[1]) if fx.size() > 1 else 0
		g = fx[2] if fx.size() > 2 else g
	if absf(rpm - tela.rpm) > 0.02 or kmh != tela.kmh or g != tela.marcha:
		tela.rpm = rpm
		tela.kmh = kmh
		tela.marcha = g
		tela.queue_redraw()
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE


# ---------------------------------------------------------------- desenho
class Tela extends Node2D:
	var rpm_max := 9.0
	var limite := 8.0
	var rpm := 0.0
	var kmh := 0
	var marcha := "N"

	# segmentos a b c d e f g (bit 0 = a): de cima, horário, o do meio por último
	const DIGITOS := {"0": 0x3f, "1": 0x06, "2": 0x5b, "3": 0x4f, "4": 0x66, "5": 0x6d,
		"6": 0x7d, "7": 0x07, "8": 0x7f, "9": 0x6f, "N": 0x54, "R": 0x50, "-": 0x40, " ": 0x00}
	const ACESO := Color(0.07, 0.09, 0.07)
	const APAGADO := Color(0.52, 0.57, 0.47)
	const FUNDO := Color(0.58, 0.63, 0.52)

	func _draw() -> void:
		var s := get_viewport_rect().size
		_arredondado(Rect2(Vector2.ZERO, s), 16.0, FUNDO)
		# conta-giros em barra no alto
		var n := 24
		var acesos := int(round(clampf(rpm / rpm_max, 0.0, 1.0) * n))
		var larg := (s.x - 28.0) / n
		for i in n:
			var v := rpm_max * (i + 0.5) / n
			var cor := ACESO if i < acesos else APAGADO
			if v >= limite:
				cor = Color(0.3, 0.06, 0.04) if i < acesos else Color(0.5, 0.48, 0.4)
			draw_rect(Rect2(Vector2(14.0 + i * larg, 9.0), Vector2(larg - 2.5, 11.0)), cor)
		# velocidade grande à esquerda, km/h do lado; marcha à direita
		_numero(Rect2(Vector2(14, 28), Vector2(128, 64)), str(kmh), 3)
		_texto(Vector2(140, 92), "km/h", 17, 50.0)
		_texto(Vector2(186, 44), "GEAR", 15, 60.0)
		_digito(Rect2(Vector2(200, 50), Vector2(30, 44)), marcha)

	## dígito de 7 segmentos em r (inclinado pra direita de "incl" x altura)
	func _digito(r: Rect2, c: String, incl := 0.08) -> void:
		var m: int = DIGITOS.get(c, 0)
		var w := r.size.x
		var h := r.size.y
		var e := minf(w, h) * 0.2                      # espessura
		var o := r.position
		var meio := h * 0.5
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
			var nn := Vector2(-d.y, d.x) * e * 0.5
			var pts := PackedVector2Array([p0, p0 + d * e * 0.5 + nn, p1 - d * e * 0.5 + nn, p1,
				p1 - d * e * 0.5 - nn, p0 + d * e * 0.5 - nn])
			for k in pts.size():
				var q: Vector2 = pts[k]
				pts[k] = o + Vector2(q.x + (h - q.y) * incl, q.y)
			draw_colored_polygon(pts, ACESO if (m >> i) & 1 else APAGADO)

	func _numero(r: Rect2, txt: String, n: int, folga := 0.18) -> void:
		var w := r.size.x / (n + (n - 1) * folga)
		var s := txt.lpad(n).right(n)
		for i in n:
			_digito(Rect2(r.position + Vector2(i * w * (1.0 + folga), 0.0), Vector2(w, r.size.y)), s[i])

	func _arredondado(r: Rect2, raio: float, cor: Color) -> void:
		draw_rect(Rect2(r.position + Vector2(raio, 0), r.size - Vector2(raio * 2, 0)), cor)
		draw_rect(Rect2(r.position + Vector2(0, raio), r.size - Vector2(0, raio * 2)), cor)
		for c in [r.position + Vector2(raio, raio), r.position + Vector2(r.size.x - raio, raio),
				r.position + Vector2(raio, r.size.y - raio), r.end - Vector2(raio, raio)]:
			draw_circle(c, raio, cor)

	func _texto(p: Vector2, s: String, tam: int, larg := 60.0) -> void:
		draw_string(ThemeDB.fallback_font, p, s, HORIZONTAL_ALIGNMENT_CENTER, larg, tam, ACESO)
