extends RefCounted
## NOSSO (melhoria "ragdoll_protege", o Matheus pediu: "rigidez parecida com
## a vida real, posição fetal pra defender a pancada, braço na cabeça, estilo
## Euphoria"). O jogo não tem: o ragdoll dele é mole (só as molas dos
## cotovelos e joelhos, 0x19a9c8). Aqui cada junta tem um músculo que puxa o
## membro de baixo pra uma pose de proteção:
##  - fetal: quadril e joelho dobrados, queixo no peito;
##  - braços na cabeça: ombro pra frente e pra cima (o ombro do jogo só sobe
##    e desce de lado; com a melhoria a junta abre, ragdoll._juntas), cotovelo
##    todo dobrado.
## Músculo = servo nos 3 ângulos da junta, os mesmos do limite do 6DOF
## (euler XYZ de Fb^-1 Fa, eixos do calculateAngleInfo do Godot): o caminho
## até a pose fica dentro da faixa (pelo giro mais curto o braço cruzava o
## limite e ficava preso no batente). Em cada eixo o servo quer a velocidade
## GANHO x (alvo - ângulo) e põe o torque que levaria a velocidade relativa
## dos 2 membros até ela nesse passo (pela inércia deles): é o motor do 6DOF,
## que o GodotPhysics não tem. Mola dura explícita a 50 Hz tremia. Torque
## igual e contrário nos 2 membros (não mexe no momento do corpo todo), com
## teto de força de gente: a pancada forte ainda dobra e joga o membro
## ("firme mas solto"). A força entra depois do tempo de reação, cansa com o
## tempo e, quando o corpo desacelera, estica de leve (pernas retas, braços
## do lado do corpo) e solta: encolhido ele parava de lado, comprido tomba de
## costas ou de bruços e entra o Post_Crash do jogo.

const GANHO := 12.0           # 1/s: velocidade que o servo quer por rad de erro
const SUAVE := 0.35           # fração da correção por passo (o motor do 6DOF do Bullet usa 0.5): 1 tremia
const RATE_MAX := 10.0        # rad/s (o giro do membro no jogo também para em 10, 0x24c658)
## teto do torque (N m), ordem de grandeza da força isométrica de gente
## adulta (NOSSO): pescoço 25, ombro 60, cotovelo 50, quadril 120, joelho 90
const TETO := [25.0, 60.0, 50.0, 60.0, 50.0, 120.0, 90.0, 120.0, 90.0]
const REACAO := 0.12          # s até começar a reagir (gente: ~0.1 a 0.2)
const SOBE := 6.0             # força por s ao contrair
const SOLTA := 2.5            # força por s ao relaxar
const CANSA_INI := 2.0        # s de esforço antes de cansar
const CANSA_TAXA := 0.35      # força perdida por s cansando
const CANSA_MIN := 0.35
const QUIQUE_MAX := 1.0       # m/s pra cima encostando no chão (ver passo)
const V_PROTEGE := 2.5        # m/s do tronco: acima disso se protege
const W_PROTEGE := 3.0        # rad/s do tronco

