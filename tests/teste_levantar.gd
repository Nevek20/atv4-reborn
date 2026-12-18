extends SceneTree
## Levantar depois da queda fraca (Post_Crash, 0x19a528) x a reposição do jogo
## (0x1833d8 pede 2 s depois da queda; a tela preta corta o que vier depois):
## ATV_04 tombando de lado devagar (parado e a 5 m/s, pros 2 lados, de frente
## e 30 graus torto) em 6 pontos da rota do RX01, relevo de verdade. Conta
## quantas das 48 quedas entram no Post_Crash antes dos 2 s, com a melhoria
## ragdoll_protege e sem ela (o jogo). Carro novo em cada queda (o ragdoll é
## caótico: o resto da queda anterior mudava 3 em 24). A melhoria não pode
## levantar bem MENOS que o jogo: esticar de costas ou de bruços mexia o
## tronco e passava dos 2 s (14 x 17 em 24 antes do conserto, dez/2026).
## E o pedido da reposição: no jogo sai aos 2 s mesmo no meio do levantar;
## com a levantar_espera (NOSSO) sai só com o clipe acabado (no máximo
## LEVANTAR_MAX a mais), e quem não levantou continua nos 2 s.
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_levantar.gd

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Terrain := preload("res://pista/terrain.gd")
const Corrida := preload("res://pista/corrida.gd")
const Melhorias := preload("res://melhorias.gd")
const LINKS := [5, 15, 25, 35, 45, 55]
const VELS := [0.0, 5.0]
const REPOE := 2.0            # s da queda até o pedido de reposição (0x1833d8)
const GIROS := [0.0, 30.0]
const MIN_JOGO := 24          # o jogo levanta em 31 a 38 de 48 (dez/2026)
const LEVANTAR_MAX := 2.0     # carro_atv.LEVANTAR_MAX
const FOLGA := 4              # ruído do ragdoll: a mesma conta muda ~3 de 48 com a ordem dos corpos

var car
var frota_atv
var terrain
var casos: Array = []
var i := 0
var t := 0.0
var t_queda := -1.0
var t_post := -1.0
var t_repor := -1.0           # 1º pedido de reposição (repor_queda)
var falta_repor := 0.0        # quanto faltava do levantar no pedido
var dur_post := 0.0
var protege := true
var antes := {true: 0, false: 0}
var inteiro := {true: 0, false: 0}   # levantar inteiro antes do pedido
var erros: Array = []
var tempos := {true: [], false: []}
var desligadas_orig: PackedStringArray


func _initialize() -> void:
	desligadas_orig = Melhorias.desligadas
	terrain = Terrain.new()
	root.add_child(terrain)
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/pistas/rx01/corrida.json"))
	for l in LINKS:
		for v in VELS:
			for lado in [1.0, -1.0]:
				for g in GIROS:
					casos.append([l, Corrida.mundo(d.links[l].p), Corrida.dir_mundo(d.links[l].dir), v, lado, g])
	for x in Main.frota_jogo():
		if x.id == "ATV_04":
			frota_atv = x


func _comeca() -> void:
	var off := PackedStringArray(desligadas_orig)
	if not protege:
		off.append("ragdoll_protege")
		off.append("levantar_espera")
	Melhorias.desligadas = off
	if car:
		car.free()
	car = Car.new()
	car.name = "ATV"          # o ragdoll sorteia pela hash do nome: o automático muda de uma vez pra outra
	Main.configurar(car, frota_atv)
	root.add_child(car)
	car.terrain = terrain
	var c: Array = casos[i]
	var p: Vector3 = c[1]
	var dv: Vector3 = (c[2] as Vector3).rotated(Vector3.UP, deg_to_rad(c[5]))
	car.reset_to(Vector3(p.x, terrain.height_at(p.x, p.z) + 1.0, p.z), atan2(dv.x, dv.z))
	car.global_transform.basis = car.global_transform.basis * Basis(Vector3.BACK, deg_to_rad(80.0 * c[4]))
	car.linear_velocity = dv.normalized() * c[3]
	t = 0.0
	t_queda = -1.0
	t_post = -1.0
	t_repor = -1.0
	car.repor_queda.connect(_pedido)


