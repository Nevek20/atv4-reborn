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
## NOSSO: as juntas viram Generic6DOF do Godot (o solver dele resolve junta e
## contato juntos; o nosso de antes, projeção + impulsos, brigava com o
## contato: 70 a 127 saltos de mais de 25 graus num passo por queda); o
## contato com o chão é o do Godot, com o atrito e o quique do jogo
## (_limites_atrito: 2.0, deslizando 0.4, quique 0.2, 0x2515e4 / 0x24ea18). O esqueleto segue os membros só
## pela rotação dos ossos mapeados (os comprimentos ficam os do piloto), no
## _process com o transform interpolado. No Post_Crash o nó do piloto fica
## com a rotação inteira do tronco, como no jogo (0x19a180; o clipe é gravado
## deitado; piloto.comecar_post).

const XML := "res://data/ragdoll.xml"
const Melhorias := preload("res://melhorias.gd")
const Musculos := preload("res://carro/fisica/ragdoll_musculos.gd")
const PROTEGE := "ragdoll_protege"
## NOSSO (ragdoll_protege): ombro aberto como o de gente (o do jogo só sobe e
## desce de lado, [-70, 20]): dobradiça, pra frente/trás e torção (graus)
const OMBRO_X := 110.0
const OMBRO_Y := 80.0
const OMBRO_Z := 130.0                            # torção: o cotovelo do jogo dobra pra frente, pra mão subir na cabeça o braço gira ~120
const COTOVELO := 145.0                           # gente dobra ~145 (o jogo: 110); com 110 a mão não chega na cabeça
const IMPACTO := Vector3(1.2, 0.8333333, 1.2)   # mRagdollImpactFactor (root.xml DefaultValues)
const IMPACTO_GIRO := 1.0                        # mRagdollAngularImpact
const ROLAMENTO := 5.0                           # mRagdollRoll
const MOLA := 5.0                                # mRagdollJointSpring
const CONE_MAX := 150.0                          # 0x24ff20: sem cone acima disso
const SORTE_COTOVELO := 0.4                      # 0x196370
const SORTE_JOELHO := 0.2
const POST_V2 := 0.5                             # 0x19a528
const POST_W2 := 0.3
const POST_ALTURA := 0.23
const POST_COS := 0.7
const POST_MISTURA := 0.5                        # 0x195090(0.5, ...)
const MAX_RIVAIS := 2                            # 0x196200: DAT_0054d650 < 2
const ATRITO := 2.0                              # 0x2515e4: o leitor do XML grava 2.0 no +0xd8 (corpo+0xb8) de todo membro
const QUIQUE := 0.2                              # 0x240a00: descrição padrão do corpo [9] -> +0xbc
const DESLIZA := 0.1                             # 0x24ea18: deslizando acima disso o atrito vale x 0.2
const DESLIZA_FATOR := 0.2
const V_MAX := 60.0                              # 0x24c658: cada eixo da velocidade antes de integrar
const W_MAX := 10.0                              # cada eixo do giro (rad/s)
const REDE_E := 0.25                             # rede do chão (NOSSO): meio passo da normal do relevo (m)
const ATRITO_VEICULO := 0.2                      # NOSSO: o lado do veículo no contato (sem RAM; 0.2 = descrição padrão de corpo 0x240a00 [8])
const CASCO_BAIXO := -0.9                        # 0x24ea18: contato 0x10e1 com normal.y < -0.9 é ignorado
const VIES_FOLGA := 0.005                        # 0x24f318: viés do contato = (fundo - 0.005) / (5 dt), até 20 m/s
const VIES_PASSOS := 5.0
const VIES_MAX := 20.0
const FOLGA_CASCO := 0.1                         # olha o contato um pouco antes (o passo do Godot vem depois)
const CARRO_PERTO := 6.0                         # carro mais longe que isso do tronco nem confere (m)

