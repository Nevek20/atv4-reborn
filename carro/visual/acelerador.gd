extends Node3D
## Alavanca de polegar do acelerador do ATV (acelerador_polegar, melhoria
## NOSSA, o Matheus pediu dez/2026). O guidão do jogo só tem a caixa do
## acelerador (a peça cinza de 33 faces ao lado da manopla direita), sem
## alavanca, e o piloto não mexe a mão acelerando. Aqui uma pá atrás da
## caixa, girando no pivô da quina de fora pelo eixo do guidão, e o polegar
## direito empurrando ela (piloto.polegar_em, IK dos 2 ossos do polegar).
## Preso na malha do guidão (gira com a direção). Frame da malha = pontos
## do jogo; tudo em relação ao HAND_RIGHT (os 2 guidões do ATV, 17668 e
## 17690, têm a caixa no mesmo lugar). Depois da suspensão visual.

## pivô na quina de trás e de fora da caixa (relativo ao HAND_RIGHT)
const PIVO := Vector3(-0.065, -0.062, -0.013)
## centro da pá: atrás da caixa, na ponta de dentro (o polegar alcança
## esticado; a caixa vai de x -0.134 a -0.061 e a face de trás é z -0.0095)
const PA := Vector3(-0.124, -0.056, -0.036)
const PA_TAM := Vector3(0.034, 0.03, 0.006)     # largura, altura, espessura
const HASTE_TAM := Vector2(0.008, 0.010)        # espessura, altura da haste até a pá
## curso da alavanca acelerando tudo (rad; as de verdade andam uns 30°); a
## ponta de dentro da pá passa pra dentro da ponta da caixa e não entra nela
const CURSO := deg_to_rad(25.0)
const SUAVE := 0.05            # s: a alavanca vai atrás do acelerador (teclado = 0 ou 1)
## onde o nó do polegar dobra (relativo à pá): pra fora, pra cima e pra trás
const POLO := Vector3(0.06, 0.07, -0.03)
const FOLGA := 0.003           # a ponta da luva encosta na face de trás da pá

var eixo := Vector3.UP         # eixo do guidão (frame da malha)
var angulo := 0.0
var acel := 0.0                # acelerador suavizado (0..1)
var _contato := Vector3.ZERO   # na face de trás da pá, frame do pivô
var _polo := Vector3.ZERO


func montar(car) -> bool:
	var sv = car.susp_vis
	if sv == null or not sv.truck.has("Handlebar") or not car.points.has("HAND_RIGHT"):
		return false
	var mi: MeshInstance3D = sv.truck.Handlebar.mi
	eixo = (sv.truck.Handlebar.eixo as Vector3).normalized()
	var h: Vector3 = car.points.HAND_RIGHT
	name = "Acelerador"
	position = h + PIVO
	mi.add_child(self)
	var mat := StandardMaterial3D.new()
	# cinza da caixa do acelerador; ACEL_COR=1 pinta de vermelho (prints)
	mat.albedo_color = Color(1, 0, 0) if OS.get_environment("ACEL_COR") == "1" else Color(0.27, 0.31, 0.31)
	mat.roughness = 0.55
	mat.metallic = 0.25
	# pá (frame do pivô)
	var pa := PA - PIVO
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = PA_TAM
	m.mesh = b
	m.material_override = mat
	m.position = pa
	m.name = "Pa"
	add_child(m)
	# haste: do pivô até a ponta de fora da pá
	var fim := pa + Vector3(PA_TAM.x * 0.5, 0.0, 0.0)
	var hm := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(HASTE_TAM.x, HASTE_TAM.y, fim.length())
	hm.mesh = hb
	hm.material_override = mat
	hm.basis = Basis.looking_at(fim, Vector3.UP)
	hm.position = fim * 0.5
	hm.name = "Haste"
	add_child(hm)
	_contato = pa - Vector3(0.0, 0.0, PA_TAM.z * 0.5 + FOLGA)
	_polo = pa + POLO
	return true


## acelerador do jogador (0..1); "solto" = a mão fora do guidão (manobra):
## a alavanca volta sozinha
func passo(dt: float, acelerador: float) -> void:
	if dt > 0.0:
		acel += (clampf(acelerador, 0.0, 1.0) - acel) * (1.0 - exp(-dt / SUAVE))
	angulo = acel * CURSO
	basis = Basis(eixo, angulo)


## onde a ponta do polegar vai (global)
func contato_global() -> Vector3:
	return global_transform * _contato


## pra onde o nó do polegar dobra (global)
func polo_global() -> Vector3:
	return global_transform * _polo
