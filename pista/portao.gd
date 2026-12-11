extends Node3D
## Portão da largada (PORTA do cObjectStartTrap; dez/2026). Só a CL01 tem: o
## GEN_StartTrap do evento, uma instância com 2 registros (registro 0 = o
## portão que cai, compensado e trave; registro 1 = a base no chão). Quem
## monta é o objetos_rx01.gd (_monta_portao), quem pilota é a corrida.gd.
##
## No exe (docs/engenharia_reversa.md, Portão da largada): classe base
## cObjectComponent, vtable 0x5fffc8 (objeto +4), construtor 0x542f10.
##  - 0x543058 (init): caixa = posição e eixos da instância (+0x150 / +0x160
##    / +0x170 / +0x180), meia medida +0x190 = (12, 2, 0.75) (_DAT_0083f020).
##    Fora da corrida (modo 6) já começa no chão (estado 3).
##  - 0x543740 (montagem da corrida, 0x17b320): espera DAT_00553dd4 =
##    sorteio [0, 2) s (2.0 em rede).
##  - 0x543158 (update, +0x140 = estado): 0 -> 1 quando o relógio da largada
##    chega no estado 10 (0x17afb0, o Go!); 1 conta dt até a espera e aí
##    estado 2 + 0x15fa08 (SOLTA todos os corredores: com portão o Go! não
##    solta ninguém, 0x17b8f0); 2: a += 4 dt até 1.2, giro = a² x 0.8333 (1.2
##    rad em 0.3 s) do registro 0 em volta do ponto PIVOT (0x543018) no eixo
##    x do modelo, o +y indo pro +z (pros pilotos: deita na frente deles); no
##    fim estado 3 e o som "Gate" (0x5ffac0) no portão; 3: apaga os bits 0xa
##    do +0x5c (RAM: 0xb -> 0x1). A 50 Hz são 16 passos (0.32 s): float32.
##  - 0x5433c8 (estado < 3, cada corredor): a frente do pneu da frente
##    (roda no mundo corpo+0x500 + frente corpo+0xd0 x raio W+0x30; a 2ª roda
##    da frente corpo+0x520 se o corpo+0x3a0 = 2) dentro da caixa ->
##    velocidade = -frente x 6.70417 (0x40d68889), giro 0 (_DAT_007f76a0, 0
##    na RAM), som "Gate" (0x159e98) e marca o corredor (+0x1a0) até sair.
## Rodou com a RAM: atv_cl01_largada (registro 0 de pé, espera da largada
## 0x205210 nos corredores) e atv_2rodas (registro 0 girado de 1.2 rad).

const SomJogo := preload("res://som/som_jogo.gd")

const MEIA := Vector3(12.0, 2.0, 0.75)          # 0x543058: meia medida da caixa (eixos da instância)
const PIVO := Vector3(-4.3397, 0.1102, -0.0003) # ponto PIVOT do modelo (frame do jogo)
const QUEDA := 4.0                               # 0x543158: a += 4 x dt ...
const A_FIM := 1.2                               # ... até 1.2
const K_GIRO := 0.8333333                        # giro = a² x K (1.2 rad no fim)
const QUICA := 6.70417                           # 0x5433c8: m/s pra trás
const ESPERA_MAX := 2.0                          # 0x543740: sorteio [0, 2)
const SOM_BANCO := "CL_01"                       # Audio/Levels/CL_01.bnk (Substitute do Gate)
const SOM_VOLUME := 0.9                          # SoundDatabase.xml <Level><Gate Volume>

enum { ESPERA_GO, CONTANDO, CAINDO, NO_CHAO }    # +0x140
var estado := NO_CHAO
var espera := 0.0                                # DAT_00553dd4
var a := A_FIM                                   # +0x148
var giro := A_FIM * A_FIM * K_GIRO
var batidas := 0                                 # vezes que alguém bateu (teste_portao)
var _t := 0.0                                    # +0x144
var _xf := Transform3D.IDENTITY                  # instância (frame do jogo do modelo -> mundo)
var _pivo: Node3D = null                         # o registro 0 gira aqui (null: sem as partes)
var _dentro := {}                                # id do carro -> na caixa (+0x1a0)
var _som_queda = null
var _som_batida = null


