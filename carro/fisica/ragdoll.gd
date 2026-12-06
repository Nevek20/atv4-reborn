extends Node3D
## Ragdoll do piloto caído (ATV e moto). Do jogo:
##  - Setup/Ragdoll.xml (data/ragdoll.xml, lido no 0x251108): 10 membros
##    (n esferas de Start a End, 0x2504c0; inércia de esfera do LimbRadius)
##    e 9 juntas (0x24ff20, h = Width / 2, Pos relativo ao Limb1): 2 hastes
##    de no máximo SidewaysSlack x h em Pos +- eixo x h (dobradiça), o centro
##    (0x24df20, 0.005) e o cone: pontos a 10 h numa perpendicular ao eixo,
##    o do Limb2 girado (Fwd - Back) / 2, no máximo 2 r sen((Fwd + Back) / 4)
##    -> o Limb2 gira de -Fwd a Back no eixo (conta do jogo com a rotação
##    padrão; o joelho com Fwd -10 fica sempre dobrado 10 graus).
##  - Entrada (0x196298): todos os membros com a velocidade do veículo do
##    passo anterior (corpo+0x00) x (1.2, 0.8333, 1.2) (mRagdollImpactFactor),
##    o tronco com o giro dele x 1.0 (mRagdollAngularImpact) (0x251800).
##  - Começo (0x196370): cada membro no osso dele (descanso em T, base
##    identidade: rotação do membro = rotação do osso). O XML é esse descanso
##    com o tronco no meio de ROOT e neck (confere com o esqueleto: centro da
##    coxa e da canela a menos de 1 cm). Molas (0x19a9a8 / 0x19a9b0):
##    valor 1, alvo 1; sorteio < 0.4: cotovelos alvo 0, < 0.2: joelhos alvo 0.
##  - Passo (0x19a180): o corpo do piloto = tronco; rolamento no tronco
##    (5 x contatos x giro x dt, mRagdollRoll; o sinal de freio é leitura
##    nossa); molas (0x19a9c8, mRagdollJointSpring 5) multiplicam o cone
##    dessas 4 juntas (0x250448) -> travam no meio do ângulo em ~0.7 s.
##  - Post_Crash (0x19a528): tronco |v|^2 < 0.5, |giro|^2 < 0.3, a menos de
##    0.23 do plano do chão e a frente dele . n > 0.7 (de costas) ou < -0.7
##    (de bruços): ragdoll desliga e entra o clipe POST_CRASH_ON_BACK/FRONT
##    misturando 0.5 s (0x195090).
##  - Rival: só com menos de 2 ragdolls ativos (0x196200, DAT_0054d650);
##    senão o nó do crash (corpo de 5 esferas + clipe Crash, ciclo 1).
## NOSSO: as juntas são resolvidas aqui (projeção de posição com folga
## PROJ_MIN e depois impulsos em sequência, velocidades locais gravadas no
## fim, como o batida_carros.gd); o atrito e o contato com o chão são os do
## Godot. O esqueleto segue os membros só pela rotação dos ossos mapeados (os
## comprimentos ficam os do piloto). No Post_Crash o nó do piloto fica em pé
## girado só na guinada do tronco (piloto.comecar_post).

const XML := "res://data/ragdoll.xml"
const IMPACTO := Vector3(1.2, 0.8333333, 1.2)   # mRagdollImpactFactor (root.xml DefaultValues)
const IMPACTO_GIRO := 1.0                        # mRagdollAngularImpact
const ROLAMENTO := 5.0                           # mRagdollRoll
const MOLA := 5.0                                # mRagdollJointSpring
const CENTRO_FOLGA := 0.005                      # 0x24df20(0.005, 3.0)
const CONE_MAX := 150.0                          # 0x24ff20: sem cone acima disso
const SORTE_COTOVELO := 0.4                      # 0x196370
const SORTE_JOELHO := 0.2
const POST_V2 := 0.5                             # 0x19a528
const POST_W2 := 0.3
const POST_ALTURA := 0.23
const POST_COS := 0.7
const POST_MISTURA := 0.5                        # 0x195090(0.5, ...)
const MAX_RIVAIS := 2                            # 0x196200: DAT_0054d650 < 2
## NOSSO: o resolvedor das juntas
const ITERACOES := 20
const BETA := 0.8                                # fração do erro de posição corrigida por passo
const ITERACOES_POS := 8                         # projeção de posição antes dos impulsos
const PROJ_MIN := 0.02                           # folga da projeção: o resto fica pros impulsos (sem ela parado zumbia e não assentava)