## pose de proteção nas dobradiças: ângulo do jogo (graus, a mesma conta do
## ragdoll.angulo: Limb2 em [-Forward, Backward]). O sinal é da rotação, não
## do corpo: no quadril (coxa embaixo da junta) -65 leva a coxa pra frente; no
## pescoço (cabeça em cima) é o + que leva o queixo pro peito.
const POSE := {
	0: 40.0,      # pescoço: queixo no peito (jogo: até 70)
	5: -65.0,     # quadril direito encolhido (jogo: até -70)
	6: 95.0,      # joelho direito (jogo: até 100)
	7: -65.0,     # quadril esquerdo
	8: 95.0,      # joelho esquerdo
}
## braços na cabeça (frame do XML: X = lado do braço direito, Y cima, Z
## frente; o esquerdo é o espelho em X). MAO = onde a mão vai: atrás e em
## cima da cabeça (com o queixo no peito o centro dela vai de (0, 0.5, 0.03)
## pra (0, 0.41, 0.11), raio 0.16). COTOVELO_PRA = pra onde o cotovelo aponta
## (do ombro): pra frente e pra dentro, na frente do rosto. O IK de 2 ossos
## (_bracos) dá o giro do ombro e o ângulo do cotovelo.
const MAO := Vector3(0.06, 0.5, -0.06)
const COTOVELO_PRA := Vector3(-0.3, 0.3, 1.0)
const OMBROS := {1: 3, 3: 5}  # junta do ombro -> junta do cotovelo
## parou: estica (pernas quase retas, braços do lado do corpo, cotovelo pra
## fora e pra trás) com pouca força e depois solta tudo
const POSE_ESTICA := {0: 0.0, 5: -10.0, 6: 15.0, 7: -10.0, 8: 15.0}
const MAO_ESTICA := Vector3(0.3, -0.4, 0.05)
const COTOVELO_ESTICA := Vector3(1.0, -0.3, -0.3)
const ESTICA := 0.35          # força esticando
const ESTICA_T := 1.5         # s esticando

var rg                        # carro/fisica/ragdoll.gd
var forca := 0.0              # 0..1
var t := 0.0
var esforco := 0.0            # s protegendo (cansaço)
var protegendo := false
var esticando := false

var t_estica := 0.0
var sempre := false           # testes: força toda o tempo todo (ver a pose)
var _alvo: Array = []         # Basis: frame do Limb2 no frame do Limb1 (proteção)
var _alvo_e: Array = []       # Vector3: os 3 ângulos da junta na pose (dentro da faixa)
var _estica_e: Array = []     # idem, esticando
var _m := PackedFloat32Array()  # massa angular do par em volta da junta
const FOLGA := 0.05           # rad: alvo longe do batente


func _init(ragdoll) -> void:
	rg = ragdoll
	var d: Dictionary = rg.dados()
	for i in rg._jr.size():
		# cada membro gira em volta da junta: esfera + m d^2 (a inércia é igual
		# nos 3 eixos); só o membro, sem a cadeia (com ela o servo passava do
		# ponto quando o cotovelo dobra)
		var jr: Dictionary = rg._jr[i]
		var ia: float = 1.0 / float(rg._inv_i[jr.a]) + (rg.membros[jr.a] as RigidBody3D).mass * (jr.ra as Vector3).length_squared()
		var ib: float = 1.0 / float(rg._inv_i[jr.b]) + (rg.membros[jr.b] as RigidBody3D).mass * (jr.rb as Vector3).length_squared()
		_m.append(1.0 / (1.0 / ia + 1.0 / ib))
	_alvo = _pose(d, POSE, MAO, COTOVELO_PRA)
	_alvo_e = _angulos(_alvo)
	_estica_e = _angulos(_pose(d, POSE_ESTICA, MAO_ESTICA, COTOVELO_ESTICA))


## os frames do Limb2 no do Limb1 de uma pose: dobradiças pelo ângulo do jogo,
## braços pelo IK
func _pose(d: Dictionary, dobras: Dictionary, mao: Vector3, cot_pra: Vector3) -> Array:
	var al: Array = []
	for i in rg._jr.size():
		al.append(dobradica(dobras.get(i, 0.0)))
	for jo in OMBROS:
		_bracos(d, jo, OMBROS[jo] - 1, mao, cot_pra, al)
	return al


