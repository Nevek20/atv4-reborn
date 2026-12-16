extends MeshInstance3D
## Marcas de pneu no chão (dez/2026; porta do jogo, mapa no
## engenharia_reversa, "Marcas de pneu"). Um gerente pra todos os carros
## (0x3aa270: 128 fitas de até 8 pontos, 0x3ad1a8), textura
## Sprites/GEN_SkidMarks.bog (-> assets/efeitos/marcas_pneu.png, tools/fx_jogo.py)
## em 4 colunas (0x3ad048: U de k/4 a (k+1)/4). O 0x3aa270 monta o caminho
## "Levels/%s/Env/skidmarks" e o 0x3ad048 IGNORA (o a1 é sobrescrito pelo
## "/Sprites/GEN_SkidMarks"; na RAM o sprite aponta pra GEN e a da pista nem
## carrega). Até dez/2026 usamos a da pista: marrom por cima, quase sumia.
## Blend (estado 0x80042 do 0x3ad730 -> 0x658b40): ALPHA 0x42 = Cd - Cs x As,
## SUBTRAÇÃO, com textura e fog; a GEN é cinza (127) com alfa até 0.70: a
## marca escurece o chão. Filtro linear sem mipmap (TEX1 0x260, MXL 0), U
## preso (CLAMP 1) e V repete. O PS2 subtrai na cor da tela (gama): o shader
## lê a tela (hint_screen_texture), subtrai em gama e devolve em linear; com
## o blend_sub do Godot (linear) os texels de alfa médio iam a preto no chão
## escuro (medido x os prints do jogo do Matheus, dez/2026).
##
## Por roda e por passo (0x224a28 -> 0x224c38), SÓ AS DE TRÁS (0x1f1ef0 pula
## as rodas 0 e 2, as da frente; até dez/2026 marcávamos as 4 e a da frente e
## a de trás do mesmo lado escureciam o rastro 2 vezes):
##  - carro desenhado e a menos de 64 m da câmera (dist² 4096), roda fora da
##    água, material com SkidmarkType (None = -1, Medium = 0, Heavy = 1);
##    senão a fita da roda termina;
##  - força = max(rampa(|v|, tipo) x rampa(min(|derrapagem 0x6c0|, 1), tipo),
##    freio cru (0x38c) x rampa(|v|, 5..10 mph) x 0.5); tabela 0x583a98:
##    Medium |v| 10..20 mph e derrapagem 0.2..0.5 rad, Heavy |v| 0.1..40 mph
##    (a derrapagem não conta: chão mole marca sempre);
##  - força > 0 e roda no chão: ponto = contato + 3 cm pra cima, largura =
##    Width da roda (W+0x34), coluna = SkidmarkIndex - 1. Senão termina.
## Fita (0x3aca50): com menos de 2 pontos grava; com mais, o último ponto
## anda junto com a roda e um ponto novo fica quando passa de 0.5 m do
## penúltimo (ou 0.15 m virando mais de 5°, com mais de 2 pontos). Cheia (8)
## ou trocou a coluna: abre outra fita emendada no último ponto (0x3ac020).
## Cada ponto guarda a força de quando entrou (o alfa do vértice), o V é a
## distância andada (a textura repete a cada metro). As fitas não somem com o
## tempo: a 129ª recicla a mais velha.
## Desenho (0x3ac760): 2 vértices por ponto, ± largura/2 pro lado, branco com
## o alfa da força x o alfa da textura, subtraído do chão.
##
## NOSSO (o jogo faz diferente ou não foi visto): a fita é puxada 15 cm pra
## câmera no shader (a malha visual do chão é de 2 em 2 m e escondia a fita); a roda "no chão" é o raio da
## roda (o jogo marca até 6 cm fora do chão com o alfa caindo: 1 - folga /
## 0.06); a reposição (car.n_reset) termina as fitas do carro; o freio marca
## em todo carro (o jogo liga pelo corredor+0x9d0..+0x2c, não lido).