## membro -> osso do piloto (ordem do Ragdoll.xml)
const OSSOS := ["ROOT", "head", "right_upper_arm", "right_lower_arm", "left_upper_arm",
	"left_lower_arm", "right_thigh", "right_calf", "left_thigh", "left_calf"]
const MOLAS := [2, 4, 6, 8]                      # juntas: cotovelo D, cotovelo E, joelho D, joelho E
const M := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))   # espelho do carro

static var ativos := 0                           # DAT_0054d650
static var _xml: Dictionary = {}

var membros: Array = []         # RigidBody3D
var _inv_m := PackedFloat32Array()
var _inv_i := PackedFloat32Array()
var _cons: Array = []           # {a, b, ra, rb (local do Godot), L, base, j (junta)}
var _molas: Array = []          # {j, v, x, alvo}
var _rng := RandomNumberGenerator.new()
var piloto = null               # carro/piloto/piloto.gd
var _sk_rel := Transform3D()    # esqueleto no frame do nó do piloto
var _l0_inv := Transform3D()    # tronco no espaço do esqueleto (no começo), invertido
var _ossos := PackedInt32Array()
var _mapa := PackedInt32Array() # osso -> membro (-1)
var _off: Array = []            # rotação do osso no frame do membro (no começo)
var v_corpo := Vector3.ZERO     # piloto+0x60 +0x20: velocidade do corpo do piloto (fica a da entrada)
var ligado := false
var erro := 0.0                 # testes: maior erro das juntas depois da projeção (o que vai pra tela)
var post := ""                  # clipe do Post_Crash ("" = ainda no ragdoll)
var terrain = null
var _contado := false


static func dados() -> Dictionary:
	if not _xml.is_empty():
		return _xml
	var x := XMLParser.new()
	if x.open(XML) != OK:
		return _xml
	var ms: Array = []
	var js: Array = []
	var cur = null
	var alvo := ""
	while x.read() == OK:
		if x.get_node_type() != XMLParser.NODE_ELEMENT:
			continue
		var nm := x.get_node_name()
		if nm == "Limb":
			cur = {"raio": float(x.get_named_attribute_value_safe("LimbRadius")),
				"massa": float(x.get_named_attribute_value_safe("Mass")),
				"n": int(x.get_named_attribute_value_safe("NumSpheres")),
				"esfera": float(x.get_named_attribute_value_safe("SphereRadius")),
				"pos": Vector3.ZERO, "ini": Vector3.ZERO, "fim": Vector3.ZERO, "extra": []}
			ms.append(cur)
			alvo = "membro"
		elif nm == "Joint":
			cur = {"folga": float(x.get_named_attribute_value_safe("SidewaysSlack")),
				"tras": float(x.get_named_attribute_value_safe("BackwardAngle")),
				"frente": float(x.get_named_attribute_value_safe("ForwardAngle")),
				"h": float(x.get_named_attribute_value_safe("Width")) * 0.5,
				"a": int(x.get_named_attribute_value_safe("Limb1")),
				"b": int(x.get_named_attribute_value_safe("Limb2")),
				"pos": Vector3.ZERO, "eixo": Vector3.RIGHT}
			js.append(cur)
			alvo = "junta"
		elif nm == "Sphere" and alvo == "membro":
			cur.extra.append({"raio": float(x.get_named_attribute_value_safe("Rad")), "pos": Vector3.ZERO})
			alvo = "esfera"
		elif nm in ["Pos", "Start", "End", "Axis"]:
			var v := Vector3(float(x.get_named_attribute_value_safe("X")),
				float(x.get_named_attribute_value_safe("Y")), float(x.get_named_attribute_value_safe("Z")))
			if alvo == "esfera":
				cur.extra[-1].pos = v
				alvo = "membro"
				cur = ms[-1]
			elif nm == "Pos":
				cur.pos = v
			elif nm == "Start":
				cur.ini = v
			elif nm == "End":
				cur.fim = v
			else:
				cur.eixo = v.normalized()
	_xml = {"membros": ms, "juntas": js}
	return _xml


