extends RefCounted
## Queda do piloto (ATV e moto; dez/2026). Porta do 0x201f30, chamado pelo
## update do veículo 0x2017a8 só nas classes com piloto solto
## ((veículo+0xa6c)+0x8c -> +0x18 != 0; buggy e truck vão pro 0x205270 e
## nunca caem), logo depois do 0x201e38 (a força da batida, veículo+0xac4).
## Devolve o motivo do 0x159978: 0 nada, 1 tombou (de lado / de cabeça pra
## baixo), 2 batida ou pouso ruim. O 3 (pousou no meio da manobra) é o
## carro/fisica/manobras.gd.
##
## Lê o contato mais forte do casco (car.contato_forte = corpo+0x7a0 +
## corpo+0x860 x 0x40: velocidade na normal, normal saindo do que foi batido,
## ponto - centro, outro objeto). Eixos do jogo: corpo+0xb0 direita (= -x
## nosso), +0xc0 cima, +0xd0 frente. Os produtos com a normal não mudam com
## o espelho (o mundo do jogo é o nosso com x e z trocados).
##
## Fica de fora: a espera veículo+0xb64 (0x2056e0), armada só pelo
## 0x353868 (0.1 s), o empurrão da IA no estado 3 do 0x352f30 (não portado),
## e o FallOffAngle da manobra (0x1ab7c0: os 2 campos são 0 nas
## manobras do ATV, nunca derruba).

const FORCA_MAX := 17.88          # veículo+0xac4 acima disso: motivo 2
const CABECA_COS := -0.707        # carro por cima: cima . normal abaixo disso
const CABECA_Y := 0.3             # ponto da batida no frame do corpo: y > 0.3,
const CABECA_XZ := 0.5            #   |x| e |z| < 0.5 (em cima do piloto)
const PE_EM_PE := 0.5             # pousou no carro com cima.y >= 0.5: tudo bem
const VERTICAL := 0.85            # |frente.y| encostando: conta o tempo
const VERTICAL_T := 0.1           # veículo+0xa74: em pé no bico / no rabo
const LADO := 0.884               # |direita.y| (de lado, sem estar no ar)
const AR_POUSO := 0.2             # +0xad8 / +0xadc: no ar mais que isso = pouso
const DERRAPA := 0.785            # |corpo+0x6c0| (45°)
const DERRAPA_V0 := 22.35         # |v lateral| > (1 - atrito) x 13.41 + 22.35
const DERRAPA_VK := 13.409998
const POUSO_COS := 0.73           # cima . normal do chão abaixo disso
const BICO_V := 13.41             # |v pra frente| (30 mph) com
const BICO_COS := 0.74            #   |frente . normal| acima disso
const GIRO_MAX := 8.0             # |giro| (rad/s) pousando
const PERDA := 10.0               # perda de |v| num passo (15 sem acelerar)
const PERDA_SOLTO := 15.0
const PERDA_AR := 2.0             # no ar, batendo em algo que não é carro

var espera := 0.0                 # veículo+0xb64
var ar_ant := 0.0                 # veículo+0xad8: corpo+0x4e4 do passo anterior
var ar_casco_ant := 0.0           # veículo+0xadc: corpo+0x3d0 do passo anterior
var t_vertical := 0.0             # veículo+0xa74
var v_ant := -1.0                 # veículo+0xb18: |v| do passo anterior
var ar_casco := 0.0               # corpo+0x3d0: sem roda nem casco encostando
var forca := 0.0                  # veículo+0xac4 (0x201e38)
var ultimo := ""                  # testes: a regra que derrubou


func zerar() -> void:
	espera = 0.0
	ar_ant = 0.0
	ar_casco_ant = 0.0
	t_vertical = 0.0
	v_ant = -1.0
	ar_casco = 0.0
	forca = 0.0
	ultimo = ""


