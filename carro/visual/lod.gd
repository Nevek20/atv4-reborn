extends RefCounted
## LOD dos veículos (dez/2026; mapa no engenharia_reversa, "LOD dos
## veículos"; teste_lod). Os modelos 2K/1K/500 saem do tools/gerar_lod.py
## (pecas.json "lods"). Regra do jogo:
##  - VehicleLOD.xml: o jogador é Fixed 0 (sempre o 4K); rival = Vehicle_AI
##    ScreenFill (High 0.24, Mid 0.055, Low 0.0175 buggy e truck; 0.02 ATV e
##    moto).
##  - 0x49f4b0: fração da tela = 1.4 / (max(dist, 1) x min(tan dos meios
##    FOV)), 0 se o veículo está atrás da câmera. Valor t = 0.25 x (faixa +
##    posição dentro dela): abaixo do Low = fill / Low, Low..Mid = 1 + ...,
##    Mid..High = 2 + ..., acima = 3 + (fill - High) / (1 - High).
##  - 0x49f6f0: t > 0.75 = 4K, > 0.5 = 2K, > 0.25 = 1K, senão 500.
##  - 0x49fe28 / 0x4a1200: no máximo 2 veículos por nível (4K, 2K, 1K) por
##    tela, na ordem da lista (o jogador conta no 4K); o que passa desce um
##    nível (0x49f758).
##  - Peça que não existe no nível não é desenhada; carro sem nenhum modelo
##    no nível (Guv'nor sem 500) fica no de cima.
## NOSSO (lod_suave, o Matheus pediu: "trocar quando o carro não estiver na
## tela, um pouco mais longe e com transição suave"): as distâncias x
## LONGE_SUAVE, sem o limite de 2 por nível, a fração pela distância mesmo
## atrás da câmera (o carro volta pra tela já no modelo certo) e, trocando
## na tela, o modelo velho some e o novo aparece em FADE_T s.
## NOSSO também: as rodas ficam as de sempre (o pneu e o aro são montados
## pela oficina) e a sombra é a cópia do 4K (ia.gd _lod).

const NOMES := ["", "2K", "1K", "500"]
const LONGE_SUAVE := 1.5
const FADE_T := 0.4
const TAN_PADRAO := 0.6

var car
var alvos: Array = []       # {mi, malhas[4], mats[4], filhos (só no 4K)}
var nivel := 0
var _fade := 0.0
var _fantasmas: Array = []


## monta os níveis do carro (rival). null sem pecas.json "lods"
static func montar(c) -> RefCounted:
	var lods: Dictionary = c.pecas.get("lods", {}) if c.pecas is Dictionary else {}
	if lods.is_empty() or c.body_mi == null:
		return null
	var l = new()
	l.car = c
	var pecas4: Dictionary = c.pecas.get("pecas", {})
	var dir: String = c.pasta_carro()
	var ultimo := ""
	var por_nivel: Array = [""]
	for n in range(1, 4):
		if lods.has(NOMES[n]):
			ultimo = NOMES[n]
		por_nivel.append(ultimo)
	for pos: String in pecas4:
		var mi: MeshInstance3D = c.body_mi if pos == "Body" else _achar(c, String(pecas4[pos]).get_basename())
		if mi == null or mi.mesh == null:
			continue
		var a := {"mi": mi, "malhas": [mi.mesh], "mats": [_mats_de(mi)], "filhos": []}
		for f in mi.get_children():
			if f is GeometryInstance3D and String(f.name) != "SombraRival":
				a.filhos.append(f)
		for n in range(1, 4):
			var nome: String = por_nivel[n]
			var arq: String = lods.get(nome, {}).get("pecas", {}).get(pos, "") if nome != "" else ""
			var m: Mesh = null
			if arq != "" and ResourceLoader.exists(dir.path_join(arq)):
				m = load(dir.path_join(arq)) as Mesh
				if m is ArrayMesh and c._tem("acertar_giro"):
					m = c._acertar_giro(m)
			a.malhas.append(m)
			a.mats.append(l._mats_novos(m))
		l.alvos.append(a)
	return l if not l.alvos.is_empty() else null


static func _achar(n: Node, nome: String) -> MeshInstance3D:
	for f in n.get_children():
		if f is MeshInstance3D and String(f.name) == nome:
			return f
		var r := _achar(f, nome)
		if r:
			return r
	return null


static func _mats_de(mi: MeshInstance3D) -> Array:
	var out := []
	for i in mi.mesh.get_surface_count():
		out.append(mi.get_surface_override_material(i))
	return out