## rival: só se houver menos de 2 ragdolls (0x196200); o jogador sempre
static func pode(rival: bool) -> bool:
	return not dados().is_empty() and (not rival or ativos < MAX_RIVAIS)


## monta os membros na pose de agora do piloto (0x196370) e dá a entrada
## (0x196298). v e w = velocidade e giro do veículo no passo anterior
func comecar(p, v: Vector3, w: Vector3, carro: PhysicsBody3D, semente: int) -> bool:
	var d := dados()
	if d.is_empty() or p == null or p.skel == null:
		return false
	piloto = p
	var sk: Skeleton3D = p.skel
	_ossos.clear()
	for nm in OSSOS:
		var b := sk.find_bone(nm)
		if b < 0:
			return false
		_ossos.append(b)
	_mapa.resize(sk.get_bone_count())
	_mapa.fill(-1)
	for i in _ossos.size():
		_mapa[_ossos[i]] = i
	_rng.seed = semente
	var g: Transform3D = sk.global_transform
	var root_r := sk.get_bone_global_rest(_ossos[0]).origin
	var neck := sk.find_bone("neck")
	var centro := (root_r + sk.get_bone_global_rest(neck).origin) * 0.5 if neck >= 0 else root_r
	var ms: Array = d.membros
	_off.clear()
	for i in ms.size():
		var m: Dictionary = ms[i]
		var b := _ossos[i]
		var pb: Transform3D = sk.get_bone_global_pose(b)
		var l: Transform3D
		if i == 0 and neck >= 0:
			# tronco: no meio de ROOT e neck, em pé ao longo da coluna (a
			# coluna do piloto vai inclinada; pela rotação do ROOT o pescoço
			# e os ombros ficavam 0.4 a 0.7 m fora das juntas)
			var pn: Vector3 = sk.get_bone_global_pose(neck).origin
			var yy := (pn - pb.origin).normalized()
			var xx := (pb.basis.x - yy * pb.basis.x.dot(yy)).normalized()
			l = Transform3D(Basis(xx, yy, xx.cross(yy)), (pb.origin + pn) * 0.5)
			_l0_inv = l.affine_inverse()
		else:
			# membro no osso: osso de agora x (descanso do osso)^-1 x lugar no XML
			var ref := Transform3D(Basis(), centro + m.pos)
			l = pb * sk.get_bone_global_rest(b).affine_inverse() * ref
		_off.append(l.basis.orthonormalized().inverse() * pb.basis.orthonormalized())
		var t: Transform3D = g * l * Transform3D(M, Vector3.ZERO)
		t.basis = t.basis.orthonormalized()
		var rb := RigidBody3D.new()
		rb.name = "Membro%d" % i
		rb.mass = m.massa
		rb.inertia = Vector3.ONE * 0.4 * m.massa * m.raio * m.raio
		rb.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
		rb.center_of_mass = Vector3.ZERO
		rb.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
		rb.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
		rb.collision_layer = 0
		rb.collision_mask = 1
		rb.continuous_cd = true
		rb.contact_monitor = true
		rb.max_contacts_reported = 4
		var n: int = maxi(int(m.n), 1)
		for k in n:
			var q: Vector3 = m.ini if n < 2 else (m.ini as Vector3).lerp(m.fim, float(k) / float(n - 1))
			_esfera(rb, M * q, m.esfera)
		for e in m.extra:
			_esfera(rb, M * (e.pos as Vector3), e.raio)
		add_child(rb)
		rb.global_transform = t
		if carro:
			rb.add_collision_exception_with(carro)
		rb.linear_velocity = v * IMPACTO
		rb.angular_velocity = w * IMPACTO_GIRO if i == 0 else Vector3.ZERO
		rb.reset_physics_interpolation()
		membros.append(rb)
		_inv_m.append(1.0 / m.massa)
		_inv_i.append(1.0 / (0.4 * m.massa * m.raio * m.raio))
	_juntas(ms, d.juntas)
	for j in MOLAS:
		_molas.append({"j": j, "v": 0.0, "x": 1.0, "alvo": 1.0})
	if _rng.randf() < SORTE_COTOVELO:
		_molas[0].alvo = 0.0
		_molas[1].alvo = 0.0
	if _rng.randf() < SORTE_JOELHO:
		_molas[2].alvo = 0.0
		_molas[3].alvo = 0.0
	v_corpo = v * IMPACTO
	# o piloto vem pro nó do ragdoll e passa a seguir o tronco
	_sk_rel = p.global_transform.affine_inverse() * g
	var gt: Transform3D = p.global_transform
	p.get_parent().remove_child(p)
	add_child(p)
	p.global_transform = gt
	p.reset_physics_interpolation()
	p.comecar_ragdoll()
	ligado = true
	ativos += 1
	_contado = true
	return true


