extends Node3D
## Peças da suspensão do jeito que o jogo põe. Cada peça do component map vira
## uma classe cCompPlace_<Position> (fábricas 0x208d40..0x2097e8) que copia uma
## matriz de pose recalculada a cada quadro (0x21dff8..0x221d58). Tudo no frame
## do modelo e a partir do curso x de cada roda. Conferido contra as matrizes
## das peças na RAM do Renegade e do Sphinx (tests/teste_pecas.gd).
##
## balança (0x21eec0): eixo u = linha 2 da matriz do ponto A_FRAME_* (vem do
##   arquivo de pontos, muda por carro), d = A_FRAME_END - A_FRAME,
##   r = |d.x*u.z + d.z*u.x|, ângulo = atan(x / r), gira em volta do A_FRAME.
## roda (0x220110): centro = WHEEL girado com a balança; na frente o y vira
##   WHEEL.y + x. A roda não herda a rotação da balança (só giro e direção).
## freio (0x221748 / 0x221928): o da frente gira só com a direção em volta do
##   WHEEL e vai junto com o centro da roda; o de trás só translada.
## amortecedor dianteiro (0x21f590): peça rígida, gira em z em volta do
##   SHOCKS_TOP até apontar pro SHOCKS_BOTTOM girado com a balança; ângulo
##   negativo na esquerda.
## traseiro (0x21fb68): câmara e haste com a mesma rotação em x; a haste é
##   levada até o SHOCK_PISTON girado (com o x original).
## rally (Storm, 0x220528 / 0x220cf0): roda = WHEEL + x, sem balança no meio.
## estepe (0x221a88): fixo, matriz e posição do ponto SpareWheel01Centre.
## trucks (TruckCompMap_A2/B1/B2), conferido com a RAM do Goliath (erro 0):
##   LeftFrame/RightFrame (0x21e0b8 / 0x21e1f0, translação 0x21e158 /
##   0x21e290): Rz(tan(x / W.x)) em volta do A_FRAME_LEFT/RIGHT, com W = o
##   ponto de id 1/2 da tabela do carro, que no truck é o
##   WHEEL_FRONT_*_VISUAL (vem antes no arquivo: o jogo acha pelo começo do
##   nome; ver _ponto). tan mesmo (0x6894e0), não atan.
##   FrontLeft/RightBrake (0x221308 / 0x221468): gira com a direção em volta
##   do eixo da suspensão (W+0x20, (0, 1, 0)) no mesmo W e desce x por ele.
##   RearAxle (0x21e998 / 0x21eba8; Axle e Rear_Arm juntos): Rx(-a) em volta
##   de a0 = (0, ARM_PIVOT.y, ARM_PIVOT.z), a = ângulo entre AXLE_ANCHOR - a0
##   e o meio dos centros das rodas de trás (x = 0) - a0 (0x21e838; negativo
##   quando o AXLE_ANCHOR está abaixo do meio).
##   RearFreeAxle (0x21ee00): sem giro, sobe a média do curso de trás.
##   As rodas desses mapas são as do rally (WHEEL + x).
##   Melhoria nossa (car.gd "eixo_rigido"): com uma roda de trás subindo e a
##   outra descendo o eixo do jogo fica reto e as rodas soltam das pontas;
##   aqui ele inclina pra ligar os 2 cubos e as rodas de trás inclinam junto.
##   Só o desenho: o centro das rodas continua o da física.
## ATV (ATVCompMap_*, nov/2026): usa as classes do truck (LeftFrame,
##   RightFrame, RearAxle com Axle e Rear_Arm) e mais (ids da tabela 0x550700:
##   0 HANDLEBAR, 5 ARM_PIVOT, 6 AXLE_ANCHOR, 7/8 A_FRAME_LEFT/RIGHT,
##   17..20 SHOCKS_BOTTOM/TOP_LEFT/RIGHT):
##   LeftShocks/RightShocks (0x21e328 / 0x21e5b0): Rz(-/+ acos) em volta do
##   SHOCKS_TOP_* até o SHOCKS_BOTTOM_* levado pela LeftFrame/RightFrame (o
##   mesmo jeito do amortecedor dianteiro do buggy, na balança do truck).
##   Handlebar (0x21dff8 / 0x21df88): eixo-ângulo (linha 1 da matriz do
##   HANDLEBAR, esterço P+0x44) em volta do HANDLEBAR.
##   Sprocket (0x21ec78): Rx(giro da roda RL, W+0x4c) em volta do
##   AXLE_ANCHOR e depois a pose do RearAxle.
##   Rodas: FrontLeftFrameWheel (0x220f08) = a da frente do buggy (centro pela
##   balança A_FRAME_FRONT_*, 0x220110); RearLeftWheel = a do rally.
## O curso usado em tudo isso já tem a tremida das rodas no chão (car.gd,
## 0x202760), então balança, cubo, freio e amortecedor tremem juntos.
##
## Convenção: o jogo usa vetor-linha (v' = v*R + t, linhas = eixos). No Godot
## as colunas do Basis são as linhas do jogo: EixoAngulo(a, u) = Basis(u, a),
## Rx/Ry/Rz = Basis(RIGHT/UP/BACK, a), t = p - B*p pra girar em volta de p.
## "Esquerda" do jogo é x < 0 no modelo. Este nó fica dentro do espelho do
## carro (car.gd, escala (-1, 1, 1)): tudo aqui é frame do JOGO e o espelho
## põe no Godot, onde a esquerda do jogo vira +X. O ângulo de esterço que
## chega em update() já é o do jogo (car.gd a_jogo).

var car                      # car.gd
var off := Vector3.ZERO      # model_offset do carro
var corners := []            # um por roda
var rally := false
var spares := []             # transform de cada estepe (frame do modelo)
var truck := {}              # peças dos trucks: frames, freios e eixo (ver o topo)
var barras := []             # barras soltas das balanças/freios de trás (melhoria nossa, _barras)
var _cpp: RefCounted = null  # update em C++ (fisica_cpp/src/suspensao.cpp, a mesma conta)
# NOSSO (ATV, car._tem("eixo_segue_roda"), pedido do Matheus nov/2026): no
# jogo o eixo de trás gira em arco no ARM_PIVOT apontando pro meio dos cubos
# e a roda sobe reto, então o eixo (com a coroa e o disco) fica 5 cm atrás
# do cubo parado e anda pra frente e pra trás com a suspensão (RAM do
# atv_cl01). Aqui o eixo gira até o AXLE_ANCHOR ficar na ALTURA do meio dos
# cubos, as rodas de trás vão presas na ponta dele (como uma balança de
# verdade: o centro da roda anda uns cm pra trás, a altura é a da física) e
# a coroa gira no centro dela (no jogo, no AXLE_ANCHOR: 6.6 mm fora)
var nosso_eixo := false
var corrente := {}           # NOSSO (_corrente): material, u por radiano, giro acumulado


