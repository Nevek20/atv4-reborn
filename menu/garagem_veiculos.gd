extends RefCounted
## A ficha de cada veículo pras telas da garagem: nome, preço, se está
## trancado e as 3 barras (POWER, CORNERING, WEIGHT do LAYER_VEHICLE_MAIN e
## do LAYER_CHANGE_VEHICLE).
##
## Fonte de cada número:
##   nome    = tabela de textos pela chave do vehicles.xml (BUGGY_10 =
##             "Renegade (PRO)"); a lista é a frota do remake (main.frota_jogo),
##             na ordem do jogo.
##   preço   = Cost do vehicles.xml (sem Cost = 0: o jogo libera por
##             progresso, não por dinheiro).
##   trancado = UnlockableData DefaultState="LOCKED". NOSSO: aqui dá pra
##             escolher assim mesmo (ainda não tem carreira nem crédito).
##   POWER   = Drive_torque x 250 (a conta do jogo: a ficha da tela de opções
##             do speedrun dá 269.9 HP pro Sphinx com motor 1.0 e o Renegade
##             de fábrica 440.6 HP = 1.7624 x 250; docs/historico.md).
##   WEIGHT  = Mass x 2204 lbs (1 t = 2204 lbs: o mesmo vídeo mostra 2204 lbs
##             com BodyMass L2 = 1.0 t). Em português a tela do jogo diz
##             "Peso kg", então aí vai a massa em kg.
##   CORNERING = NOSSO, provisório: o jogo tem uma conta própria que ainda
##             não foi achada no exe. Aqui a barra é o Understeer_coefficient
##             do BasicSteering ao contrário (quanto menos subesterço, mais
##             cheia: o Renegade tem 20 e a base do buggy 22) e sem número.
##             A conferir com o save state da garagem.
## O tamanho de cada barra (0 a 1) é NOSSO: o menor da frota vazio, o maior
## cheio.

const Main := preload("res://main.gd")
const VehicleData := preload("res://carro/vehicle_data.gd")
const Pecas := preload("res://carro/pecas.gd")
const VEICULOS_XML := "res://data/vehicles.xml"
const UPGRADES_XML := "res://data/upgrades.xml"
const HP_POR_TORQUE := 250.0      # Drive_torque (kN·m) -> HP (ficha do jogo)
const LBS_POR_TON := 2204.0

var fichas := {}                  # id -> {nome, custo, trancado, hp, kg, sub}
var ordem: Array = []             # ids na ordem da frota
var _lim := {}                    # "hp" -> [menor, maior] da frota


func carregar() -> void:
	var xml := _ler_vehicles()
	var frota := Main.frota_jogo()
	for i in frota.size():
		var v: Dictionary = frota[i]
		var id := String(v.id)
		if fichas.has(id):
			continue                 # o bônus e os extras repetem o id da física
		ordem.append(id)
		var x: Dictionary = xml.get(id, {})
		var f := {"i": i, "nome": id, "custo": int(x.get("Cost", 0)),
			"trancado": String(x.get("estado", "UNLOCKED")) == "LOCKED"}
		f.merge(_fisica(v))
		fichas[id] = f
	for k in ["hp", "kg", "sub"]:
		var menor := INF
		var maior := -INF
		for id in fichas:
			menor = minf(menor, float(fichas[id][k]))
			maior = maxf(maior, float(fichas[id][k]))
		_lim[k] = [menor, maxf(maior, menor + 0.001)]


## Cost e UnlockableData de cada veículo do vehicles.xml
static func _ler_vehicles() -> Dictionary:
	var out := {}
	var p := XMLParser.new()
	if p.open(VEICULOS_XML) != OK:
		return out
	var atual := ""
	while p.read() == OK:
		if p.get_node_type() != XMLParser.NODE_ELEMENT:
			continue
		if p.get_node_name() == "Vehicle":
			atual = p.get_named_attribute_value_safe("Name")
			out[atual] = {"Cost": int(p.get_named_attribute_value_safe("Cost")),
				"ordem": int(p.get_named_attribute_value_safe("FEOrder")),
				"classe": p.get_named_attribute_value_safe("Class")}
		elif p.get_node_name() == "UnlockableData" and out.has(atual):
			out[atual]["estado"] = p.get_named_attribute_value_safe("DefaultState")
	return out


## potência, massa e subesterço do carro já com as peças salvas (a mesma
## conta do car.gd: lerp entre _non_tuned e _fully_tuned pelo nível da peça)
static func _fisica(v: Dictionary) -> Dictionary:
	var d := VehicleData.new()
	d.load_files(Main.dados(v))
	var chave := String(v.get("tune_id", v.id))
	var t := VehicleData.factory_tuning(VEICULOS_XML, UPGRADES_XML, chave, Pecas.salvas(String(v.id)))
	return {"hp": d.tuned("Engine", "Drive_torque", t.engine) * HP_POR_TORQUE,
		"kg": d.tuned("RigidBody", "Mass", t.mass) * 1000.0,
		"sub": d.tuned("BasicSteering", "Understeer_coefficient", t.understeer)}


func ids() -> Array:
	return ordem.duplicate()


## índice do veículo na frota_jogo() (-1 se não tem)
func indice(id: String) -> int:
	return int(fichas.get(id, {}).get("i", -1))


func preco(id: String) -> int:
	return int(fichas.get(id, {}).get("custo", 0))


func trancado(id: String) -> bool:
	return bool(fichas.get(id, {}).get("trancado", false))


## as 3 barras: chave -> [0..1, texto do número]
func barras(id: String, metrico := false) -> Dictionary:
	var f: Dictionary = fichas.get(id, {})
	if f.is_empty():
		return {}
	var peso: float = f.kg * (1.0 if metrico else LBS_POR_TON / 1000.0)
	return {
		"power": [_frac("hp", f.hp), "%d" % roundi(f.hp)],
		"cornering": [1.0 - _frac("sub", f.sub), ""],
		"weight": [_frac("kg", f.kg), "%d" % roundi(peso)],
	}


func _frac(k: String, v: float) -> float:
	var l: Array = _lim.get(k, [0.0, 1.0])
	return clampf((v - float(l[0])) / (float(l[1]) - float(l[0])), 0.0, 1.0)