func _esfera(rb: RigidBody3D, pos: Vector3, raio: float) -> void:
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = raio
	cs.shape = sp
	cs.position = pos
	rb.add_child(cs)


## as restrições das juntas no lugar de referência do XML (0x24ff20), em
## coordenadas do jogo; no Godot o ponto local é o espelho (M)
func _juntas(ms: Array, js: Array) -> void:
	for ji in js.size():
		var j: Dictionary = js[ji]
		var a: int = j.a
		var b: int = j.b
		var pa: Vector3 = ms[a].pos
		var pb: Vector3 = ms[b].pos
		var jw: Vector3 = pa + j.pos
		var e: Vector3 = j.eixo
		var h: float = j.h
		for s in [1.0, -1.0]:
			var q: Vector3 = jw + e * h * s
			_cons.append({"a": a, "b": b, "ra": M * (q - pa), "rb": M * (q - pb), "L": j.folga * h, "base": j.folga * h, "j": -1})
		_cons.append({"a": a, "b": b, "ra": M * (jw - pa), "rb": M * (jw - pb), "L": CENTRO_FOLGA, "base": CENTRO_FOLGA, "j": -1})
		if j.frente <= CONE_MAX:
			var u := Vector3(0, 0, 1)
			if e.dot(u) > 0.1:
				u = Vector3(0, 1, 0)
			var dd := e.cross(u).cross(e).normalized()
			var r := 10.0 * h
			var db := dd.rotated(e, deg_to_rad((float(j.frente) - float(j.tras)) * 0.5))
			var lmax := 2.0 * r * sin(deg_to_rad((float(j.frente) + float(j.tras)) * 0.25))
			_cons.append({"a": a, "b": b, "ra": M * (jw + dd * r - pa), "rb": M * (jw + db * r - pb), "L": lmax, "base": lmax, "j": ji})