func build(c, pts: Dictionary, rot: Dictionary, dir: String, pecas: Dictionary,
		is_rally: bool, spare: Array, spare_mesh: Mesh) -> void:
	car = c
	off = c.model_offset
	rally = is_rally
	for side in ["LEFT", "RIGHT"]:
		for axle in ["FRONT", "REAR"]:
			var left: bool = side == "LEFT"
			var front: bool = axle == "FRONT"
			var k := {"left": left, "front": front}
			# roda da física do mesmo canto (w.left = esquerda do jogo)
			for w in c.wheels:
				if w.front == front and w.left == left:
					k.wheel = w
			var piv_name := "A_FRAME_%s_%s" % [axle, side]
			var end_name := "A_FRAME_END_%s_%s" % [axle, side]
			var wheel_name := "WHEEL_%s_%s" % [axle, side]
			if not (k.has("wheel") and pts.has(piv_name) and pts.has(end_name) and rot.has(piv_name)):
				continue
			k.pivot = pts[piv_name]
			k.end = pts[end_name]
			k.w0 = pts.get(wheel_name, c.jogo(Vector3(k.wheel.px, k.wheel.y0, k.wheel.pz)))
			k.u = (rot[piv_name] as Basis).z          # linha 2 do jogo
			var d: Vector3 = pts[end_name] - k.pivot
			k.r = absf(d.x * k.u.z + d.z * k.u.x)
			var pos := ("Front" if front else "Rear") + ("Left" if left else "Right")
			k.frame = _part(dir, pecas.get(pos + "Frame", ""))
			k.brake = _part(dir, pecas.get(pos + "FrameBrake", ""))
			if front:
				var t := "SHOCKS_TOP_FRONT_%s" % side
				var b := "SHOCKS_BOTTOM_FRONT_%s" % side
				k.shock = _part(dir, pecas.get(pos + "Shocks", ""))
				if k.shock and pts.has(t) and pts.has(b):
					k.top = pts[t]
					k.bottom = pts[b]
			else:
				var s := "L" if left else "R"
				var ch := "SHOCK_CHAMBER_R%s" % s
				var pi := "SHOCK_PISTON_R%s" % s
				k.chamber = _part(dir, pecas.get(pos + "ShockChamber", ""))
				k.piston = _part(dir, pecas.get(pos + "ShockPiston", ""))
				if (k.chamber or k.piston) and pts.has(ch) and pts.has(pi):
					k.top = pts[ch]
					k.bottom = pts[pi]
			corners.append(k)
	if not rally and car._tem("barras_presas"):
		_barras()
	if not rally and car._tem("camara_encolhe"):
		_camaras()
	_build_truck(pts, rot, dir, pecas)
	# estepe (BuggyCompMap_A1/B1/C1: RearWheel em SpareWheel01)
	for s in spare:
		var pn: String = s + "Centre"
		if spare_mesh and pts.has(pn):
			var mi := _mesh_instance(spare_mesh)
			var xf := Transform3D(rot.get(pn, Basis()), pts[pn])
			_place(mi, xf)
			spares.append(xf)
	nosso_eixo = String(car.vehicle_id).begins_with("ATV") and car._tem("eixo_segue_roda") and truck.has("RearAxle")
	_coroa_pivo()
	if String(car.vehicle_id).begins_with("ATV") and car._tem("disco_gira"):
		_disco_freio()
	var vid := String(car.vehicle_id)
	if (vid.begins_with("ATV") or vid.begins_with("BIKE")) and car._tem("corrente_anima"):
		_corrente()
	liga_cpp()


## A coroa gira ~3 rad por passo de 50 Hz em alta e o pivô dela fica a ~60 cm
## da origem do nó: a interpolação de física do Godot (posição em reta, giro à
## parte) cortava o arco e ela "saía do lugar" mais quanto mais rápido (FPS >
## 50; no headless não aparece). Aqui a malha fica num nó com a origem no
## pivô: a interpolação só gira esse nó no lugar
func _coroa_pivo() -> void:
	if not truck.has("Sprocket"):
		return
	var t: Dictionary = truck.Sprocket
	var piv: Vector3 = Vector3(t.ancora.x, t.centro.y, t.centro.z) if nosso_eixo else t.ancora
	var no := Node3D.new()
	no.name = "CoroaPivo"
	add_child(no)
	var mi: MeshInstance3D = t.mi
	remove_child(mi)
	no.add_child(mi)
	mi.transform = Transform3D(Basis(), -piv)
	t.mi = no
	t.malha = mi
	t.no_piv = piv


## NOSSO (corrente_anima, ATV; o Matheus pediu): a corrente é uma volta plana
## de triângulos dentro do braço (Rear_Arm, x -0.105) com a faixa de elos da
## GEN_Components (UV y > 0.9, u ao longo da volta). Ela só tem a face de um
## lado: do outro sumia (descarte da face de trás). Aqui ela sai do braço
## com material próprio de 2 faces e a textura anda com a coroa: na volta da
## coroa o u anda k por radiano (medido na geometria), então o deslocamento
## do u = -k x giro acumulado da roda RL. No jogo ela é parada.
## Moto (as 10 iguais): 34 triângulos na malha da balança (RearAxle), faixa
## de elos da MXBike_Engine (UV y 0.637..0.678 no Godot), sem peça da coroa
## (a coroa é desenhada na roda de trás): a volta é em torno do AXLE_ANCHOR
## e o giro é o da roda de trás. A volta não é plana (x -0.106 na coroa,
## -0.094 no pinhão): a escolha vai só pela faixa do UV. As motos antigas
## (bônus) não têm corrente no modelo: vem a da moto de hoje com o mesmo
## pivô da balança e o mesmo eixo (car.CORRENTE_DE), com o material da
## balança delas (a mesma MXBike_Engine)
func _corrente() -> void:
	if not truck.has("RearAxle"):
		return
	var moto: bool = car.wheels.size() == 2
	if not moto and (not truck.has("Sprocket") or truck.RearAxle.mis.size() < 2):
		return
	var braco: MeshInstance3D = truck.RearAxle.mis[0 if moto else 1]   # ATV: "RearAxle/Rear_Arm"
	var mesh := braco.mesh as ArrayMesh
	if mesh == null:
		return
	var emprestada: bool = moto and car.CORRENTE_DE.has(car.chave())
	var mat_braco: Material = _mat_motor(braco) if emprestada else null
	if emprestada:
		mesh = _balanca_de(car.CORRENTE_DE[car.chave()])
		if mesh == null or mat_braco == null:
			return
	var centro: Vector3 = truck.RearAxle.ancora if moto else truck.Sprocket.centro
	var spin: Node3D = truck.RearAxle.rodas[0].spin_node if moto else truck.Sprocket.spin
	var cy: float = centro.y
	var cz: float = centro.z
	var resto := ArrayMesh.new()
	var malha := ArrayMesh.new()
	var mats_resto := []
	var mats := []
	var ks := []                     # du/dpsi nas arestas da volta da coroa (atrás do centro)
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv = a[Mesh.ARRAY_TEX_UV]
		var idx = a[Mesh.ARRAY_INDEX]
		var n: int = idx.size() if idx != null else vs.size()
		var fica := PackedInt32Array()
		var sai := PackedInt32Array()
		for t in range(0, n, 3):
			var ii := [idx[t], idx[t + 1], idx[t + 2]] if idx != null else [t, t + 1, t + 2]
			var e: bool = uv != null and (moto or absf(vs[ii[0]].x - vs[ii[1]].x) < 0.002 and absf(vs[ii[0]].x - vs[ii[2]].x) < 0.002)
			for i in ii:
				var fora: bool = (uv[i].y < 0.63 or uv[i].y > 0.685) if moto else uv[i].y < 0.9
				if e and fora:
					e = false
			for i in ii:
				(sai if e else fica).append(i)
			if e:
				for j in 3:
					var p0: Vector3 = vs[ii[j]]
					var p1: Vector3 = vs[ii[(j + 1) % 3]]
					if p0.z > cz or p1.z > cz:
						continue
					var a0 := atan2(p0.z - cz, p0.y - cy)
					var a1 := atan2(p1.z - cz, p1.y - cy)
					var da := wrapf(a1 - a0, -PI, PI)
					var du: float = uv[ii[(j + 1) % 3]].x - uv[ii[j]].x
					if absf(da) > 0.05 and absf(du) > 0.01:
						ks.append(du / da)
		var mat := mat_braco if emprestada else braco.get_surface_override_material(s)
		if not fica.is_empty():
			var a2 := a.duplicate()
			a2[Mesh.ARRAY_INDEX] = fica
			resto.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
			mats_resto.append(mat)
		if not sai.is_empty():
			var a3 := a.duplicate()
			a3[Mesh.ARRAY_INDEX] = sai
			malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a3)
			mats.append(mat)
	if malha.get_surface_count() == 0 or ks.is_empty():
		return
	if not emprestada:
		braco.mesh = resto
		for i in mats_resto.size():
			braco.set_surface_override_material(i, mats_resto[i])
	var mi := MeshInstance3D.new()
	mi.name = "Corrente"
	mi.mesh = malha
	var m2: StandardMaterial3D = (mats[0] as StandardMaterial3D).duplicate()
	m2.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in malha.get_surface_count():
		mi.set_surface_override_material(i, m2)
	add_child(mi)
	mi.position = off
	truck.RearAxle.mis.append(mi)        # vai com a pose do eixo (como o braço)
	ks.sort()
	corrente = {"mat": m2, "k": ks[ks.size() / 2], "giro": 0.0, "ultimo": spin.rotation.x, "spin": spin}