func _pedido() -> void:
	if t_repor < 0.0:
		t_repor = t
		falta_repor = car.piloto.post_falta()


func _physics_process(dt: float) -> bool:
	if frota_atv == null:
		print("teste_levantar: FALHA (sem o ATV_04: rode o tools/montar_assets.py)")
		quit(1)
		return true
	if car == null:
		_comeca()
		return false
	t += dt
	if not car.piloto_no_carro and t_queda < 0.0:
		t_queda = t
	var rg = car.ragdoll
	if t_queda >= 0.0 and t_post < 0.0 and rg and is_instance_valid(rg) and rg.post != "":
		t_post = t
		dur_post = car.piloto.post_falta()
	var esperando := t_queda < 0.0 or t_repor < 0.0 or (t_post < 0.0 and t - t_queda <= 4.0)
	if esperando and t <= 8.0:
		return false
	var dtp := t_post - t_queda if t_post >= 0.0 else -1.0
	if dtp >= 0.0 and dtp < REPOE:
		antes[protege] += 1
	_confere_pedido(dtp)
	(tempos[protege] as Array).append("%.2f" % dtp if dtp >= 0.0 else ("-" if t_queda >= 0.0 else "não caiu"))
	i += 1
	if i < casos.size():
		_comeca()
		return false
	if protege:
		protege = false
		i = 0
		_comeca()
		return false
	Melhorias.desligadas = desligadas_orig
	return _fim()


## o pedido da reposição: jogo aos 2 s sempre; melhoria depois do levantar
## que começou antes dos 2 s acabar
func _confere_pedido(dtp: float) -> void:
	if t_queda < 0.0:
		return
	var atraso := t_repor - t_queda if t_repor >= 0.0 else -1.0
	var levantou := dtp >= 0.0 and dtp < REPOE
	if levantou and t_post <= t_repor and falta_repor <= 0.0:
		inteiro[protege] += 1
	var nome := "caso %d (%s)" % [i, "melhoria" if protege else "jogo"]
	if atraso < REPOE - 0.05 or atraso > REPOE + LEVANTAR_MAX + 0.05:
		erros.append("%s: reposição pedida %.2f s depois da queda" % [nome, atraso])
	elif protege and levantou:
		if falta_repor > 0.0 and atraso < REPOE + LEVANTAR_MAX:
			erros.append("%s: pedido com %.2f s de levantar faltando" % [nome, falta_repor])
	elif atraso > REPOE + 0.05:
		erros.append("%s: pedido %.2f s depois da queda (2.0 do jogo)" % [nome, atraso])


func _fim() -> bool:
	print("caso (link, m/s, lado, giro): levanta quantos s depois da queda, melhoria | jogo ('-' = não levanta em 4 s)")
	for k in casos.size():
		var c: Array = casos[k]
		print("  %2d %.0f %+.0f %2.0f: %5s | %5s" % [c[0], c[3], c[4], c[5], tempos[true][k], tempos[false][k]])
	var n := casos.size()
	print("levantou antes dos %.0f s: melhoria %d de %d, jogo %d de %d" % [REPOE, antes[true], n, antes[false], n])
	print("levantar inteiro antes da tela preta: melhoria %d de %d, jogo %d de %d (clipe %.2f s)" % [inteiro[true], n, inteiro[false], n, dur_post])
	var falhas := 0
	for e in erros:
		falhas += 1
		print("  FALHA: " + e)
	if inteiro[true] < antes[true]:
		falhas += 1
		print("  FALHA: com a levantar_espera %d levantaram e só %d inteiros" % [antes[true], inteiro[true]])
	for k in n:
		if tempos[true][k] == "não caiu" or tempos[false][k] == "não caiu":
			falhas += 1
			print("  FALHA: caso %d não caiu" % k)
			break
	if antes[false] < MIN_JOGO:
		falhas += 1
		print("  FALHA: o jogo levantou só %d (era 31 a 38)" % antes[false])
	if antes[true] < antes[false] - FOLGA:
		falhas += 1
		print("  FALHA: a melhoria ragdoll_protege levanta menos que o jogo")
	print("teste_levantar: " + ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	quit(0 if falhas == 0 else 1)
	return true