## um passo, no começo do passo do carro (= o update 0x2017a8 logo depois da
## física do jogo): |v| e contatos do casco já integrados pelo Godot, rodas e
## tempo no ar do passo que deu a força. No fim do passo a força da mola só
## entrava no seguinte e o quique do pouso virava "bateu no ar"
func passo(dt: float, c) -> int:
	var v: float = c.linear_velocity.length()            # corpo+0xe0
	var perda := v_ant - v if v_ant >= 0.0 else 0.0      # +0xb18 - +0xe0
	v_ant = v
	# corpo+0x3d0 (0x20d568): sem roda no chão. NOSSO: zera com o casco
	# encostando (o jogo zera com o corpo+0x1fc, que não foi lido; o mesmo do
	# preso do jogador em pista/ia.gd)
	if c.grounded > 0 or int(c.contatos) > 0:
		ar_casco = 0.0
	else:
		ar_casco += dt
	var k: Dictionary = c.contato_forte
	var tem := not k.is_empty()
	var b: Basis = c.global_transform.basis
	var dir: Vector3 = -b.x
	var cima: Vector3 = b.y
	var frente: Vector3 = b.z
	# 0x201e38: a força da batida. De frente (frente . n < 0) conta toda, de
	# trás 0.75 x frente . n; vindo de baixo (cima . n >= 0) some com 1 - cima . n
	forca = 0.0
	if tem:
		var fn: float = frente.dot(k.n)
		var f := 1.0 if fn < 0.0 else fn * 0.75
		var cn: float = cima.dot(k.n)
		if cn >= 0.0:
			f *= 1.0 - cn
		forca = float(k.vn) * f
	espera -= dt
	if espera > 0.0 or not c.piloto_no_carro or c.largada_presa:
		return 0
	var no_ar: bool = c.air_time > 0.0                   # corpo+0x4e4
	var pouso := (not no_ar and ar_ant > AR_POUSO) or (tem and ar_casco_ant > AR_POUSO)
	ar_ant = c.air_time
	ar_casco_ant = ar_casco
	var limite := PERDA_SOLTO if c.throttle == 0.0 else PERDA      # corpo+0x380
	var vertical := 0.0
	if forca > FORCA_MAX:
		return _cai(2, "batida %.2f" % forca)
	if tem and k.get("carro", false):
		# outro carro: por cima do piloto (a normal empurra o corpo pra baixo
		# e o ponto fica em cima do banco) ou pousando nele virado
		if cima.dot(k.n) < CABECA_COS:
			var r: Vector3 = k.r
			if r.dot(cima) > CABECA_Y and absf(r.dot(dir)) < CABECA_XZ and absf(r.dot(frente)) < CABECA_XZ:
				return _cai(2, "carro na cabeça")
		elif pouso:
			if cima.y >= PE_EM_PE:
				return 0
			return _cai(2, "pousou no carro virado")
	# geral
	if tem:
		if absf(frente.y) > VERTICAL:
			vertical = dt
		if cima.y < 0.0:
			return _cai(1, "de cabeça pra baixo")
	if (tem or not no_ar) and absf(dir.y) > LADO:      # corpo+0x4ec é sempre 0
		return _cai(1, "de lado")
	if pouso:
		var g: int = c.grounded                          # corpo+0x8a8
		var normal: Vector3
		var atrito := 0.0
		if g < 1:
			if not tem:
				return 0
			normal = k.n
			# material do contato (+0x30): o atrito do chão embaixo do ponto
			if c.terrain:
				var p: Vector3 = c.global_transform * c.center_of_mass + (k.r as Vector3)
				atrito = c.terrain.atrito(c.terrain.material_at(p.x, p.z), c.pneu)
		else:
			normal = c.n_chao                            # corpo+0x3f0
			for w in c.wheels:
				if w.hit:
					atrito += float(w.mu)
			atrito /= g
		var fr: Vector3 = (frente - normal * frente.dot(normal)).normalized()
		var esq: Vector3 = normal.cross(fr)
		var vel: Vector3 = c.linear_velocity
		if absf(c.sideslip) > DERRAPA and absf(vel.dot(esq)) > (1.0 - atrito) * DERRAPA_VK + DERRAPA_V0:
			return _cai(2, "derrapando de lado")
		if cima.dot(normal) < POUSO_COS:
			return _cai(2, "pousou torto (%.2f)" % cima.dot(normal))
		if absf(vel.dot(fr)) > BICO_V and absf(frente.dot(normal)) > BICO_COS:
			return _cai(2, "pousou de bico")
		if c.angular_velocity.length() > GIRO_MAX:
			return _cai(2, "pousou girando")
		if perda > limite:
			return _cai(2, "pousou perdendo %.1f m/s" % perda)
	else:
		if no_ar and perda > PERDA_AR and not (tem and k.get("carro", false)):
			return _cai(2, "bateu no ar (%.1f m/s)" % perda)
		if perda > limite:
			return _cai(2, "perdeu %.1f m/s" % perda)
	# em pé no bico ou no rabo encostando: mais de 0.1 s derruba
	if vertical > 0.0:
		t_vertical += vertical
		if t_vertical > VERTICAL_T:
			return _cai(2, "em pé")
	elif t_vertical > 0.0:
		t_vertical = maxf(t_vertical - dt, 0.0)
	return 0


func _cai(m: int, porque: String) -> int:
	ultimo = porque
	return m