## um passo de 50 Hz (car._physics_process, antes do passo do Godot)
func passo(dt: float) -> void:
	if not ligado:
		return
	var n := membros.size()
	var xs: Array = []
	var bs: Array = []
	var vs: Array = []
	var ws: Array = []
	var cont := 0
	for rb in membros:
		var t: Transform3D = rb.global_transform
		xs.append(t.origin)
		bs.append(t.basis.orthonormalized())
		vs.append(rb.linear_velocity)
		ws.append(rb.angular_velocity)
		cont += rb.get_contact_count()
	# 0x19a528: Post_Crash
	if _post_crash(xs[0], bs[0], vs[0], ws[0]):
		return
	# 0x19a180: rolamento no tronco (torque 5 x contatos x giro x dt)
	ws[0] = ws[0] - ws[0] * (ROLAMENTO * float(cont) * dt * dt * _inv_i[0])
	# molas dos cotovelos e joelhos (0x19a9c8 -> 0x250448: cone x valor)
	for mo in _molas:
		if mo.alvo < mo.x:
			mo.v += MOLA * (mo.x - mo.alvo) * dt
			mo.x -= mo.v * dt
			if mo.x < mo.alvo:
				mo.x = mo.alvo
				mo.v = 0.0
		else:
			mo.x = mo.alvo
			mo.v = 0.0
		for c in _cons:
			if c.j == mo.j:
				c.L = c.base * mo.x
	# juntas (NOSSO), cada restrição = distância máxima. 1º a posição (o
	# contato do Godot e o giro rápido abrem as juntas mais que os impulsos
	# seguram): projeção pela massa generalizada, sem empurrar pra baixo
	# membro que está no chão; depois os impulsos tiram a velocidade que abre
	var mexeu := PackedByteArray()
	mexeu.resize(n)
	mexeu.fill(0)
	var x0: Array = xs.duplicate()
	for _it in ITERACOES_POS:
		for c in _cons:
			var a: int = c.a
			var b: int = c.b
			var ra: Vector3 = bs[a] * (c.ra as Vector3)
			var rb: Vector3 = bs[b] * (c.rb as Vector3)
			var d: Vector3 = (xs[b] + rb) - (xs[a] + ra)
			var dist := d.length()
			var erro: float = dist - c.L - PROJ_MIN
			if erro <= 0.0 or dist < 1e-6:
				continue
			var nn := d / dist
			var rna := ra.cross(nn)
			var rnb := rb.cross(nn)
			var km: float = _inv_m[a] + _inv_m[b] + _inv_i[a] * rna.length_squared() + _inv_i[b] * rnb.length_squared()
			var lam_p := erro / km
			var p := nn * lam_p
			xs[a] += p * _inv_m[a]
			xs[b] -= p * _inv_m[b]
			bs[a] = _girar(bs[a], rna * (lam_p * _inv_i[a]))
			bs[b] = _girar(bs[b], rnb * (-lam_p * _inv_i[b]))
			mexeu[a] = 1
			mexeu[b] = 1
	for i in n:
		if mexeu[i] == 0:
			continue
		var x: Vector3 = xs[i]
		if membros[i].get_contact_count() > 0 and x.y < x0[i].y:
			x.y = x0[i].y
			xs[i] = x
		membros[i].global_transform = Transform3D(bs[i], x)
	erro = 0.0
	for c in _cons:
		var pa: Vector3 = xs[c.a] + bs[c.a] * (c.ra as Vector3)
		var pb: Vector3 = xs[c.b] + bs[c.b] * (c.rb as Vector3)
		erro = maxf(erro, pa.distance_to(pb) - float(c.L))
	var lam := PackedFloat32Array()
	lam.resize(_cons.size())
	lam.fill(0.0)
	for _it in ITERACOES:
		for k in _cons.size():
			var c: Dictionary = _cons[k]
			var a: int = c.a
			var b: int = c.b
			var ra: Vector3 = bs[a] * (c.ra as Vector3)
			var rb: Vector3 = bs[b] * (c.rb as Vector3)
			var d: Vector3 = (xs[b] + rb) - (xs[a] + ra)
			var dist := d.length()
			if dist < 1e-6:
				continue
			var nn := d / dist
			var erro: float = dist - c.L
			var vrel: Vector3 = (vs[b] + (ws[b] as Vector3).cross(rb)) - (vs[a] + (ws[a] as Vector3).cross(ra))
			var vn := vrel.dot(nn)
			var alvo := -erro / dt if erro <= 0.0 else -BETA * erro / dt
			var rna := ra.cross(nn)
			var rnb := rb.cross(nn)
			var km: float = _inv_m[a] + _inv_m[b] + _inv_i[a] * rna.length_squared() + _inv_i[b] * rnb.length_squared()
			var novo := maxf(lam[k] + (vn - alvo) / km, 0.0)
			var dl := novo - lam[k]
			if dl == 0.0:
				continue
			lam[k] = novo
			var imp := nn * dl
			vs[a] += imp * _inv_m[a]
			ws[a] += ra.cross(imp) * _inv_i[a]
			vs[b] -= imp * _inv_m[b]
			ws[b] -= rb.cross(imp) * _inv_i[b]
	for i in n:
		membros[i].linear_velocity = vs[i]
		membros[i].angular_velocity = ws[i]


