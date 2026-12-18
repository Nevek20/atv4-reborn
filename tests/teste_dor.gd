extends SceneTree
## Voz de dor e raspão do piloto caído (0x36ee70, som/sfx_carro.piloto_passo):
##  - a conta sem física: |vn| do contato do tronco > RiderThreshold (0.7)
##    toca o Small do RiderM (masculino) ou RiderF (feminino), espera
##    MinRetriggerTime (0.2 s = 10 passos); 0.6 não toca; com o piloto no
##    ATV nada; deslizando (|n . v̂| < 0.25, > 2.5 mph) o raspão (Surface
##    Dirt) toca e solta MinScrapeTime (0.25 s) depois; com a espera do
##    retrigger correndo o raspão não arma (o jogo é assim);
##  - melhoria voz_dor_trocada (NOSSA): homem RiderF, mulher RiderM; a conta
##    do jogo acima roda com ela desligada;
##  - queda de verdade: ATV_04 num fardo de 100 kg a 17 m/s, o piloto voa e
##    o tronco bate no chão: grita (RiderM, ou RiderF com a melhoria) e o vn
##    que disparou é > 0.7 (lista os gritos dos 4 s seguintes).
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_dor.gd

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const DT := 1.0 / 50.0

var car
var falhas := 0
var t := 0.0
var fardo: RigidBody3D
var conta_feita := false
var vn_max := 0.0
var queda_t := -1.0
var gritos: Array = []


func _initialize() -> void:
	var chao := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	chao.add_child(cs)
	root.add_child(chao)
	for x in Main.frota_jogo():
		if x.id == "ATV_04":
			car = Car.new()
			Main.configurar(car, x)
	if car == null:
		return
	root.add_child(car)
	car.reset_to(Vector3(0, 0.8, 0), 0.0)
	fardo = RigidBody3D.new()
	var cp := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(2.0, 1.0, 1.2)
	cp.shape = bx
	fardo.add_child(cp)
	fardo.mass = 100.0
	fardo.position = Vector3(0, 0.5, 6)
	root.add_child(fardo)


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _limpa(s) -> void:
	s.dor_tocadas.clear()
	s._dor_ret = 0.0
	s._dor_raspa_t = 0.0
	s.raspa_piloto.parar()


## só a espera do retrigger (dor_tocadas fica)
func _limpa_espera(s) -> void:
	s._dor_ret = 0.0