const TEXTURA := "res://assets/efeitos/marcas_pneu.png"   # Sprites/GEN_SkidMarks (tools/fx_jogo.py)
const FITAS := 128                  # 0x3aa270
const PONTOS := 8
const COLUNAS := 4                  # 0x3ad048
const LONGE2 := 4096.0              # 0x224c38: 64 m da câmera
const NOVO := 0.5                   # m: ponto novo (0x3aca50)
const NOVO_CURVA := 0.15            # m, virando mais de 5° (cos 0.9961947)
const COS_CURVA := 0.9961947
const ACIMA := 0.03                 # m acima do contato (0x224c38)
const MPH := 0.44694445
# 0x583a98: [|v| de, |v| até, derrapagem de, derrapagem até] por SkidmarkType
const TIPOS := [[4.469444, 8.938889, 0.2, 0.5], [0.044694446, 17.877777, -1.0, 0.0]]
const TIPO_NOME := {"None": -1, "Medium": 0, "Heavy": 1}
const FREIO_V := [2.2347221, 0.4474829]   # rampa (|v| - 5 mph) x 1/5 mph
const PRIORIDADE := -20             # antes dos outros transparentes (está no chão)

var fitas: Array = []               # {pts: [{p, n, lado, a, w, v}], col, viva}
var proximo := 0
var _por_carro := {}                # id do carro -> [fita da roda 0..n] (-1 = nenhuma)
var _reset := {}                    # id do carro -> último n_reset
var _tipos_mat: Array = []          # por material da pista: [tipo, coluna]
var _sujo := false
var main