## os 3 ângulos de cada junta (euler XYZ de Fb^-1 Fa, o do limite do 6DOF),
## dentro da faixa com FOLGA
func _angulos(al: Array) -> Array:
	var r: Array = []
	for i in rg._jr.size():
		var jr: Dictionary = rg._jr[i]
		var e: Vector3 = (al[i] as Basis).inverse().get_euler(EULER_ORDER_XYZ)
		var ly: float = maxf(float(jr.y) - FOLGA, 0.0)
		var lz: float = maxf(float(jr.z) - FOLGA, 0.0)
		r.append(Vector3(clampf(e.x, float(jr.lo) + FOLGA, float(jr.hi) - FOLGA), clampf(e.y, -ly, ly), clampf(e.z, -lz, lz)))
	return r


## frame do Limb2 no do Limb1 pra esse ângulo do jogo (graus): ragdoll.angulo
## mede o euler X de Fb^-1 Fa, então Fa^-1 Fb = Rx(-x)
static func dobradica(x: float) -> Basis:
	return Basis(Vector3.RIGHT, -deg_to_rad(x))


## ombro jo e cotovelo jc por IK de 2 ossos: braço (ombro -> cotovelo) e
## antebraço (cotovelo -> mão = ponta da esfera de fora do antebraço) fixos,
## a mão em mao e o cotovelo no plano que tem o cot_pra. O cotovelo gira
## o antebraço no eixo dele (Y do XML no descanso) pelo ângulo do jogo:
## f = giro(e, ang) d, então e = sinal(ang) x (d x f) / |d x f|. O giro do
## ombro leva (braço, eixo do cotovelo) do descanso pra (d, e), contado no
## frame da junta (XML -> local do corpo = M; local -> junta = bas^T).
func _bracos(d: Dictionary, jo: int, jc: int, mao: Vector3, cot_pra: Vector3, al: Array) -> void:
	var ms: Array = d.membros
	var js: Array = d.juntas
	var jro: Dictionary = rg._jr[jo]
	var jrc: Dictionary = rg._jr[jc]
	var ombro: Vector3 = (ms[jro.a].pos as Vector3) + js[jo].pos
	var cotovelo0: Vector3 = (ms[jrc.a].pos as Vector3) + js[jc].pos
	var ante: Dictionary = ms[jrc.b]
	var mao0: Vector3 = (ante.pos as Vector3) + ((ante.pos as Vector3) - cotovelo0).normalized() * (ante.ini as Vector3).length()
	var lado := signf(cotovelo0.x - ombro.x)
	var esp := Vector3(lado, 1.0, 1.0)
	var l1 := (cotovelo0 - ombro).length()
	var l2 := (mao0 - cotovelo0).length()
	var r0 := (cotovelo0 - ombro).normalized()
	var e0: Vector3 = (js[jc].eixo as Vector3).normalized()
	var h := mao * esp - ombro
	var dist := clampf(h.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.01)
	var u := h.normalized()
	var pv := cot_pra * esp
	var v := (pv - u * pv.dot(u)).normalized()
	var ca := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var dd := u * ca + v * sqrt(1.0 - ca * ca)
	var f := (u * dist - dd * l1).normalized()
	var sinal := signf(jrc.lo + jrc.hi)
	var ang := sinal * rad_to_deg(acos(clampf(dd.dot(f), -1.0, 1.0)))
	var e := dd.cross(f).normalized() * sinal
	var bas: Basis = jro.bas
	var conv := func(x: Vector3) -> Vector3: return bas.transposed() * (rg.M * x)
	var wr: Vector3 = conv.call(r0)
	var we: Vector3 = conv.call(e0)
	var dj: Vector3 = conv.call(dd)
	var ej: Vector3 = conv.call(e)
	var br := Basis(wr, we, wr.cross(we))
	var bt := Basis(dj, ej, dj.cross(ej))
	al[jo] = bt * br.inverse()
	al[jc] = dobradica(ang)