## malha da balança (RearAxle) da moto da pasta (assets/carros/<pasta>, pelo
## pecas.json)
static func _balanca_de(pasta: String) -> ArrayMesh:
	var dir := "res://assets/carros/" + pasta
	var j = JSON.parse_string(FileAccess.get_file_as_string(dir + "/pecas.json")) if FileAccess.file_exists(dir + "/pecas.json") else null
	if typeof(j) != TYPE_DICTIONARY or not (j.get("pecas", {}) as Dictionary).has("RearAxle"):
		return null
	return load(dir + "/" + String(j.pecas.RearAxle)) as ArrayMesh


## material da malha com a textura MXBike_Engine (a da corrente)
static func _mat_motor(mi: MeshInstance3D) -> Material:
	for s in mi.mesh.get_surface_count():
		var m := mi.get_surface_override_material(s) as BaseMaterial3D
		if m and m.albedo_texture and m.albedo_texture.resource_path.contains("MXBike_Engine"):
			return m
	return null


## textura da corrente andando com a coroa (GDScript nos 2 caminhos: é só o
## deslocamento do UV do material, não a pose)
func _corrente_passo() -> void:
	if corrente.is_empty():
		return
	var g: float = corrente.spin.rotation.x
	corrente.giro += wrapf(g - corrente.ultimo, -PI, PI)
	corrente.ultimo = g
	corrente.mat.uv1_offset.x = fposmod(-corrente.k * corrente.giro, 1.0)


## NOSSO (disco_gira, ATV; o Matheus pediu): o disco de freio de trás é um
## quadrado plano de 4 triângulos dentro do modelo do eixo (Axle), com a
## imagem do disco da GEN_Components (UV 0.25..0.5 x 0.64..0.89), e o jogo não
## gira o eixo: o disco ficava parado. Na vida real ele gira com o eixo. Aqui
## esses triângulos saem do eixo e giram com a roda RL no centro do quadrado
## (o mesmo eixo de giro da coroa), num nó com a origem no centro (como a
## coroa, pela interpolação de física)
func _disco_freio() -> void:
	if not truck.has("RearAxle") or not truck.has("Sprocket"):
		return
	var ax: Dictionary = truck.RearAxle
	var axle_mi: MeshInstance3D = ax.mis[0]      # "RearAxle" (o Axle) vem antes do Rear_Arm
	var mesh := axle_mi.mesh as ArrayMesh
	if mesh == null:
		return
	var resto := ArrayMesh.new()
	var disco := ArrayMesh.new()
	var mats_resto := []
	var mats_disco := []
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv = a[Mesh.ARRAY_TEX_UV]
		var idx = a[Mesh.ARRAY_INDEX]
		var n: int = idx.size() if idx != null else vs.size()
		var fica := PackedInt32Array()
		var sai := PackedInt32Array()
		for t in range(0, n, 3):
			var ii := [idx[t], idx[t + 1], idx[t + 2]] if idx != null else [t, t + 1, t + 2]
			var e_disco: bool = uv != null and absf(vs[ii[0]].x - vs[ii[1]].x) < 0.002 \
				and absf(vs[ii[0]].x - vs[ii[2]].x) < 0.002
			for i in ii:
				if e_disco and not (uv[i].x > 0.24 and uv[i].x < 0.51 and uv[i].y > 0.62 and uv[i].y < 0.91):
					e_disco = false
			for i in ii:
				(sai if e_disco else fica).append(i)
				if e_disco:
					lo = lo.min(vs[i])
					hi = hi.max(vs[i])
		var mat := axle_mi.get_surface_override_material(s)
		if not fica.is_empty():
			var a2 := a.duplicate()
			a2[Mesh.ARRAY_INDEX] = fica
			resto.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
			mats_resto.append(mat)
		if not sai.is_empty():
			var a3 := a.duplicate()
			a3[Mesh.ARRAY_INDEX] = sai
			disco.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a3)
			mats_disco.append(mat)
	if disco.get_surface_count() == 0:
		return
	axle_mi.mesh = resto
	for i in mats_resto.size():
		axle_mi.set_surface_override_material(i, mats_resto[i])
	var c: Vector3 = (lo + hi) * 0.5
	var no := Node3D.new()
	no.name = "DiscoPivo"
	add_child(no)
	var mi := MeshInstance3D.new()
	mi.name = "DiscoFreio"
	mi.mesh = disco
	for i in mats_disco.size():
		mi.set_surface_override_material(i, mats_disco[i])
	no.add_child(mi)
	mi.transform = Transform3D(Basis(), -c)
	truck.Disco = {"mi": no, "malha": mi, "no_piv": c, "centro": c, "spin": truck.Sprocket.spin}


## (re)liga o update em C++ conforme o carro_base.usar_cpp (F3)
func liga_cpp() -> void:
	_cpp = null
	if preload("res://carro/camadas/carro_base.gd").usar_cpp and ClassDB.class_exists("SuspensaoCpp"):
		_cpp = ClassDB.instantiate("SuspensaoCpp")
		if not _cpp.configurar(self):
			_cpp = null