## membro -> osso do piloto (ordem do Ragdoll.xml)
const OSSOS := ["ROOT", "head", "right_upper_arm", "right_lower_arm", "left_upper_arm",
	"left_lower_arm", "right_thigh", "right_calf", "left_thigh", "left_calf"]
const MOLAS := [2, 4, 6, 8]                      # juntas: cotovelo D, cotovelo E, joelho D, joelho E
const M := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))   # espelho do carro

static var ativos := 0                           # DAT_0054d650
static var rede_chao := true                     # testes: false mostra o membro preso sem a rede
static var _xml: Dictionary = {}

var membros: Array = []         # RigidBody3D
var _mat: Array = []            # PhysicsMaterial de cada membro (atrito por passo)
var _inv_i := PackedFloat32Array()
var _jr: Array = []             # juntas: {rid, a, b, ra, rb (local do Godot), lo, hi (X do Godot, rad)}
var _molas: Array = []          # {j, v, x, alvo}
var musculos = null             # ragdoll_musculos.gd (NOSSO, melhoria ragdoll_protege)
var _rng := RandomNumberGenerator.new()
var piloto = null               # carro/piloto/piloto.gd
var _sk_rel := Transform3D()    # esqueleto no frame do nó do piloto
var _l0_inv := Transform3D()    # tronco no espaço do esqueleto (no começo), invertido
var _ossos := PackedInt32Array()
var _mapa := PackedInt32Array() # osso -> membro (-1)
var _off: Array = []            # rotação do osso no frame do membro (no começo)
var _poff: Array = []           # origem do osso no frame do membro (no começo)
var v_corpo := Vector3.ZERO     # piloto+0x60 +0x20: velocidade do corpo do piloto (fica a da entrada)
var ligado := false
var erro := 0.0                 # testes: maior distância entre os 2 lados de uma junta (m)
var post := ""                  # clipe do Post_Crash ("" = ainda no ragdoll)
var terrain = null
var _contado := false
var _carros: Array = []         # {no, cascos: [CollisionShape3D], graca, ex: Array[bool] por membro}
var _veiculos: Dictionary = {}  # id do objeto -> true (os carros de _carros)
# contatos do tronco (corpo +0x180, nº +0x18c) que a voz de dor lê (0x36ee70, som/sfx_carro.gd)
var contato_tronco := false     # o tronco tem contato no passo
var vn_tronco := 0.0            # vn do contato que o laço escolhe (+0x64; < 0 = chegando)
var n_tronco := Vector3.ZERO    # normal dele (+0x30, pro membro)
var _v0_ant := Vector3.ZERO     # tronco: velocidade e giro que entraram no passo do Godot
var _w0_ant := Vector3.ZERO
var _casco_tronco: Array = []   # [vn, n] do tronco no casco do próprio ATV (_empurra_casco)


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
	_poff.clear()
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
		_poff.append(l.affine_inverse() * pb.origin)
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
		var pm := PhysicsMaterial.new()
		pm.friction = ATRITO
		pm.rough = true      # contra o chão vale o do membro (no Godot seria o menor: o terreno tem 1.0)
		pm.bounce = QUIQUE
		rb.physics_material_override = pm
		_mat.append(pm)
		var n: int = maxi(int(m.n), 1)
		for k in n:
			var q: Vector3 = m.ini if n < 2 else (m.ini as Vector3).lerp(m.fim, float(k) / float(n - 1))
			_esfera(rb, M * q, m.esfera)
		for e in m.extra:
			_esfera(rb, M * (e.pos as Vector3), e.raio)
		add_child(rb)
		rb.global_transform = t
		rb.linear_velocity = v * IMPACTO
		rb.angular_velocity = w * IMPACTO_GIRO if i == 0 else Vector3.ZERO
		rb.reset_physics_interpolation()
		if i == 0:
			_v0_ant = rb.linear_velocity
			_w0_ant = rb.angular_velocity
		membros.append(rb)
		_inv_i.append(1.0 / (0.4 * m.massa * m.raio * m.raio))
	_juntas(ms, d.juntas)
	_achar_carros(carro)
	if Melhorias.ligada(PROTEGE):
		musculos = Musculos.new(self)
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
	# o desenho vai no _process pelo transform interpolado dos membros
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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