## pista de agora (Terrain.pista): textura das marcas e os materiais
func montar(m, terrain) -> bool:
	main = m
	var tex_arq := TEXTURA
	if not FileAccess.file_exists(tex_arq):
		return false
	var img := Image.load_from_file(ProjectSettings.globalize_path(tex_arq))
	if img == null:
		return false
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, skip_vertex_transform, fog_disabled;
// o jogo: ALPHA 0x42 = Cd - Cs x As (subtração) feita na cor da TELA, em gama.
// O Forward+ mistura em linear e aí o texel de alfa médio ia a preto no chão
// escuro (alfa 0.375 em 0.30: 0.11 no jogo, 0 em linear). Aqui lê a tela, subtrai
// em gama e devolve em linear (as fitas quase não se cruzam: 1.5% do rastro)
uniform sampler2D tex : filter_linear, repeat_enable;     // em gama, filtrada como no PS2
uniform sampler2D tela : hint_screen_texture, filter_nearest;
uniform float puxa = 0.15;
vec3 para_gama(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}
vec3 para_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
void vertex() {
	// NOSSO: a malha visual do chão tem um ponto a cada 2 m (a física, 1 m):
	// puxa a fita pra câmera pra não sumir embaixo dela
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX -= normalize(VERTEX) * puxa;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec4 t = texture(tex, UV);
	float a = t.a * COLOR.a;
	if (a <= 0.0) {
		discard;
	}
	vec3 fundo = para_gama(texelFetch(tela, ivec2(FRAGCOORD.xy), 0).rgb);
	ALBEDO = para_linear(max(fundo - t.rgb * a, vec3(0.0)));
	ALPHA = 1.0;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("tex", ImageTexture.create_from_image(img))
	mat.render_priority = PRIORIDADE
	material_override = mat
	mesh = ArrayMesh.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for mt in terrain.materials:
		_tipos_mat.append([int(TIPO_NOME.get(String(mt.get("SkidmarkType", "None")), -1)),
			clampi(int(mt.get("SkidmarkIndex", 1)) - 1, 0, COLUNAS - 1)])
	for i in FITAS:
		fitas.append(_fita_vazia())
	return true


static func _fita_vazia() -> Dictionary:
	return {"pts": [], "col": 0, "viva": false, "sujo": true, "mv": PackedVector3Array(),
		"muv": PackedVector2Array(), "mc": PackedColorArray()}


static func _rampa(x: float, de: float, ate: float) -> float:
	return clampf((x - de) / (ate - de), 0.0, 1.0)


## os carros da cena (jogador e rivais)
func _carros() -> Array:
	var l: Array = []
	if main.car != null and is_instance_valid(main.car):
		l.append(main.car)
	if main.corrida and main.corrida.get("ia") and main.corrida.ia:
		for y in main.corrida.ia.rivais:
			if is_instance_valid(y.car):
				l.append(y.car)
	return l


func _physics_process(_dt: float) -> void:
	if fitas.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	for car in _carros():
		passo(car, cam.global_position if cam else car.global_position)


## um passo de um carro (0x224c38)
func passo(car, olho: Vector3) -> void:
	var id: int = car.get_instance_id()
	var hs: Array = _por_carro.get(id, [])
	if hs.size() != car.wheels.size():
		hs = []
		hs.resize(car.wheels.size())
		hs.fill(-1)
		_por_carro[id] = hs
	var nr: int = int(car.get("n_reset")) if car.get("n_reset") != null else 0
	if int(_reset.get(id, nr)) != nr:
		for i in hs.size():
			hs[i] = -1
	_reset[id] = nr
	var longe: bool = not car.is_visible_in_tree() or car.global_position.distance_squared_to(olho) > LONGE2
	var v: float = car.linear_velocity.length()
	var der := minf(absf(float(car.sideslip)), 1.0)
	var freio := 0.0
	if float(car.brk_cx) > 0.0:
		freio = float(car.brk_cx) * clampf((v - FREIO_V[0]) * FREIO_V[1], 0.0, 1.0) * 0.5
	var up: Vector3 = car.global_transform.basis.y
	for i in car.wheels.size():
		var w: Dictionary = car.wheels[i]
		# 0x1f1ef0: as rodas 0 e 2 do jogo (FL e FR; na moto a 0 é a da frente)
		# são puladas: só as de trás marcam
		if bool(w.get("front", false)):
			hs[i] = -1
			continue
		var f := 0.0
		var col := 0
		# na água (veículo+0xae8 e a profundidade da roda +0xaec > 0) não marca
		var na_agua: bool = car.agua != null and i < car.agua_prof.size() and car.agua_prof[i] > 0.0
		if not longe and w.hit and not na_agua and int(w.get("mat", -1)) >= 0 and int(w.mat) < _tipos_mat.size():
			var tm: Array = _tipos_mat[int(w.mat)]
			if tm[0] >= 0:
				var t: Array = TIPOS[tm[0]]
				f = maxf(_rampa(v, t[0], t[1]) * _rampa(der, t[2], t[3]), freio)
				col = tm[1]
		if f <= 0.0:
			hs[i] = -1
			continue
		var p: Vector3 = w.point + up * ACIMA
		hs[i] = _somar(hs[i], p, w.normal, clampf(f, 0.0, 1.0), float(w.get("largura", 0.25)), col)


## fita nova (0x3ad3f8: a próxima do anel, recicla a mais velha); emenda no
## último ponto da anterior (0x3ac020), com alfa 0 se trocou a coluna
func _nova(de: int, col: int) -> int:
	var k := proximo
	proximo = (proximo + 1) % FITAS
	var f: Dictionary = fitas[k]
	f.pts = []
	f.col = col
	f.viva = true
	f.sujo = true
	if de >= 0:
		var ant: Array = fitas[de].pts
		if not ant.is_empty():
			var u: Dictionary = (ant[-1] as Dictionary).duplicate()
			u.v = fposmod(float(u.v), 1.0)
			if int(fitas[de].col) != col:
				u.a = 0.0
			f.pts.append(u)
	_sujo = true
	return k


## 0x3aca50: soma o ponto na fita k (ou abre outra)
func _somar(k: int, p: Vector3, n: Vector3, a: float, w: float, col: int) -> int:
	if k < 0 or not fitas[k].viva:
		k = _nova(-1, col)
	elif int(fitas[k].col) != col:
		k = _nova(k, col)
	var pts: Array = fitas[k].pts
	var grava := pts.size() < 2
	if not grava:
		var pen: Dictionary = pts[-2]
		var d := p - (pen.p as Vector3)
		var dl := d.length()
		grava = dl > NOVO
		if not grava and pts.size() > 2 and dl > NOVO_CURVA:
			var dir_ant: Vector3 = (pen.p as Vector3) - (pts[-3].p as Vector3)
			if dir_ant.length() > 1e-6 and absf(dir_ant.normalized().dot(d / dl)) < COS_CURVA:
				grava = true
	if grava and pts.size() >= PONTOS:
		k = _nova(k, col)
		pts = fitas[k].pts
	if grava or pts.is_empty():
		pts.append({"p": p, "n": n, "lado": Vector3.ZERO, "a": a, "w": w, "v": 0.0})
	var ult: Dictionary = pts[-1]
	ult.p = p
	ult.n = n
	if pts.size() >= 2:
		var pen2: Dictionary = pts[-2]
		var d2 := p - (pen2.p as Vector3)
		var dl2 := d2.length()
		var dir := d2 / dl2 if dl2 > 1e-6 else Vector3.FORWARD
		var lado := n.cross(dir)
		lado = lado.normalized() if lado.length() > 1e-6 else Vector3.RIGHT
		pen2.lado = lado
		ult.lado = lado
		ult.v = float(pen2.v) + dl2
	fitas[k].sujo = true
	_sujo = true
	return k


func _process(_dt: float) -> void:
	if not _sujo or mesh == null:
		return
	_sujo = false
	# CPU: cada fita guarda a malha dela e só as que mudaram são refeitas (as
	# rodas andando: até uma por roda); refazer as 128 era 3.4 ms por quadro
	var vs := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cs := PackedColorArray()
	for f in fitas:
		if f.get("sujo", true):
			_malha_fita(f)
		vs.append_array(f.mv)
		uvs.append_array(f.muv)
		cs.append_array(f.mc)
	var am: ArrayMesh = mesh
	am.clear_surfaces()
	if vs.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cs
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)