## xf = instância (objetos_rx01.xf, determinante -1); partes = [portão,
## base] (Mesh, materiais já do jogo; null = sem as partes geradas: desenha o
## modelo inteiro parado em pé); camadas = [[malha, material, parte]].
## Vai tudo espelhado na malha e com a instância sem espelho (o pivô gira
## numa base comum: a interpolação de física não pega a base com det < 0)
func montar(xf: Transform3D, partes: Array, inteiro: Mesh, camadas: Array, espelha: Callable) -> void:
	_xf = xf
	var esp := xf.basis.determinant() < 0.0
	var sx := Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
	global_transform = xf * sx if esp else xf
	var piv := Vector3(-PIVO.x, PIVO.y, PIVO.z) if esp else PIVO
	var malhas := partes if partes.size() == 2 else [null, inteiro]
	if partes.size() == 2:
		_pivo = Node3D.new()
		_pivo.name = "Pivo"
		_pivo.position = piv
		add_child(_pivo)
	for k in 2:
		if malhas[k] == null:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Portao" if k == 0 else "Base"
		mi.mesh = espelha.call(malhas[k]) if esp else malhas[k]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # sombra assada no chão
		_pendura(mi, k, piv)
	for c in camadas:
		var mc := MeshInstance3D.new()
		mc.name = "Camada"
		mc.mesh = espelha.call(c[0]) if esp else c[0]
		mc.material_override = c[1]
		mc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pendura(mc, int(c[2]) if _pivo else 1, piv)
	_mostra()


func _pendura(mi: MeshInstance3D, parte: int, piv: Vector3) -> void:
	if parte == 0 and _pivo:
		mi.position = -piv
		_pivo.add_child(mi)
	else:
		add_child(mi)


## largada da corrida (0x17b320 -> 0x543740): de pé, espera sorteada
func armar(rng: RandomNumberGenerator) -> void:
	estado = ESPERA_GO
	espera = rng.randf() * ESPERA_MAX
	_t = 0.0
	a = 0.0
	giro = 0.0
	_dentro.clear()
	_mostra()
	if _pivo:
		_pivo.reset_physics_interpolation()


## fora da corrida: no chão (o init no modo 6)
func baixar() -> void:
	estado = NO_CHAO
	a = A_FIM
	giro = A_FIM * A_FIM * K_GIRO
	_mostra()
	if _pivo:
		_pivo.reset_physics_interpolation()


## um passo do 0x543158; go = o relógio da largada já passou do Go! (estado
## 10). Devolve true no passo em que solta os corredores (0x15fa08)
func passo(dt: float, go: bool) -> bool:
	match estado:
		ESPERA_GO:
			if go:
				estado = CONTANDO
		CONTANDO:
			if go:
				_t += dt
			if espera <= _t:
				_t = 0.0
				estado = CAINDO
				return true
		CAINDO:
			_t += dt
			if a < A_FIM:
				# em float32 como o PS2: a 50 Hz o 15º passo dá 1.1999999 e só
				# o 16º passa de 1.2 (deita em 0.32 s; em double seriam 15)
				a = _f32(a + _f32(_f32(dt) * QUEDA))
				if a >= _f32(A_FIM):
					a = A_FIM
			giro = a * a * K_GIRO
			_mostra()
			if a >= A_FIM:
				estado = NO_CHAO
				_t = 0.0
				_tocar(true)
	return false


## 0x5433c8: frente dos pneus da frente na caixa (estado < 3) -> volta pra
## trás a 6.7 m/s, sem giro, uma vez até sair da caixa
func batente(carros: Array) -> void:
	if estado >= NO_CHAO:
		return
	for car in carros:
		if not is_instance_valid(car) or car.get("wheels") == null:
			continue
		var id: int = car.get_instance_id()
		var xc: Transform3D = car.global_transform
		var frente: Vector3 = xc.basis.z.normalized()
		var bateu := false
		for w in car.wheels:
			if w.front and na_caixa(xc * Vector3(w.px, w.y0 + w.x, w.pz) + frente * float(w.r)):
				bateu = true
				break
		if not bateu:
			_dentro.erase(id)
			continue
		if _dentro.has(id):
			continue
		_dentro[id] = true
		car.linear_velocity = -frente * QUICA
		car.angular_velocity = Vector3.ZERO
		batidas += 1
		_tocar(false)


var _b32 := PackedFloat32Array([0.0])
func _f32(x: float) -> float:
	_b32[0] = x
	return _b32[0]


func na_caixa(p: Vector3) -> bool:
	var d := p - _xf.origin
	for i in 3:
		if absf(d.dot(_xf.basis[i].normalized())) > MEIA[i]:
			return false
	return true


func _mostra() -> void:
	if _pivo:
		_pivo.basis = Basis(Vector3.RIGHT, giro)


## queda: no portão (3D, 0x36db68); batida: 2D (0x36b870)
func _tocar(queda: bool) -> void:
	if not SomJogo.existe(SOM_BANCO, "Gate"):
		return
	var s = _som_queda if queda else _som_batida
	if s == null:
		s = SomJogo.new()
		s.volume = SOM_VOLUME
		if queda:
			s.ancora = self
			_som_queda = s
		else:
			_som_batida = s
		add_child(s)
	s.tocar(SOM_BANCO, "Gate")