## as juntas do XML (0x24ff20) como Generic6DOF. Frame no lugar de referência
## do XML (no descanso todo membro tem base identidade, então o mesmo frame
## nos 2), X = eixo da junta. O 6DOF do Godot mede o X de B^-1 A, e o
## espelho (M) do local inverte o giro de novo: o ângulo dele é o do jogo,
## Limb2 em [-Fwd, Back] (conferido na pose de pilotar: joelho 82 graus,
## dentro de [10, 100]; com o sinal trocado o joelho dobrava pra trás). Hastes
## (SidewaysSlack x h a h do centro) = Y e Z até 2 asin(folga / 2); o centro
## (0.005 m, 0x24df20) = posição presa.
func _juntas(ms: Array, js: Array) -> void:
	var ps := PhysicsServer3D
	for ji in js.size():
		var j: Dictionary = js[ji]
		var a: int = j.a
		var b: int = j.b
		var jw: Vector3 = (ms[a].pos as Vector3) + j.pos
		var e: Vector3 = j.eixo
		var u := Vector3.UP if absf(e.y) < 0.9 else Vector3(0, 0, 1)
		u = (u - e * u.dot(e)).normalized()
		var x := (M * e).normalized()
		var y := (M * u).normalized()
		var bas := Basis(x, y, x.cross(y))
		var fa := Transform3D(bas, M * (jw - (ms[a].pos as Vector3)))
		var fb := Transform3D(bas, M * (jw - (ms[b].pos as Vector3)))
		var rid := ps.joint_create()
		ps.joint_make_generic_6dof(rid, (membros[a] as RigidBody3D).get_rid(), fa, (membros[b] as RigidBody3D).get_rid(), fb)
		ps.joint_disable_collisions_between_bodies(rid, true)
		var lado := 2.0 * asin(clampf(float(j.folga) * 0.5, 0.0, 1.0))
		var lado_z := lado
		var lo := -deg_to_rad(float(j.frente))
		var hi := deg_to_rad(float(j.tras))
		var cone: bool = float(j.frente) <= CONE_MAX
		var ombro := a == 0 and (b == 2 or b == 4)
		var cotovelo := (a == 2 and b == 3) or (a == 4 and b == 5)
		if ombro and Melhorias.ligada(PROTEGE):
			lo = -deg_to_rad(OMBRO_X)
			hi = deg_to_rad(OMBRO_X)
			lado = deg_to_rad(OMBRO_Y)
			lado_z = deg_to_rad(OMBRO_Z)
		elif cotovelo and Melhorias.ligada(PROTEGE):
			lo = -deg_to_rad(COTOVELO) if lo < -0.01 else lo
			hi = deg_to_rad(COTOVELO) if hi > 0.01 else hi
		for ax in 3:
			ps.generic_6dof_joint_set_flag(rid, ax, PhysicsServer3D.G6DOF_JOINT_FLAG_ENABLE_LINEAR_LIMIT, true)
			ps.generic_6dof_joint_set_param(rid, ax, PhysicsServer3D.G6DOF_JOINT_LINEAR_LOWER_LIMIT, 0.0)
			ps.generic_6dof_joint_set_param(rid, ax, PhysicsServer3D.G6DOF_JOINT_LINEAR_UPPER_LIMIT, 0.0)
			ps.generic_6dof_joint_set_flag(rid, ax, PhysicsServer3D.G6DOF_JOINT_FLAG_ENABLE_ANGULAR_LIMIT, ax != 0 or cone)
			var lx := lado if ax == 1 else lado_z
			ps.generic_6dof_joint_set_param(rid, ax, PhysicsServer3D.G6DOF_JOINT_ANGULAR_LOWER_LIMIT, lo if ax == 0 else -lx)
			ps.generic_6dof_joint_set_param(rid, ax, PhysicsServer3D.G6DOF_JOINT_ANGULAR_UPPER_LIMIT, hi if ax == 0 else lx)
		_jr.append({"rid": rid, "a": a, "b": b, "ra": fa.origin, "rb": fb.origin, "lo": lo, "hi": hi, "y": lado, "z": lado_z, "bas": bas})