## peças do eixo rígido dos trucks (só monta as que o pecas.json tem)
func _build_truck(pts: Dictionary, rot: Dictionary, dir: String, pecas: Dictionary) -> void:
	var rodas := {}
	for w in car.wheels:
		rodas[("F" if w.front else "R") + ("L" if w.left else "R")] = w
	for lado: String in ["LEFT", "RIGHT"]:
		var l := lado.substr(0, 1)
		var nome := lado.capitalize()                  # Left / Right
		var w0 = _ponto(pts, "WHEEL_FRONT_" + lado)    # id 1/2 da tabela (o _VISUAL no truck)
		var piv := "A_FRAME_" + lado
		var fr := _part(dir, pecas.get(nome + "Frame", ""))
		if fr and w0 != null and pts.has(piv) and rodas.has("F" + l):
			truck[nome + "Frame"] = {"mi": fr, "pivot": pts[piv], "div": w0.x, "roda": rodas["F" + l]}
			if car.chave() in car.TELESCOPIO and car._tem("telescopio"):
				var tele := _telescopio(fr)
				if not tele.is_empty():
					truck[nome + "Frame"].tele = tele
		# + o para-lama do ATVCompMap_A (Fairing LeftMudGuard no FrontLeftBrake:
		# "FrontLeftBrake/Fairing" no pecas.json, a mesma classe 0x221308)
		var bn := "Front" + nome + "Brake"
		var brs := []
		for k: String in pecas:
			if k == bn or k.begins_with(bn + "/"):
				var mi := _part(dir, pecas[k])
				if mi:
					brs.append(mi)
		if not brs.is_empty() and w0 != null and rodas.has("F" + l):
			truck[bn] = {"mis": brs, "w": w0, "roda": rodas["F" + l]}
	# moto (2 rodas): o 0x21e838 com < 3 rodas usa só a roda 1 (a de trás)
	var moto: bool = car.wheels.size() == 2
	var traseiras := [rodas.get("RL")] if moto else [rodas.get("RL"), rodas.get("RR")]
	if traseiras.has(null):
		return
	var rr_nome := "WHEEL_REAR_LEFT" if moto else "WHEEL_REAR_RIGHT"
	var axle := []
	for k in pecas:
		if k == "RearAxle" or k.begins_with("RearAxle/"):
			var mi := _part(dir, pecas[k])
			if mi:
				axle.append(mi)
	if not axle.is_empty() and pts.has("ARM_PIVOT") and pts.has("AXLE_ANCHOR") \
			and pts.has("WHEEL_REAR_LEFT") and pts.has(rr_nome):
		var ap: Vector3 = pts["ARM_PIVOT"]
		var an: Vector3 = pts["AXLE_ANCHOR"]
		var wl: Vector3 = pts["WHEEL_REAR_LEFT"]
		var wr: Vector3 = pts[rr_nome]
		# hl/hr (nosso_eixo): os cubos na ponta do eixo DA MALHA (altura e z
		# do AXLE_ANCHOR). No chassi de fábrica = o WHEEL_REAR_* (1 mm); nos
		# CHASSIS_ATV_03..08 (chassi_escolha) o eixo foi modelado 10 cm mais
		# alto e a roda presa no WHEEL_REAR_* afundava no chão
		truck.RearAxle = {"mis": axle, "a0": Vector3(0.0, ap.y, ap.z), "ancora": an,
			"wl": wl, "wr": wr, "hl": Vector3(wl.x, an.y, an.z), "hr": Vector3(wr.x, an.y, an.z),
			"rodas": traseiras}
	var livre := _part(dir, pecas.get("RearFreeAxle", ""))
	if livre and pts.has("WHEEL_REAR_LEFT") and pts.has(rr_nome):
		truck.RearFreeAxle = {"mi": livre, "rodas": traseiras,
			"wl": pts["WHEEL_REAR_LEFT"], "wr": pts[rr_nome]}
	# ATV: amortecedores na balança, guidão e coroa (ver o topo)
	for lado: String in ["LEFT", "RIGHT"]:
		var nome := lado.capitalize()
		var sh := _part(dir, pecas.get(nome + "Shocks", ""))
		var top := "SHOCKS_TOP_" + lado
		var bot := "SHOCKS_BOTTOM_" + lado
		if sh and truck.has(nome + "Frame") and pts.has(top) and pts.has(bot):
			truck[nome + "Shocks"] = {"mi": sh, "top": pts[top], "bottom": pts[bot]}
	# guidão (0x21dff8) com o que vai nele: na moto a capa HBarCover
	# ("Handlebar/Fairing"). "mi" = o guidão em si (acelerador, painel_moto)
	var gd := _part(dir, pecas.get("Handlebar", ""))
	if gd and pts.has("HANDLEBAR") and rot.has("HANDLEBAR"):
		var eixo := (rot["HANDLEBAR"] as Basis).y.normalized()
		var capas := _parts_com(dir, pecas, "Handlebar/")
		truck.Handlebar = {"mi": gd, "mis": [gd] + capas,
			"pivot": pts["HANDLEBAR"], "eixo": eixo}
		# capa do guidão da moto com as 2 faces (melhoria nossa, o Matheus dez/
		# 2026: "a placa do painel do Guv'nor buga na primeira pessoa"): o
		# modelo só tem o lado de fora e a câmera do guidão vê ela por trás
		# (saía em pedaços)
		if String(car.vehicle_id).begins_with("BIKE") and car._tem("capa_guidao_2_faces"):
			for c in capas:
				for i in (c as MeshInstance3D).get_surface_override_material_count():
					var m := (c as MeshInstance3D).get_surface_override_material(i) as BaseMaterial3D
					if m:
						m.cull_mode = BaseMaterial3D.CULL_DISABLED
		# moto: garfo (Front_Shocks_Pistons) e a capa dele (ForkCover) =
		# cCompPlace_FrontShock (0x21f488): o giro do guidão em volta do
		# HANDLEBAR e desce o curso visual da roda 0 no eixo da suspensão
		# (0x2221b8 = W+0x20, (0, 1, 0)), sem girar esse deslocamento
		var garfo := _parts_com(dir, pecas, "FrontShock")
		if not garfo.is_empty() and rodas.has("FL"):
			truck.FrontShock = {"mis": garfo, "pivot": pts["HANDLEBAR"], "eixo": eixo}
	var co := _part(dir, pecas.get("Sprocket", ""))
	if co and truck.has("RearAxle") and pts.has("AXLE_ANCHOR") and rodas.has("RL"):
		truck.Sprocket = {"mi": co, "ancora": pts["AXLE_ANCHOR"], "spin": rodas["RL"].spin_node,
			"centro": co.mesh.get_aabb().get_center()}


## malhas das peças com a chave do pecas.json = nome ou nome/<tipo>
## ("FrontShock" e "FrontShock/Fairing"); "Handlebar/" = só as de dentro
func _parts_com(dir: String, pecas: Dictionary, nome: String) -> Array:
	var out := []
	var pre := nome if nome.ends_with("/") else nome + "/"
	for k: String in pecas:
		if k == nome or k.begins_with(pre):
			var mi := _part(dir, pecas[k])
			if mi:
				out.append(mi)
	return out


## ponto pelo começo do nome, na ordem do arquivo (o jogo enche a tabela de
## ids assim: no truck o WHEEL_FRONT_LEFT_VISUAL vem antes do WHEEL_FRONT_LEFT)
static func _ponto(pts: Dictionary, nome: String):
	for k in pts:
		if String(k).begins_with(nome):
			return pts[k]
	return null