## os materiais do modelo do jogo, como os do 4K (suspension_visual._mesh_instance)
func _mats_novos(m: Mesh) -> Array:
	var out := []
	if m == null:
		return out
	for i in m.get_surface_count():
		var m0 := m.surface_get_material(i)
		var m2: StandardMaterial3D = m0.duplicate() if m0 is StandardMaterial3D else StandardMaterial3D.new()
		if m0 and m0.resource_name.ends_with("_white") and car.livery_atual:
			m2.albedo_texture = car.livery_atual
			car._mats_pintura.append(m2)
			if car.brilho:
				m2.next_pass = car.brilho.mat
		if m2.albedo_texture and car._tem_alfa(m2.albedo_texture):
			m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m2.alpha_scissor_threshold = car.ALFA_CORTE
		car.material_do_jogo(m2)
		out.append(m2)
	return out


## fração da tela do jogo (0x49f4b0); atras = false conta a distância mesmo
## atrás da câmera (NOSSO, lod_suave)
static func fracao(p: Vector3, cam: Camera3D, atras := true) -> float:
	var d := p - cam.global_position
	if atras and d.dot(-cam.global_transform.basis.z) < 0.0:
		return 0.0
	var tv := tan(deg_to_rad(cam.fov) * 0.5) if cam.projection == Camera3D.PROJECTION_PERSPECTIVE else TAN_PADRAO
	var vp := cam.get_viewport().get_visible_rect().size if cam.is_inside_tree() else Vector2(4, 3)
	var th := tv * vp.x / maxf(vp.y, 1.0)
	return 1.4 / (maxf(d.length(), 1.0) * minf(tv, th))


## valor t do jogo (0..1) pelas faixas do ScreenFill
static func valor(fill: float, hi: float, mid: float, lo: float) -> float:
	var t: float
	if fill < lo:
		t = fill / lo
	elif fill < mid:
		t = 1.0 + (fill - lo) / (mid - lo)
	elif fill < hi:
		t = 2.0 + (fill - mid) / (hi - mid)
	else:
		t = 3.0 + (fill - hi) / (1.0 - hi)
	return clampf(t * 0.25, 0.0, 1.0)


## nível pelo valor (0x49f6f0)
static func nivel_de(t: float) -> int:
	if t > 0.75: return 0
	if t > 0.5: return 1
	if t > 0.25: return 2
	return 3


## troca o modelo. fade = transição (lod_suave, na tela)
func por(n: int, fade: bool) -> void:
	if n == nivel:
		return
	_limpar_fade()
	for a in alvos:
		var mi: MeshInstance3D = a.mi
		if fade and a.malhas[nivel] != null:
			var g := MeshInstance3D.new()
			g.mesh = a.malhas[nivel]
			for i in a.mats[nivel].size():
				g.set_surface_override_material(i, a.mats[nivel][i])
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.add_child(g)
			_fantasmas.append(g)
		_aplicar(a, n)
		if fade:
			mi.transparency = 1.0
	nivel = n
	_fade = FADE_T if fade else 0.0


func _aplicar(a: Dictionary, n: int) -> void:
	var mi: MeshInstance3D = a.mi
	var m: Mesh = a.malhas[n]
	mi.mesh = m if m != null else ArrayMesh.new()
	if m != null:
		for i in a.mats[n].size():
			mi.set_surface_override_material(i, a.mats[n][i])
	for f in a.filhos:
		if is_instance_valid(f):
			f.visible = n == 0


## transição por quadro
func passo(dt: float) -> void:
	if _fade <= 0.0:
		return
	_fade = maxf(_fade - dt, 0.0)
	var k := _fade / FADE_T
	for a in alvos:
		a.mi.transparency = k
	for g in _fantasmas:
		g.transparency = 1.0 - k
	if _fade <= 0.0:
		_limpar_fade()


func _limpar_fade() -> void:
	for g in _fantasmas:
		if is_instance_valid(g):
			g.queue_free()
	_fantasmas.clear()
	for a in alvos:
		a.mi.transparency = 0.0
	_fade = 0.0


## na tela? (centro e raio contra os planos da câmera)
static func na_tela(p: Vector3, r: float, cam: Camera3D) -> bool:
	for pl in cam.get_frustum():
		if pl.distance_to(p) > r:
			return false
	return true


## escolhe o nível de todos os rivais (0x49fe28): lista = [{lod, pos, faixa}]
## na ordem do jogo; ocupados = quantos já estão em cada nível (o jogador
## Fixed 0 ocupa um no 4K)
static func escolher(lista: Array, cam: Camera3D, suave: bool, dt: float) -> void:
	var ocupados := [1, 0, 0, 0]
	for x in lista:
		var l = x.lod
		var f: Array = x.faixa
		var fill := fracao(x.pos, cam, not suave)
		if suave:
			fill /= LONGE_SUAVE
		var n := nivel_de(valor(fill, f[0], f[1], f[2]))
		if not suave:
			while n < 3 and ocupados[n] >= 2:
				n += 1           # 0x49f758: desce um nível
		ocupados[n] += 1
		if n != l.nivel:
			l.por(n, suave and na_tela(x.pos, 3.0, cam))
		l.passo(dt)