## ângulo de agora da junta k = o do 6DOF (euler X de B^-1 A) = o do jogo
func angulo(k: int) -> float:
	var jr: Dictionary = _jr[k]
	var ra: Basis = (membros[jr.a] as RigidBody3D).global_transform.basis.orthonormalized()
	var rb: Basis = (membros[jr.b] as RigidBody3D).global_transform.basis.orthonormalized()
	var d: Dictionary = dados().juntas[k]
	var e: Vector3 = d.eixo
	var u := Vector3.UP if absf(e.y) < 0.9 else Vector3(0, 0, 1)
	u = (u - e * u.dot(e)).normalized()
	var x := (M * e).normalized()
	var y := (M * u).normalized()
	var bas := Basis(x, y, x.cross(y))
	var rel := (rb * bas).inverse() * (ra * bas)
	return atan2(-rel.z.y, rel.z.z)   # euler X (matrixToEulerXYZ)


## um passo de 50 Hz (car._physics_process, antes do passo do Godot)
func passo(dt: float) -> void:
	if not ligado:
		return
	_contatos_tronco()
	var t0: Transform3D = membros[0].global_transform
	var w0: Vector3 = membros[0].angular_velocity
	# 0x19a528: Post_Crash
	if _post_crash(t0.origin, t0.basis.orthonormalized(), membros[0].linear_velocity, w0):
		return
	# 0x19a180: rolamento no tronco (torque 5 x contatos x giro x dt)
	membros[0].angular_velocity = w0 - w0 * (ROLAMENTO * float(contatos()) * dt * dt * _inv_i[0])
	_limites_atrito()
	_rede_chao()
	_carros_passo(dt)
	if musculos:
		musculos.passo(dt)
	# molas dos cotovelos e joelhos (0x19a9c8 -> 0x250448: cone x valor): a
	# distância máxima do cone x valor = meia abertura 2 asin(x sen(meia / 2)).
	# Com os músculos (NOSSO) as molas não entram: travar o cotovelo no meio
	# brigava com a pose de proteção
	for mo in (_molas if musculos == null else []):
		if mo.alvo < mo.x:
			mo.v += MOLA * (mo.x - mo.alvo) * dt
			mo.x -= mo.v * dt
			if mo.x < mo.alvo:
				mo.x = mo.alvo
				mo.v = 0.0
		else:
			mo.x = mo.alvo
			mo.v = 0.0
		var jr: Dictionary = _jr[mo.j]
		var meio: float = (jr.hi + jr.lo) * 0.5
		var meia := 2.0 * asin(clampf(float(mo.x) * sin((jr.hi - jr.lo) * 0.25), 0.0, 1.0))
		PhysicsServer3D.generic_6dof_joint_set_param(jr.rid, 0, PhysicsServer3D.G6DOF_JOINT_ANGULAR_LOWER_LIMIT, meio - meia)
		PhysicsServer3D.generic_6dof_joint_set_param(jr.rid, 0, PhysicsServer3D.G6DOF_JOINT_ANGULAR_UPPER_LIMIT, meio + meia)
	erro = 0.0
	for jr in _jr:
		var pa: Vector3 = (membros[jr.a] as RigidBody3D).global_transform * (jr.ra as Vector3)
		var pb: Vector3 = (membros[jr.b] as RigidBody3D).global_transform * (jr.rb as Vector3)
		erro = maxf(erro, pa.distance_to(pb))
	_v0_ant = membros[0].linear_velocity
	_w0_ant = membros[0].angular_velocity