## matrizes das peças dos trucks pros cursos x (FL, FR, RL, RR) e o esterço do
## jogo. Separado do update pro teste comparar com a RAM. inclina = melhoria
## nossa (car.gd "eixo_rigido"): o eixo de trás também inclina pra ligar as
## 2 rodas (o jogo só sobe ele pela média e a roda soltava da ponta)
func pose_truck(x: Dictionary, steer: float, inclina := false, nosso := false) -> Dictionary:
	var out := {}
	for nome in ["LeftFrame", "RightFrame"]:
		if truck.has(nome):
			var t: Dictionary = truck[nome]
			var xi: float = x["FL" if nome == "LeftFrame" else "FR"]
			out[nome] = _about(t.pivot, Basis(Vector3.BACK, tan(xi / t.div)))
	for nome in ["FrontLeftBrake", "FrontRightBrake"]:
		if truck.has(nome):
			var t: Dictionary = truck[nome]
			var xi: float = x["FL" if nome == "FrontLeftBrake" else "FR"]
			var b := Basis(Vector3.UP, steer)
			out[nome] = Transform3D(b, t.w - b * t.w + Vector3(0.0, xi, 0.0))
	if truck.has("RearAxle"):
		var t: Dictionary = truck.RearAxle
		var m: Vector3 = (t.wl + t.wr) * 0.5 + Vector3(0.0, (x.RL + x.RR) * 0.5, 0.0)
		m.x = 0.0
		var a0: Vector3 = t.a0
		var a := acos(clampf((t.ancora - a0).normalized().dot((m - a0).normalized()), -1.0, 1.0))
		if t.ancora.y < m.y:
			a = -a
		out.RearAxle = _about(a0, Basis(Vector3.RIGHT, -a))
		var centro := m                 # pra onde o eixo aponta (o jogo: o meio dos cubos)
		if nosso:
			# NOSSO: o AXLE_ANCHOR no arco (raio dele em volta de a0) na altura
			# do meio dos cubos. Basis(RIGHT, th) gira (z + i y) de -th
			var r0 := Vector2(t.ancora.z - a0.z, t.ancora.y - a0.y)
			var dy := clampf(m.y - a0.y, -r0.length(), r0.length())
			var r1 := Vector2(signf(r0.x) * sqrt(maxf(r0.length_squared() - dy * dy, 0.0)), dy)
			out.RearAxle = _about(a0, Basis(Vector3.RIGHT, r0.angle() - r1.angle()))
			centro = Vector3(0.0, a0.y + r1.y, a0.z + r1.x)
		if inclina:
			# gira em volta da linha braço -> meio do eixo (como um eixo rígido
			# de verdade, preso no ARM_PIVOT): o eixo (x do modelo) girado de
			# phi em volta de u = (0, uy, uz) fica com inclinação tan(phi)·uz,
			# então phi = atan(s / uz), s = inclinação entre os 2 cubos
			var u := (centro - a0).normalized()
			if absf(u.z) > 0.1:
				var phi := atan(_inclinacao(t, x) / u.z)
				out.RearAxle = _about(a0, Basis(u, phi)) * out.RearAxle
	for nome in ["LeftShocks", "RightShocks"]:
		if truck.has(nome):
			var t: Dictionary = truck[nome]
			var esq: bool = nome == "LeftShocks"
			var b2: Vector3 = out["LeftFrame" if esq else "RightFrame"] * t.bottom
			var a := acos(clampf((t.bottom - t.top).normalized().dot((b2 - t.top).normalized()), -1.0, 1.0))
			out[nome] = _about(t.top, Basis(Vector3.BACK, -a if esq else a))
	if truck.has("Handlebar"):
		out.Handlebar = _about(truck.Handlebar.pivot, Basis(truck.Handlebar.eixo, steer))
	if truck.has("FrontShock"):
		var t: Dictionary = truck.FrontShock
		out.FrontShock = Transform3D(Basis(), Vector3(0.0, x.FL, 0.0)) * _about(t.pivot, Basis(t.eixo, steer))
	if truck.has("Sprocket"):
		var t: Dictionary = truck.Sprocket
		var piv: Vector3 = Vector3(t.ancora.x, t.centro.y, t.centro.z) if nosso else t.ancora
		out.Sprocket = out.RearAxle * _about(piv, Basis(Vector3.RIGHT, t.spin.rotation.x))
	if truck.has("Disco"):                # NOSSO (_disco_freio): gira com o eixo
		var t: Dictionary = truck.Disco
		out.Disco = out.RearAxle * _about(t.centro, Basis(Vector3.RIGHT, t.spin.rotation.x))
	if truck.has("RearFreeAxle"):
		var t: Dictionary = truck.RearFreeAxle
		out.RearFreeAxle = Transform3D(Basis(), Vector3(0.0, (x.RL + x.RR) * 0.5, 0.0))
		if inclina:
			var c: Vector3 = (t.wl + t.wr) * 0.5 + Vector3(0.0, (x.RL + x.RR) * 0.5, 0.0)
			c.x = 0.0
			out.RearFreeAxle = _about(c, Basis(Vector3.BACK, atan(_inclinacao(t, x)))) * out.RearFreeAxle
	return out


## inclinação (dy/dx) da linha entre os centros das 2 rodas de trás
static func _inclinacao(t: Dictionary, x: Dictionary) -> float:
	var hl: Vector3 = t.wl + Vector3(0.0, x.RL, 0.0)
	var hr: Vector3 = t.wr + Vector3(0.0, x.RR, 0.0)
	if absf(hl.x - hr.x) < 0.01:
		return 0.0
	return (hl.y - hr.y) / (hl.x - hr.x)


## Amortecedor da frente telescópico (melhoria nossa, car.gd TELESCOPIO): tira
## da malha da balança a mola (material *spring*) e o corpo do amortecedor
## (pedaço alto e fino: > 0.5 m de altura, < 15 cm de largura) e monta 3
## peças: o corpo de cima preso no chassi (no lugar dele com o curso 0, a
## ponta não sobe), a haste de baixo (o mesmo corpo, mais fino) presa na
## balança e a mola esticada entre as 2 pontas. Cada metade tem 60% do
## comprimento: comprimindo elas entram uma na outra. {} = não achou.
func _telescopio(fr: MeshInstance3D) -> Dictionary:
	var mesh := fr.mesh as ArrayMesh
	if mesh == null:
		return {}
	var resto := ArrayMesh.new()
	var corpo := ArrayMesh.new()
	var mola := ArrayMesh.new()
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix := PackedInt32Array(range(vs.size()))
		if a[Mesh.ARRAY_INDEX] != null:
			ix = a[Mesh.ARRAY_INDEX]
		var mat := mesh.surface_get_material(s)
		var e_mola: bool = mat != null and mat.resource_name.to_lower().contains("spring")
		# pedaços ligados (vértices na mesma posição contam como ligados)
		var pai := PackedInt32Array(range(vs.size()))
		var achar := func(i: int) -> int:
			while pai[i] != i:
				i = pai[i]
			return i
		var por_pos := {}
		for i in vs.size():
			var k := Vector3i((vs[i] * 1e4).round())
			if por_pos.has(k):
				pai[achar.call(i)] = achar.call(por_pos[k])
			else:
				por_pos[k] = i
		for t in range(0, ix.size(), 3):
			for j in [1, 2]:
				pai[achar.call(ix[t + j])] = achar.call(ix[t])
		var caixa := {}
		for i in vs.size():
			var r: int = achar.call(i)
			if not caixa.has(r):
				caixa[r] = AABB(vs[i], Vector3.ZERO)
			else:
				caixa[r] = caixa[r].expand(vs[i])
		var listas := {"resto": PackedInt32Array(), "corpo": PackedInt32Array(), "mola": PackedInt32Array()}
		for t in range(0, ix.size(), 3):
			var cx: AABB = caixa[achar.call(ix[t])]
			var qual := "resto"
			if e_mola:
				qual = "mola"
			elif cx.size.y > 0.5 and cx.size.x < 0.15 and cx.size.z < 0.15:
				qual = "corpo"
				lo = lo.min(cx.position)
				hi = hi.max(cx.end)
			listas[qual].append_array([ix[t], ix[t + 1], ix[t + 2]])
		for qual in listas:
			if listas[qual].is_empty():
				continue
			var b: Array = a.duplicate()
			b[Mesh.ARRAY_INDEX] = listas[qual]
			var alvo: ArrayMesh = {"resto": resto, "corpo": corpo, "mola": mola}[qual]
			alvo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
			alvo.surface_set_material(alvo.get_surface_count() - 1, mat)
	if corpo.get_surface_count() == 0:
		return {}
	fr.mesh = resto
	for i in resto.get_surface_count():
		var m := resto.surface_get_material(i)
		var m2: StandardMaterial3D = m.duplicate() if m is StandardMaterial3D else StandardMaterial3D.new()
		car.material_do_jogo(m2)
		fr.set_surface_override_material(i, m2)
	var c := (lo + hi) * 0.5
	var pecas := {"cima": _mesh_instance(corpo), "baixo": _mesh_instance(corpo)}
	if mola.get_surface_count() > 0:
		pecas.mola = _mesh_instance(mola)
	return {"pecas": pecas, "b0": Vector3(c.x, lo.y, c.z), "t0": Vector3(c.x, hi.y, c.z)}