## um passo de 50 Hz (ragdoll.passo, antes do passo do Godot)
func passo(dt: float) -> void:
	t += dt
	var tr: RigidBody3D = rg.membros[0]
	protegendo = tr.linear_velocity.length() > V_PROTEGE or tr.angular_velocity.length() > W_PROTEGE
	var quer := 0.0
	if sempre:
		forca = 1.0
		quer = 1.0
	elif t >= REACAO and protegendo:
		esticando = false
		esforco += dt
		quer = clampf(1.0 - maxf(esforco - CANSA_INI, 0.0) * CANSA_TAXA, CANSA_MIN, 1.0)
	elif esforco > 0.0 and t_estica < ESTICA_T and not rg.deitado_reto():
		esticando = true
		t_estica += dt
		quer = ESTICA
	else:
		# depois de se proteger o alvo é sempre o esticado. Deitado de costas
		# ou de bruços (o que o Post_Crash quer) não empurra, só solta: esticar
		# ali mexia o tronco e o levantar passava dos 2 s da reposição, e
		# soltar no encolhido rolava ele de lado (medir: teste_levantar)
		esticando = esforco > 0.0
	if quer > forca:
		forca = minf(forca + SOBE * dt, quer)
	else:
		forca = maxf(forca - SOLTA * dt, quer)
	if forca <= 0.0:
		return
	# quique: o corpo duro batia no chão como bola e voltava pro ar (0
	# contatos por ~1 s a 0.7 m, foi longe); gente absorve. Encostando, nenhum
	# membro sobe mais rápido que QUIQUE_MAX, menos os que estão no chão (o
	# contato tira esse de dentro do chão; segurar ele afundava)
	if rg.contatos() > 0:
		for m in rg.membros:
			var rb: RigidBody3D = m
			if rb.linear_velocity.y > QUIQUE_MAX and rb.get_contact_count() == 0:
				rb.linear_velocity.y = QUIQUE_MAX
	var ef := forca
	for i in rg._jr.size():
		var jr: Dictionary = rg._jr[i]
		var a: RigidBody3D = rg.membros[jr.a]
		var b: RigidBody3D = rg.membros[jr.b]
		var bas: Basis = jr.bas
		var fa: Basis = a.global_transform.basis.orthonormalized() * bas
		var fb: Basis = b.global_transform.basis.orthonormalized() * bas
		var e: Vector3 = (fb.inverse() * fa).get_euler(EULER_ORDER_XYZ)
		# eixos de cada ângulo (o 6DOF limita por eles): d(ângulo)/dt ~ eixo . (wA - wB)
		var ax1: Vector3 = fa.z.cross(fb.x)
		var ax0: Vector3 = ax1.cross(fa.z)
		var ax2: Vector3 = fb.x.cross(ax1)
		var dw: Vector3 = a.angular_velocity - b.angular_velocity
		var alvo: Vector3 = _estica_e[i] if esticando else _alvo_e[i]
		var m: float = _m[i]
		var tq: Vector3 = Vector3.ZERO
		for k in 3:
			var ax: Vector3 = ([ax0, ax1, ax2][k] as Vector3).normalized()
			var vq := clampf(GANHO * (alvo[k] - e[k]), -RATE_MAX, RATE_MAX)
			tq += ax * ((vq - ax.dot(dw)) * m * SUAVE / dt)
		var mx: float = TETO[i] * ef
		if tq.length() > mx:
			tq *= mx / tq.length()
		a.apply_torque(tq)
		b.apply_torque(-tq)


## giro (no mundo) que leva o frame de agora do Limb2 da junta i pro alvo
## (o menor: w >= 0)
func erro(i: int) -> Quaternion:
	var jr: Dictionary = rg._jr[i]
	var bas: Basis = jr.bas
	var fa: Basis = (rg.membros[jr.a] as RigidBody3D).global_transform.basis.orthonormalized() * bas
	var fb: Basis = (rg.membros[jr.b] as RigidBody3D).global_transform.basis.orthonormalized() * bas
	var q := ((fa * (_alvo[i] as Basis)) * fb.inverse()).orthonormalized().get_rotation_quaternion()
	return -q if q.w < 0.0 else q