## Contatos do tronco pra voz de dor (0x36ee70 lê o corpo do membro 0: lista
## +0x180, nº +0x18c). vn = velocidade relativa na normal ANTES do impulso
## (+0x64, gravada no 1º passe do 0x24ea18 com a velocidade do começo do
## passo; < 0 = chegando), normal +0x30 pro membro. O laço pega o próximo
## contato enquanto o vn escolhido for <= +0x60, que é sempre 0 (só o
## construtor 0x24d7e8 grava): vale o 1º com vn > 0 ou o último. Aqui: os
## contatos do Godot do passo que acabou, com a velocidade que entrou nele
## (_v0_ant), e os do casco do próprio ATV (_empurra_casco, mesmo passo).
func _contatos_tronco() -> void:
	var lista: Array = []
	var rb: RigidBody3D = membros[0]
	var st := PhysicsServer3D.body_get_direct_state(rb.get_rid())
	if st:
		var x: Vector3 = st.transform.origin + st.center_of_mass
		for k in st.get_contact_count():
			var p := st.get_contact_local_position(k)
			var n := st.get_contact_local_normal(k)
			if n.dot(x - p) < 0.0:
				n = -n
			var vp := _v0_ant + _w0_ant.cross(p - x)
			lista.append([(vp - st.get_contact_collider_velocity_at_position(k)).dot(n), n])
	lista.append_array(_casco_tronco)
	_casco_tronco.clear()
	contato_tronco = not lista.is_empty()
	vn_tronco = 0.0
	n_tronco = Vector3.ZERO
	for c in lista:
		if vn_tronco <= 0.0:
			vn_tronco = c[0]
			n_tronco = c[1]


## 0x24c658: antes de integrar, cada eixo da velocidade fica em [-60, 60] e
## do giro em [-10, 10]. No jogo o limite vale DEPOIS dos impulsos do contato
## e antes de mover (0x24fd30: 0x24f318 impulsos -> 0x24fa60 / 0x24c658
## limite -> 0x24fae8 / 0x24ca08 move); o Godot move com o que sai do solver
## (a canela batendo a 20 m/s saía a 45 a 57 rad/s). Desfazer depois do passo
## o giro além do limite foi testado e reprovado pela medida: as juntas
## abriam 0.26 m (0.09 sem) e 24 vai-e-volta (13); a rede do chão resolve o
## membro preso no relevo sem isso.
## 0x24ea18: o atrito do contato é min(atrito x impulso normal, o que para o
## deslize) e, deslizando a mais de 0.1 m/s no ponto de contato, x 0.2
## (abaixo de 0.01 nada). Contra o chão (sem corpo do outro lado) vale o do
## membro (2.0, deslizando 0.4): no Godot o par usaria o menor dos 2 (o
## terreno tem 1.0), o rough faz valer o do membro. Contra um corpo vale o
## MENOR dos 2: membro encostando num veículo fica com min(2.0,
## ATRITO_VEICULO) sem o rough. NOSSO: a escolha é por membro, pelos contatos
## do passo anterior (no jogo é por contato, dentro do solver).
func _limites_atrito() -> void:
	for i in membros.size():
		var rb: RigidBody3D = membros[i]
		var v := rb.linear_velocity
		var w := rb.angular_velocity
		var vc := v.clamp(Vector3.ONE * -V_MAX, Vector3.ONE * V_MAX)
		var wc := w.clamp(Vector3.ONE * -W_MAX, Vector3.ONE * W_MAX)
		if vc != v:
			rb.linear_velocity = vc
		if wc != w:
			rb.angular_velocity = wc
		var st := PhysicsServer3D.body_get_direct_state(rb.get_rid())
		var vt := 0.0
		var no_carro := false
		if st:
			for k in st.get_contact_count():
				var rel := st.get_contact_local_velocity_at_position(k) - st.get_contact_collider_velocity_at_position(k)
				var n := st.get_contact_local_normal(k)
				vt = maxf(vt, (rel - n * rel.dot(n)).length())
				if _veiculos.has(st.get_contact_collider_id(k)):
					no_carro = true
		var f := minf(ATRITO, ATRITO_VEICULO) if no_carro else ATRITO
		if vt > DESLIZA:
			f *= DESLIZA_FATOR
		var pm: PhysicsMaterial = _mat[i]
		if pm.friction != f:
			pm.friction = f
		if pm.rough == no_carro:
			pm.rough = not no_carro