## matrizes das 3 peças do telescópico pra matriz f da balança (frame do jogo)
static func pose_telescopio(tele: Dictionary, f: Transform3D) -> Dictionary:
	const METADE := 0.6       # cada metade do corpo, do comprimento parado
	const HASTE := 0.75       # largura da haste (a de baixo) x a do corpo
	var b0: Vector3 = tele.b0
	var t0: Vector3 = tele.t0
	var b: Vector3 = f * b0
	var t := t0
	var d0 := (t0 - b0).normalized()
	var l0 := t0.distance_to(b0)
	var giro := Basis(Quaternion(d0, (t - b).normalized()))
	# escala ao longo do eixo (k) e na largura (w) do amortecedor parado
	var escala := func(k: float, w: float) -> Basis:
		# v -> w v + (k - w)(d0 . v) d0, coluna a coluna
		return Basis(Vector3(w, 0, 0) + d0 * d0.x * (k - w), Vector3(0, w, 0) + d0 * d0.y * (k - w),
			Vector3(0, 0, w) + d0 * d0.z * (k - w))
	var cima: Basis = giro * escala.call(METADE, 1.0)
	var baixo: Basis = giro * escala.call(METADE, HASTE)
	var mola: Basis = giro * escala.call(t.distance_to(b) / l0, 1.0)
	return {"cima": Transform3D(cima, t - cima * t0), "baixo": Transform3D(baixo, b - baixo * b0),
		"mola": Transform3D(mola, b - mola * b0)}


func _part(dir: String, file: String) -> MeshInstance3D:
	if file == "":
		return null
	var path := dir.path_join(file)
	if not ResourceLoader.exists(path):
		return null
	var mesh := load(path) as Mesh
	if mesh == null:
		return null
	var mi := _mesh_instance(mesh)
	mi.name = file.get_basename()       # o PICK do print_tela mostra o bloco da peça
	return mi


func _mesh_instance(mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i)
		var m2: StandardMaterial3D = m.duplicate() if m is StandardMaterial3D else StandardMaterial3D.new()
		# pintura (o para-lama do ATV é Fairing): a mesma da carroceria
		if m and m.resource_name.ends_with("_white") and car.livery_atual:
			m2.albedo_texture = car.livery_atual
			car._mats_pintura.append(m2)
		# furo (coroa, discos e grades do ATV: o fundo preto da GEN_Components
		# tem alfa 0): o mesmo recorte da carroceria
		if m2.albedo_texture and car._tem_alfa(m2.albedo_texture):
			m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m2.alpha_scissor_threshold = car.ALFA_CORTE
		car.material_do_jogo(m2)
		mi.set_surface_override_material(i, m2)
	add_child(mi)
	mi.position = off
	return mi


## transform (no frame do modelo) que gira em volta de p
static func _about(p: Vector3, b: Basis) -> Transform3D:
	return Transform3D(b, p - b * p)


func _place(mi: Node3D, xf: Transform3D) -> void:
	if mi:
		mi.transform = Transform3D(Basis(), off) * xf


## matrizes de todas as peças pro curso x de cada canto (frame do modelo do
## jogo). steer = ângulo do jogo (Ry no frame do jogo). Separado do update pra
## o teste comparar com a RAM.
func pose(k: Dictionary, x: float, steer: float) -> Dictionary:
	var out := {}
	var b := Basis(k.u, atan(x / k.r)) if k.r > 1e-6 else Basis()
	var arm := _about(k.pivot, b)
	out.frame = arm
	var w0: Vector3 = k.w0
	var h: Vector3 = arm * w0
	if k.front:
		h.y = w0.y + x
	if rally:
		h = w0 + Vector3(0.0, x, 0.0)
	out.hub = h
	var bb := Basis(Vector3.UP, steer) if k.front else Basis()
	out.brake = Transform3D(bb, h - bb * w0)
	if k.has("top"):
		var top: Vector3 = k.top
		var bot: Vector3 = k.bottom
		if k.front:
			var b2: Vector3 = arm * bot
			var a := acos(clampf((bot - top).normalized().dot((b2 - top).normalized()), -1.0, 1.0))
			if k.left:
				a = -a
			out.shock = _about(top, Basis(Vector3.BACK, a))
		else:
			var q: Vector3 = arm * bot
			var p2 := Vector3(bot.x, q.y, q.z)
			# atan (não atan2), igual ao jogo
			var a := atan((top.y - bot.y) / (top.z - bot.z)) - atan((top.y - p2.y) / (top.z - p2.z))
			var r := Basis(Vector3.RIGHT, a)
			out.chamber = _about(top, r)
			out.piston = Transform3D(r, p2 - r * bot)
	return out


## Barras presas (melhoria nossa, nov/2026, pedido do Matheus): as balanças
## de trás dos buggies trazem barras finas (links) da roda até o chassi, e o
## jogo gira tudo junto com a balança em volta do eixo dela (A_FRAME, u):
## a barra cuja ponta de dentro não está nesse eixo fica com essa ponta
## passeando (solta, varando a carroceria). No Mosquito as 2 barras do freio
## de trás estão dentro do RearLeftFrameBrake (a da direita subia com a roda
## esquerda). Aqui elas saem da peça: a ponta de dentro fica presa no chassi
## e a de fora vai com a peça do canto mais perto dela (balança ou freio),
## esticando entre as 2. Barra = pedaço com <= 16 faces, >= 30 cm e <= 7 cm
## de grossura; da balança só as que têm a ponta de dentro a > 6 cm do eixo.
func _barras() -> void:
	var traseiros := corners.filter(func(k): return not k.front)
	for k in traseiros:
		for peca in ["frame", "brake"]:
			var mi: MeshInstance3D = k.get(peca)
			if mi == null or not (mi.mesh is ArrayMesh):
				continue
			var achadas := _separar_barras(mi)
			for b in achadas:
				# ponta de fora = a mais perto do centro de uma roda de trás
				var melhor = null
				var dist := INF
				for kk in traseiros:
					for ponta in [b.a, b.b]:
						var d: float = ponta.distance_to(kk.w0)
						if d < dist:
							dist = d
							melhor = [kk, ponta]
				var fora: Vector3 = melhor[1]
				var dentro: Vector3 = b.b if fora == b.a else b.a
				if peca == "frame":
					var u: Vector3 = k.u.normalized()
					var r: Vector3 = dentro - k.pivot
					if (r - u * r.dot(u)).length() < 0.06:
						b.volta.call()            # nasce no eixo: gira com a balança
						continue
				var no := _mesh_instance(b.malha)
				no.name = mi.name + "_barra"
				barras.append({"mi": no, "dentro": dentro, "fora": fora, "canto": melhor[0], "peca": peca})
			if not achadas.is_empty():
				achadas[0].sobra.call()