## os 2 triângulos de cada trecho da fita (0x3ac760: ± largura/2 pro lado)
func _malha_fita(f: Dictionary) -> void:
	f.sujo = false
	var vs := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cs := PackedColorArray()
	var pts: Array = f.pts
	if pts.size() >= 2:
		var u0 := float(f.col) / COLUNAS
		var u1 := float(f.col + 1) / COLUNAS
		for j in pts.size() - 1:
			var a: Dictionary = pts[j]
			var b: Dictionary = pts[j + 1]
			var la: Vector3 = (a.lado as Vector3) * (float(a.w) * 0.5)
			var lb: Vector3 = (b.lado as Vector3) * (float(b.w) * 0.5)
			var pa: Vector3 = a.p
			var pb: Vector3 = b.p
			var ca := Color(1, 1, 1, a.a)
			var cb := Color(1, 1, 1, b.a)
			vs.append_array([pa - la, pa + la, pb + lb, pa - la, pb + lb, pb - lb])
			uvs.append_array([Vector2(u0, a.v), Vector2(u1, a.v), Vector2(u1, b.v),
				Vector2(u0, a.v), Vector2(u1, b.v), Vector2(u0, b.v)])
			cs.append_array([ca, ca, cb, ca, cb, cb])
	f.mv = vs
	f.muv = uvs
	f.mc = cs


## quantos pontos vivos (testes)
func pontos() -> int:
	var n := 0
	for f in fitas:
		n += f.pts.size()
	return n