## O ragdoll bate nos veículos (0x154cf0, 2º laço: todo corpo dinâmico
## registrado no mundo, sem pular o próprio; o 0x1fe280 registra o corpo do
## veículo +0x9f0 pelo 0x13e0b0). Contato tipo 0x10e1 (0x24d490): só o membro
## leva o impulso (aqui: camada 0, o carro não enxerga o membro) e com a
## normal pro membro de y < -0.9 (o veículo por cima, empurrando pra baixo)
## o 0x24ea18 ignora. Aqui: casco do carro = as esferas do VehicleWorld.hsc;
## o membro com algum contato assim fica sem colidir com aquele carro no
## passo (o Godot não ignora contato por contato).
## O piloto sentado começa dentro do casco do PRÓPRIO ATV (tronco 0.25 m,
## coxas 0.24, canelas 0.21). O contato do jogo empurra pra fora pelo viés
## (fundo - 0.005) / (5 dt), até 20 m/s (2.5 m/s com 0.25 m); o do Godot
## corrige 0.8 x o fundo num passo (o tronco pulava 0.2 m). Então esses
## membros ficam fora do contato do Godot até sair e o empurrão é a conta do
## 0x24ea18 (_empurra_casco).
func _achar_carros(proprio: PhysicsBody3D) -> void:
	_carros.clear()
	_veiculos.clear()
	var pai := get_parent()
	if pai == null:
		return
	for no in pai.get_children():
		if not (no is RigidBody3D and "wheels" in no):
			continue
		var cascos: Array = []
		for c in no.get_children():
			if c is CollisionShape3D and str(c.name).begins_with("Casco") and c.shape is SphereShape3D:
				cascos.append(c)
		if cascos.is_empty():
			continue
		var ex: Array = []
		var graca: Array = []
		for rb in membros:
			var dentro: bool = no == proprio and _fundo_casco(rb, no, cascos, 0.0)[0] > 0.0
			ex.append(dentro)
			graca.append(dentro)
			if dentro:
				(rb as RigidBody3D).add_collision_exception_with(no)
		_carros.append({"no": no, "cascos": cascos, "ex": ex, "graca": graca})
		_veiculos[no.get_instance_id()] = true


## [maior fundo membro x casco (m, negativo = longe), algum contato com o
## carro por cima (normal pro membro y < -0.9)] contando até FOLGA_CASCO
func _fundo_casco(rb: RigidBody3D, no: Node3D, cascos: Array, folga: float) -> Array:
	var fundo := -INF
	var baixo := false
	var tm := rb.global_transform
	var tc := no.global_transform
	for c in rb.get_children():
		if not c is CollisionShape3D:
			continue
		var cp: Vector3 = tm * (c as CollisionShape3D).position
		var r: float = ((c as CollisionShape3D).shape as SphereShape3D).radius
		for k in cascos:
			var ck: Vector3 = tc * (k as CollisionShape3D).position
			var dd := cp.distance_to(ck)
			var f: float = r + ((k as CollisionShape3D).shape as SphereShape3D).radius - dd
			fundo = maxf(fundo, f)
			if f > -folga and dd > 1e-4 and (cp.y - ck.y) / dd < CASCO_BAIXO:
				baixo = true
	return [fundo, baixo]