static func _girar(b: Basis, dth: Vector3) -> Basis:
	var ang := dth.length()
	if ang < 1e-9:
		return b
	return (Basis(dth / ang, ang) * b).orthonormalized()


func _post_crash(x: Vector3, b: Basis, v: Vector3, w: Vector3) -> bool:
	if v.length_squared() >= POST_V2 or w.length_squared() >= POST_W2:
		return false
	var chao := 0.0
	var nch := Vector3.UP
	if terrain:
		chao = terrain.height_at(x.x, x.z)
		var e := 0.5
		nch = Vector3(terrain.height_at(x.x - e, x.z) - terrain.height_at(x.x + e, x.z), 2.0 * e,
			terrain.height_at(x.x, x.z - e) - terrain.height_at(x.x, x.z + e)).normalized()
	if (x - Vector3(x.x, chao, x.z)).dot(nch) >= POST_ALTURA:
		return false
	var f := b.z.dot(nch)                # frente do tronco (+0x80)
	if f > POST_COS:
		post = "POST_CRASH_ON_BACK"
	elif f < -POST_COS:
		post = "POST_CRASH_ON_FRONT"
	else:
		return false
	_desligar()
	piloto.comecar_post(post, POST_MISTURA)
	return true


## reposição com o ragdoll ainda ligado: sai do contador já (o queue_free
## só tira no fim do quadro, e o rival seguinte já olha o contador)
func parar() -> void:
	_desligar()


## 0x251a10(rg, 0): membros fora do mundo (o piloto fica onde está)
func _desligar() -> void:
	ligado = false
	for rb in membros:
		rb.freeze = true
		rb.collision_mask = 0
	if _contado:
		ativos -= 1
		_contado = false


## a pose do esqueleto pelos membros (depois do passo; o nó do piloto segue
## o tronco e os ossos mapeados tomam a rotação do membro)
func pose() -> void:
	if not ligado or piloto == null:
		return
	var sk: Skeleton3D = piloto.skel
	var gt: Transform3D = membros[0].global_transform * Transform3D(M, Vector3.ZERO) * _l0_inv
	piloto.global_transform = gt * _sk_rel.affine_inverse()
	var gi := gt.affine_inverse()
	var rots: Array = []
	for i in membros.size():
		rots.append((gi * membros[i].global_transform * Transform3D(M, Vector3.ZERO)).basis.orthonormalized() * (_off[i] as Basis))
	piloto.pose_membros(_mapa, rots)


## corpo do piloto (0x19a180: piloto+0x60 = tronco) pra câmera da queda:
## posição, frente = coluna (linha +0x50; RAM do caindo.p2s) e a velocidade
## que ficou da entrada
func tronco() -> Transform3D:
	return membros[0].get_global_transform_interpolated() if not membros.is_empty() else global_transform


func contatos() -> int:
	var c := 0
	for rb in membros:
		c += rb.get_contact_count()
	return c


func _exit_tree() -> void:
	if _contado:
		ativos -= 1
		_contado = false