## tira da malha os pedaços que são barras finas; devolve [{malha, a, b, volta}]
## (volta() devolve o pedaço pra peça, quando a barra fica com ela)
func _separar_barras(mi: MeshInstance3D) -> Array:
	var mesh := mi.mesh as ArrayMesh
	var out := []
	var resto := {}               # superfície -> índices que ficam
	var arrs := []
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		arrs.append(a)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix := PackedInt32Array(range(vs.size()))
		if a[Mesh.ARRAY_INDEX] != null:
			ix = a[Mesh.ARRAY_INDEX]
		var pai := PackedInt32Array(range(vs.size()))
		var achar := func(i: int) -> int:
			while pai[i] != i:
				i = pai[i]
			return i
		var por_pos := {}
		for i in vs.size():
			var kp := Vector3i((vs[i] * 1e4).round())
			if por_pos.has(kp):
				pai[achar.call(i)] = achar.call(por_pos[kp])
			else:
				por_pos[kp] = i
		for t in range(0, ix.size(), 3):
			for j in [1, 2]:
				pai[achar.call(ix[t + j])] = achar.call(ix[t])
		var grupos := {}
		for t in range(0, ix.size(), 3):
			var r: int = achar.call(ix[t])
			if not grupos.has(r):
				grupos[r] = PackedInt32Array()
			grupos[r].append_array([ix[t], ix[t + 1], ix[t + 2]])
		resto[s] = []
		for r in grupos:
			var tri: PackedInt32Array = grupos[r]
			var e_barra := tri.size() / 3 <= 16
			var pa := Vector3.ZERO
			var pb := Vector3.ZERO
			if e_barra:
				var maior := -1.0
				for i in tri:
					for j in tri:
						var d := vs[i].distance_squared_to(vs[j])
						if d > maior:
							maior = d
							pa = vs[i]
							pb = vs[j]
				var eixo := (pb - pa).normalized()
				var grossura := 0.0
				for i in tri:
					var w := vs[i] - pa
					grossura = maxf(grossura, (w - eixo * w.dot(eixo)).length())
				e_barra = pa.distance_to(pb) >= 0.3 and grossura <= 0.07
			if not e_barra:
				resto[s].append_array(Array(tri))
				continue
			var m := ArrayMesh.new()
			var b: Array = a.duplicate()
			b[Mesh.ARRAY_INDEX] = tri
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
			m.surface_set_material(0, mesh.surface_get_material(s))
			var item := {"malha": m, "a": pa, "b": pb}
			var lista: Array = resto[s]
			item.volta = func(): lista.append_array(Array(tri))
			out.append(item)
	if out.is_empty():
		return out
	# a malha da peça é refeita no fim (as barras que voltaram entram de novo)
	var sobra := func():
		var nova := ArrayMesh.new()
		for s in resto:
			if resto[s].is_empty():
				continue
			var c: Array = arrs[s].duplicate()
			c[Mesh.ARRAY_INDEX] = PackedInt32Array(resto[s])
			nova.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, c)
			nova.surface_set_material(nova.get_surface_count() - 1, mesh.surface_get_material(s))
		mi.mesh = nova
		for i in nova.get_surface_count():
			var m0 := nova.surface_get_material(i)
			var m2: StandardMaterial3D = m0.duplicate() if m0 is StandardMaterial3D else StandardMaterial3D.new()
			car.material_do_jogo(m2)
			mi.set_surface_override_material(i, m2)
	for item in out:
		item.sobra = sobra
	return out


## matriz da barra: ponta de dentro parada, a de fora levada pela peça t
static func pose_barra(b: Dictionary, t: Transform3D) -> Transform3D:
	var i: Vector3 = b.dentro
	var o0: Vector3 = b.fora
	var o: Vector3 = t * o0
	var l0 := i.distance_to(o0)
	var d0 := (o0 - i) / l0
	var giro := Basis(Quaternion(d0, (o - i).normalized()))
	var s := i.distance_to(o) / l0
	var e := Basis(Vector3(1, 0, 0) + d0 * d0.x * (s - 1.0), Vector3(0, 1, 0) + d0 * d0.y * (s - 1.0),
		Vector3(0, 0, 1) + d0 * d0.z * (s - 1.0))
	var m := giro * e
	return Transform3D(m, i - m * i)


## Haste do amortecedor de trás esticando (melhoria nossa, nov/2026, pedido do
## Matheus): no jogo (0x21fb68) a câmara gira presa no SHOCK_CHAMBER e a haste
## vai rígida com a balança na mesma linha; com o comprimento fixo das 2 peças
## a haste solta da câmara com a roda pendurada (Mosquito) e passa por cima
## dela comprimindo (varava a carroceria no Inferno, Bulldog...). Aqui a
## haste escala ao longo do eixo (ponta de baixo presa na balança) pelo
## comprimento atual / o parado: fica sempre na mesma fração dentro da
## câmara. Só o desenho (o pose() continua o do jogo, teste_pecas).
static func haste_estica(k: Dictionary, hs: Transform3D) -> Transform3D:
	var top: Vector3 = k.top
	var bot: Vector3 = k.bottom
	var l0 := top.distance_to(bot)
	if l0 < 1e-4:
		return hs
	var s := top.distance_to(hs * bot) / l0
	var d := (top - bot) / l0
	var e := Basis(Vector3(1, 0, 0) + d * d.x * (s - 1.0), Vector3(0, 1, 0) + d * d.y * (s - 1.0),
		Vector3(0, 0, 1) + d * d.z * (s - 1.0))
	return hs * Transform3D(e, bot - e * bot)


## Câmara do amortecedor de trás encolhendo (melhoria nossa, dez/2026, print
## do Matheus no Phantom: "a suspensão traseira atravessa a bandeja"): no
## jogo (0x21fb68) a câmara tem o comprimento fixo, presa no SHOCK_CHAMBER, e
## a balança sobe em volta da ponta de baixo dela. No Phantom a câmara vai até
## 0.717 m no eixo e a chapa da balança fica em 0.679 parado e em 0.528
## comprimindo: a ponta fina saía 14 cm por baixo da chapa. Aqui ela encolhe
## no eixo (a partir do topo, a mola junto) só o que precisa pra não entrar
## na balança mais do que entra parada. Atrás a pose só depende do curso:
## a escala sai de uma tabela por curso (CAMARA_PASSOS, de min - 5 cm a max +
## 5 cm), com o raio do eixo da câmara contra a malha da balança na pose de
## cada curso (1ª face de cima pra baixo), só descendo com o curso.
## k.camara = {x0, dx, s}.
const CAMARA_PASSOS := 41
const CAMARA_MIN := 0.2          # menor escala (a câmara nunca some)