func _carros_passo(dt: float) -> void:
	var tronco: Vector3 = membros[0].global_position
	for cd in _carros:
		var no = cd.no
		if not is_instance_valid(no):
			continue
		var perto: bool = (no as Node3D).global_position.distance_to(tronco) < CARRO_PERTO
		for i in membros.size():
			var rb: RigidBody3D = membros[i]
			var quer := false
			if perto or cd.ex[i]:
				var fb := _fundo_casco(rb, no, cd.cascos, FOLGA_CASCO)
				cd.graca[i] = cd.graca[i] and fb[0] > 0.0
				if cd.graca[i]:
					_empurra_casco(i, no, cd.cascos, dt)
				quer = cd.graca[i] or fb[1]
			if quer != cd.ex[i]:
				if quer:
					rb.add_collision_exception_with(no)
				else:
					rb.remove_collision_exception_with(no)
				cd.ex[i] = quer


## 0x24ea18 num membro que começou dentro do casco: um passe por contato
## (esfera x esfera do casco), só o membro leva o impulso (0x10e1), normal
## pro membro com y < -0.9 ignorada; alvo = max(-quique x vn, viés), viés =
## (fundo - 0.005) / (5 dt) até 20; impulso = (alvo - vn) / massa efetiva.
## O atrito do contato fica de fora (o membro sai em poucos passos).
func _empurra_casco(i: int, no: RigidBody3D, cascos: Array, dt: float) -> void:
	var rb: RigidBody3D = membros[i]
	var tm := rb.global_transform
	var tc := no.global_transform
	var x := tm.origin
	var inv_m := 1.0 / rb.mass
	var inv_i: float = _inv_i[i]
	for c in rb.get_children():
		if not c is CollisionShape3D:
			continue
		var cp: Vector3 = tm * (c as CollisionShape3D).position
		var r: float = ((c as CollisionShape3D).shape as SphereShape3D).radius
		for k in cascos:
			var ck: Vector3 = tc * (k as CollisionShape3D).position
			var dd := cp.distance_to(ck)
			var fundo: float = r + ((k as CollisionShape3D).shape as SphereShape3D).radius - dd
			if fundo <= 0.0 or dd < 1e-4:
				continue
			var n := (cp - ck) / dd
			if n.y < CASCO_BAIXO:
				if i == 0:
					_casco_tronco.append([0.0, n])         # o 0x24ea18 zera o +0x64 e sai
				continue
			var pc := cp - n * r                          # ponto do contato
			var rc := pc - x
			var vp := rb.linear_velocity + rb.angular_velocity.cross(rc)
			var vo := no.linear_velocity + no.angular_velocity.cross(pc - tc.origin)
			var vn := (vp - vo).dot(n)
			if i == 0:
				_casco_tronco.append([vn, n])
			var alvo := maxf(-QUIQUE * vn, minf((fundo - VIES_FOLGA) / (VIES_PASSOS * dt), VIES_MAX))
			if alvo <= vn:
				continue
			var rn := rc.cross(n)
			var j := (alvo - vn) / (inv_m + rn.dot(rn) * inv_i)
			rb.linear_velocity += n * (j * inv_m)
			rb.angular_velocity += rn * (j * inv_i)


## NOSSO (diferença do Godot): o HeightMapShape3D é uma superfície de
## triângulos; esfera com o centro do lado de baixo é empurrada pra BAIXO e o
## membro fica preso no relevo (o resto do corpo puxando pela junta). No jogo
## o giro fica em 10 rad/s antes de mover; no Godot a canela batendo a 20 m/s
## sai a 45 a 57 rad/s e gira pra dentro do relevo num passo (tests/
## teste_ragdoll_chao, 4 quedas a 25 m/s no RX01: sem a rede o centro fica
## abaixo até 10 passos seguidos, com ela até 2).
## Aqui o membro com o centro de uma esfera abaixo do relevo volta pra cima
## (encostando, sem a velocidade pra dentro do chão). O relevo não tem caverna:
## abaixo dele nunca é lugar de membro.
func _rede_chao() -> void:
	if terrain == null or not rede_chao:
		return
	for i in membros.size():
		var rb: RigidBody3D = membros[i]
		var t := rb.global_transform
		var sobe := 0.0
		var n := Vector3.UP
		for c in rb.get_children():
			if not c is CollisionShape3D:
				continue
			var cp: Vector3 = t * (c as CollisionShape3D).position
			var h: float = terrain.height_at(cp.x, cp.z)
			if cp.y > h:
				continue
			var e := REDE_E
			var nc := Vector3(terrain.height_at(cp.x - e, cp.z) - terrain.height_at(cp.x + e, cp.z), 2.0 * e,
				terrain.height_at(cp.x, cp.z - e) - terrain.height_at(cp.x, cp.z + e)).normalized()
			var dist := (cp - Vector3(cp.x, h, cp.z)).dot(nc)
			var r: float = ((c as CollisionShape3D).shape as SphereShape3D).radius
			if dist < 0.0 and r - dist > sobe:
				sobe = r - dist
				n = nc
		if sobe <= 0.0:
			continue
		t.origin += n * sobe
		rb.global_transform = t
		var vn := rb.linear_velocity.dot(n)
		if vn < 0.0:
			rb.linear_velocity -= n * vn