## a conta do 0x36ee70 sem física
func _conta() -> void:
	var s = car.sfx
	var thr := float(s.colisoes.get("RiderThreshold", -1.0))
	var ret := float(s.colisoes.get("MinRetriggerTime", -1.0))
	var scr := float(s.colisoes.get("MinScrapeTime", -1.0))
	print("Collisions: RiderThreshold %.3f, MinRetriggerTime %.2f, MinScrapeTime %.2f" % [thr, ret, scr])
	if absf(thr - 0.7) > 1e-3 or absf(ret - 0.2) > 1e-6 or absf(scr - 0.25) > 1e-6:
		_falha("valores do <Collisions> do SoundDatabase.xml")
	var parado := Vector3.ZERO
	var trocada: bool = s.VOZ_TROCADA
	s.VOZ_TROCADA = false
	# masculino: |vn| 1.0 toca RiderM com o volume do patch x master
	_limpa(s)
	s.piloto_passo(DT, true, true, -1.0, Vector3.UP, parado, false)
	var vol_quer := 0.7 * float(s.master.get("CollisionVolume", 0.8)) * float(s.master.get("SFXVolume", 1.0))
	print("vn -1.0 masculino: %s (volume quer %.3f)" % [str(s.dor_tocadas), vol_quer])
	if s.dor_tocadas.size() != 1 or s.dor_tocadas[0][0] != "RiderM" or s.dor_tocadas[0][1] != "RiderM" \
			or absf(float(s.dor_tocadas[0][2]) - vol_quer) > 1e-3:
		_falha("vn 1.0 não tocou o RiderM Small")
	# espera do retrigger: nada nos 9 passos seguintes, toca até o 11º
	var de_novo := -1
	for k in range(1, 12):
		s.piloto_passo(DT, true, true, -1.0, Vector3.UP, parado, false)
		if s.dor_tocadas.size() > 1:
			de_novo = k
			break
	print("retrigger: toca de novo no passo %d (0.2 s = 10)" % de_novo)
	if de_novo < 10 or de_novo > 11:
		_falha("espera do retrigger")
	# abaixo do limite, piloto no ATV, sem contato
	_limpa(s)
	s.piloto_passo(DT, true, true, -0.6, Vector3.UP, parado, false)
	s.piloto_passo(DT, false, true, -5.0, Vector3.UP, parado, false)
	s.piloto_passo(DT, true, false, -5.0, Vector3.UP, parado, false)
	s.piloto_passo(DT, true, true, 0.69, Vector3.UP, parado, false)
	print("0.6, no ATV, sem contato, +0.69: %d tocadas" % s.dor_tocadas.size())
	if not s.dor_tocadas.is_empty():
		_falha("tocou sem passar do limite / com o piloto no ATV / sem contato")
	# |vn| (o jogo usa o valor absoluto): +0.8 toca
	s.piloto_passo(DT, true, true, 0.8, Vector3.UP, parado, false)
	if s.dor_tocadas.size() != 1:
		_falha("+0.8 não tocou (o jogo compara |vn|)")
	# feminino: RiderF
	_limpa(s)
	s.piloto_passo(DT, true, true, -2.0, Vector3.UP, parado, true)
	print("feminina: %s" % str(s.dor_tocadas))
	if s.dor_tocadas.size() != 1 or s.dor_tocadas[0][0] != "RiderF" or s.dor_tocadas[0][1] != "RiderF":
		_falha("piloto feminina não tocou o RiderF")
	# raspão: deslizando a 3 m/s pelo chão
	_limpa(s)
	s.piloto_passo(DT, true, true, -0.1, Vector3.UP, Vector3(3, 0, 0), false)
	var toca: bool = s.raspa_piloto.tocando
	var nome: String = s.raspa_piloto.nome
	var vol: float = s.raspa_piloto.volume
	var solta := -1
	for k in range(1, 20):
		s.piloto_passo(DT, false, false, 0.0, Vector3.ZERO, Vector3.ZERO, false)
		if not s.raspa_piloto.tocando:
			solta = k
			break
	var vol_r := 0.5 * float(s.master.get("CollisionVolume", 0.8)) * float(s.master.get("SFXVolume", 1.0))
	print("raspão: toca %s (%s %.2f, quer Dirt %.2f), solta %d passos depois (0.25 s = 13)" % [toca, nome, vol, vol_r, solta])
	if not toca or nome != "Dirt" or absf(vol - vol_r) > 1e-3 or solta < 12 or solta > 14:
		_falha("raspão do piloto")
	# devagar (2 mph) ou batendo de frente: sem raspão
	_limpa(s)
	s.piloto_passo(DT, true, true, -0.1, Vector3.UP, Vector3(0.9, 0, 0), false)
	s.piloto_passo(DT, true, true, -0.1, Vector3.UP, Vector3(0, -3, 0), false)
	if s.raspa_piloto.tocando:
		_falha("raspão devagar ou batendo de frente")
	# com a espera do retrigger correndo o raspão não arma (0x36ef08)
	_limpa(s)
	s.piloto_passo(DT, true, true, -1.0, Vector3.UP, parado, false)
	s.piloto_passo(DT, true, true, -0.1, Vector3.UP, Vector3(3, 0, 0), false)
	print("raspão com o retrigger correndo: %s (o jogo: não arma)" % s.raspa_piloto.tocando)
	if s.raspa_piloto.tocando:
		_falha("raspão armou com a espera do retrigger")
	_limpa(s)
	# melhoria voz_dor_trocada: os patches da voz invertem
	s.VOZ_TROCADA = true
	s.piloto_passo(DT, true, true, -2.0, Vector3.UP, parado, false)
	_limpa_espera(s)
	s.piloto_passo(DT, true, true, -2.0, Vector3.UP, parado, true)
	print("voz trocada: homem e mulher %s" % str(s.dor_tocadas))
	if s.dor_tocadas.size() != 2 or s.dor_tocadas[0][0] != "RiderF" or s.dor_tocadas[1][0] != "RiderM":
		_falha("voz_dor_trocada não inverteu o RiderM / RiderF")
	_limpa(s)
	s.VOZ_TROCADA = trocada


func _physics_process(dt: float) -> bool:
	if car == null:
		print("teste_dor: FALHA (sem o ATV_04: rode o tools/montar_assets.py)")
		return true
	if car.sfx == null:
		print("teste_dor: FALHA (sem o som: falta assets/sons, rode o tools/sfx_jogo.py)")
		quit(1)
		return true
	if not conta_feita:
		conta_feita = true
		_conta()
	t += dt
	if t >= 1.0 and t - dt < 1.0:
		car.linear_velocity = Vector3(0, 0, 17.0)
	if t >= 1.0 and car.piloto_no_carro:
		car.test_input = {"thr": 1.0, "brk": 0.0, "steer": 0.0}
	var rg = car.ragdoll
	if not car.piloto_no_carro and queda_t < 0.0:
		queda_t = t
	if rg and is_instance_valid(rg) and rg.ligado and rg.contato_tronco:
		vn_max = maxf(vn_max, absf(rg.vn_tronco))
	if rg and is_instance_valid(rg) and car.sfx.dor_tocadas.size() > gritos.size():
		gritos.append("%.2f s (|vn| %.2f)" % [t - queda_t, absf(rg.vn_tronco)])
	if queda_t >= 0.0 and t - queda_t > 4.0:
		var s = car.sfx
		print("queda a 17 m/s no fardo: caiu em %.2f s, ragdoll %s, |vn| máx do tronco %.2f" % [queda_t,
			rg != null, vn_max])
		print("gritos nos 4 s depois da queda: %d %s" % [gritos.size(), str(gritos)])
		if rg == null:
			_falha("sem ragdoll")
		elif s.dor_tocadas.is_empty():
			_falha("o piloto caiu e não gritou")
		elif s.dor_tocadas[0][0] != ("RiderF" if s.VOZ_TROCADA else "RiderM"):
			_falha("piloto masculino gritou %s" % s.dor_tocadas[0][0])
		elif vn_max <= 0.7:
			_falha("gritou sem vn > 0.7")
		print("teste_dor: " + ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
		quit(0 if falhas == 0 else 1)
		return true
	if t > 10.0:
		_falha("não caiu no fardo")
		print("teste_dor: FALHA (%d)" % falhas)
		quit(1)
		return true
	return false