func _camaras() -> void:
	for k in corners:
		if k.front or not k.has("top") or k.get("chamber") == null or k.frame == null:
			continue
		var top: Vector3 = k.top
		var d0: Vector3 = ((k.bottom as Vector3) - top).normalized()
		var fim := 0.0
		var cm: Mesh = k.chamber.mesh
		for s in cm.get_surface_count():
			for v: Vector3 in cm.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				fim = maxf(fim, (v - top).dot(d0))
		if fim <= 0.0:
			continue
		var tris := PackedVector3Array()
		var fm: Mesh = k.frame.mesh
		for s in fm.get_surface_count():
			var a := fm.surface_get_arrays(s)
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ix := PackedInt32Array(range(vs.size()))
			if a[Mesh.ARRAY_INDEX] != null:
				ix = a[Mesh.ARRAY_INDEX]
			for t in ix:
				tris.append(vs[t])
		var w: Dictionary = k.wheel
		var x0: float = w.min - 0.05
		var dx: float = (w.max - w.min + 0.1) / (CAMARA_PASSOS - 1)
		# chapa no eixo da câmara em cada curso (INF = o eixo não pega a balança)
		var chapa := PackedFloat64Array()
		for i in CAMARA_PASSOS:
			var p := pose(k, x0 + dx * i, 0.0)
			var dc: Vector3 = (p.chamber as Transform3D).basis * d0
			var inv: Transform3D = (p.frame as Transform3D).affine_inverse()
			chapa.append(_raio_malha(inv * top, inv.basis * dc, tris))
		var parado := _raio_malha(top, (pose(k, 0.0, 0.0).chamber as Transform3D).basis * d0,
			tris)
		var entra := maxf(0.0, fim - parado) if parado < INF else 0.0
		# só desce com o curso: uma face fina que pega o eixo num trecho curto
		# (Viper) fazia a câmara encolher e voltar no meio do curso
		var escala := PackedFloat64Array()
		var muda := false
		var e := 1.0
		for t in chapa:
			if t < INF:
				e = minf(e, clampf((t + entra) / fim, CAMARA_MIN, 1.0))
			muda = muda or e < 1.0
			escala.append(e)
		if muda:
			k.camara = {"x0": x0, "dx": dx, "s": escala}


## distância da 1ª face da malha (tris, 3 vértices por face, no frame da
## balança) no raio o + d t, t > 0; INF sem face
static func _raio_malha(o: Vector3, d: Vector3, tris: PackedVector3Array) -> float:
	var melhor := INF
	for t in range(0, tris.size(), 3):
		var hit = Geometry3D.ray_intersects_triangle(o, d, tris[t], tris[t + 1], tris[t + 2])
		if hit != null:
			var dist: float = ((hit as Vector3) - o).dot(d)
			if dist > 0.0 and dist < melhor:
				melhor = dist
	return melhor


## a câmara (ch, girada em volta do topo) encolhida no eixo pela tabela do
## curso x (_camaras)
static func camara_encolhe(k: Dictionary, x: float, ch: Transform3D) -> Transform3D:
	var c: Dictionary = k.camara
	var tab: PackedFloat64Array = c.s
	var f := clampf((x - (c.x0 as float)) / (c.dx as float), 0.0, tab.size() - 1.0)
	var i := mini(int(f), tab.size() - 2)
	var s := lerpf(tab[i], tab[i + 1], f - i)
	if s >= 1.0:
		return ch
	var top: Vector3 = k.top
	var d0: Vector3 = ((k.bottom as Vector3) - top).normalized()
	var e := Basis(Vector3(1, 0, 0) + d0 * d0.x * (s - 1.0), Vector3(0, 1, 0) + d0 * d0.y * (s - 1.0),
		Vector3(0, 0, 1) + d0 * d0.z * (s - 1.0))
	return ch * Transform3D(e, top - e * top)


## steer_angle: ângulo das rodas no frame do jogo (car.gd a_jogo)
func update(steer_angle: float) -> void:
	_corrente_passo()
	if _cpp and _cpp.update(steer_angle):
		if car.suspensao_moto:           # NOSSO: depois da conta do jogo, nos 2 modos
			car.suspensao_moto.passo(self, steer_angle)
		return
	for k in corners:
		var w: Dictionary = k.wheel
		# curso visual do jogo (0x222078) = curso + tremida (car.gd)
		var x: float = clampf(w.x, w.min, w.max) + w.get("jit", 0.0)
		var p := pose(k, x, steer_angle)
		_place(k.frame, p.frame)
		w.pivot.position = off + p.hub
		_place(k.brake, p.brake)
		if p.has("shock"):
			_place(k.shock, p.shock)
		if p.has("chamber"):
			var ch: Transform3D = p.chamber
			if k.has("camara"):
				ch = camara_encolhe(k, x, ch)
			_place(k.get("chamber"), ch)
			var hs: Transform3D = p.piston
			if car._tem("haste_estica"):
				hs = haste_estica(k, hs)
			_place(k.get("piston"), hs)
		k.ultima = p
	for b in barras:
		_place(b.mi, pose_barra(b, b.canto.ultima[b.peca]))
	if truck.is_empty():
		return
	var x := {}
	for w in car.wheels:
		x[("F" if w.front else "R") + ("L" if w.left else "R")] = clampf(w.x, w.min, w.max) + w.get("jit", 0.0)
	if not x.has("RR"):                   # moto: o eixo de trás só pela roda 1 (0x21e838)
		x.RR = x.get("RL", 0.0)
	var inclina: bool = car._tem("eixo_rigido")
	var p := pose_truck(x, steer_angle, inclina, nosso_eixo)
	var desloca: Dictionary = car.BALANCA_DESLOCA.get(car.chave(), {}) if car._tem("balanca_desloca") else {}
	for nome in p:
		var t: Dictionary = truck[nome]
		if desloca.has(nome):
			p[nome] = Transform3D(Basis(), desloca[nome]) * p[nome]
		var xf: Transform3D = p[nome]
		if t.has("no_piv"):              # coroa: o nó fica no pivô (_coroa_pivo)
			xf = xf * Transform3D(Basis(), t.no_piv)
		for mi in t.get("mis", [t.get("mi")]):
			_place(mi, xf)
		if t.has("tele"):
			for k in t.tele.pecas:
				_place(t.tele.pecas[k], pose_telescopio(t.tele, p[nome])[k])
	# as rodas de trás inclinam junto com o eixo (só giram no lugar: o centro
	# continua o da física)
	for nome in ["RearAxle", "RearFreeAxle"]:
		if truck.has(nome):
			var t: Dictionary = truck[nome]
			var cam := atan(_inclinacao(t, x)) if inclina else 0.0
			for w in t.rodas:
				w.pivot.rotation.z = cam
	# NOSSO (nosso_eixo): as rodas de trás presas na ponta do eixo
	if nosso_eixo and p.has("RearAxle"):
		var t: Dictionary = truck.RearAxle
		t.rodas[0].pivot.position = off + p.RearAxle * t.hl
		t.rodas[1].pivot.position = off + p.RearAxle * t.hr
	if car.suspensao_moto:               # NOSSO: garfo no eixo e amortecedor na balança
		car.suspensao_moto.passo(self, steer_angle)