## normal do relevo embaixo de x (o 0x19a528 compara o tronco com ela)
func _normal_chao(x: Vector3) -> Vector3:
	if terrain == null:
		return Vector3.UP
	var e := 0.5
	return Vector3(terrain.height_at(x.x - e, x.z) - terrain.height_at(x.x + e, x.z), 2.0 * e,
		terrain.height_at(x.x, x.z - e) - terrain.height_at(x.x, x.z + e)).normalized()


## o tronco de costas ou de bruços (a 2ª metade da regra do Post_Crash):
## a melhoria ragdoll_protege só estica quando ele está de lado
func deitado_reto() -> bool:
	var t0: Transform3D = membros[0].global_transform
	return absf(t0.basis.orthonormalized().z.dot(_normal_chao(t0.origin))) > POST_COS


func _post_crash(x: Vector3, b: Basis, v: Vector3, w: Vector3) -> bool:
	if v.length_squared() >= POST_V2 or w.length_squared() >= POST_W2:
		return false
	var chao: float = terrain.height_at(x.x, x.z) if terrain else 0.0
	var nch := _normal_chao(x)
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
	_soltar_juntas()
	if is_instance_valid(piloto):
		piloto.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
		piloto.reset_physics_interpolation()
	for rb in membros:
		rb.freeze = true
		rb.collision_mask = 0
	if _contado:
		ativos -= 1
		_contado = false


## a pose do esqueleto pelos membros: o nó do piloto segue o tronco e cada
## osso mapeado vai preso no membro dele (rotação e origem do começo no frame
## do membro; só pela rotação a corrente somava a diferença do esqueleto pro
## XML, o joelho do piloto fica 8 cm abaixo do do XML, e o pé desenhado
## entrava 0.5 m no chão). Os ossos de fora seguem o pai.
func _process(_dt: float) -> void:
	pose(true)


func pose(interp := false) -> void:
	if not ligado or piloto == null:
		return
	var ts: Array = []
	for rb in membros:
		ts.append((rb as RigidBody3D).get_global_transform_interpolated() if interp else (rb as RigidBody3D).global_transform)
	var gt: Transform3D = (ts[0] as Transform3D) * Transform3D(M, Vector3.ZERO) * _l0_inv
	piloto.global_transform = gt * _sk_rel.affine_inverse()
	var gi := gt.affine_inverse()
	var rots: Array = []
	var ors: Array = []
	for i in membros.size():
		var li: Transform3D = gi * (ts[i] as Transform3D) * Transform3D(M, Vector3.ZERO)
		rots.append(li.basis.orthonormalized() * (_off[i] as Basis))
		ors.append(li * (_poff[i] as Vector3))
	piloto.pose_membros(_mapa, rots, ors)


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


func _soltar_juntas() -> void:
	for jr in _jr:
		PhysicsServer3D.free_rid(jr.rid)
	_jr.clear()


func _exit_tree() -> void:
	_soltar_juntas()
	if _contado:
		ativos -= 1
		_contado = false
