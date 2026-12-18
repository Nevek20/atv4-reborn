extends RefCounted
## Peças compradas (oficina, aba Upgrade; no jogo: Garage > Vehicle >
## Upgrade). As opções e os efeitos são os do upgrades.xml (14889), por
## classe (Buggy, Truck); as de fábrica são a DefaultConfig do vehicles.xml
## (14887). A troca entra no lugar da DefaultConfig na mesma conta de
## fábrica (vehicle_data.factory_tuning: efeitos somam por tipo, presos em
## 0..1). Pneu (Tire): os do catálogo (componentes.xml); muda o atrito
## (Override do material do chão) e a roda (TYRE_<pneu>_<tamanho>, car.gd).
## Aro (Alloy): a textura ALLOY da roda (IG_WHEEL_HEAVYCLASS_0N; ATV
## IG_WHEEL_Douglas_Alloy_0N e ITP; carro_rodas_visual).
## Para-choque (Bumper): só visual (mIsPhysical="false"), o modelo
## FrontBumper no ponto BUMPER do carro (carro_modelo._load_acessorios);
## de fábrica NOT_INSTALLED; o RallyCompMap (Storm, Chimera) não tem.
## Barra de luz (Lighting): igual, LIGHTING no ponto LIGHTRIG (teto); o
## catálogo tem as 8 em LARGE e SMALL e o carro só vê as do tamanho dele
## (vehicles.xml LightRigCategory, pecas.json "luzes"). ATV: para-choque,
## barra de luz (3, sem tamanho) e nerf bar (Nerfbar; na DefaultConfig é
## "NerfBar") no ponto Body; o escape (Exhaust) troca o modelo junto
## (carro_modelo._caminho_peca_corpo). Chassi (Chassis, NOSSO, chassi_escolha):
## os 8 CHASSIS_ATV do catálogo (o jogo não deixa trocar; carro_dados._aplicar_chassi).
## Moto: barra de luz (LIGHTRIG_MX, no guidão), protetor de mão (HandGuard,
## no guidão) e de cárter (SkidPlate, no corpo), da loja do jogo, só visuais.
## Shocks, GearRatios, BrakeBalanceController e GearboxType ficam pro Tune &
## Setup. NOSSO: a tela e salvar em user://oficina.json (chave
## "pecas" -> carro -> {slot: peça}); só o carro do jogador.

const UPGRADES := "res://data/upgrades.xml"
const VEICULOS := "res://data/vehicles.xml"
static var SALVAS := OS.get_environment("OFICINA_ARQ") if OS.has_environment("OFICINA_ARQ") else "user://oficina.json"   # OFICINA_ARQ: o rodar_tudo usa um só dos testes
const COMPONENTES := "res://data/componentes.xml"   # catálogo de peças do jogo (xml 14882)
const Terrain := preload("res://pista/terrain.gd")
const SLOTS := ["EngineInternals", "EngineManagement", "EngineHeader", "Exhaust", "IntakeKit",
	"GearboxLevel", "Clutch", "Brake", "Suspension", "BodyMass", "Tire", "Alloy", "Bumper", "Lighting", "Nerfbar",
	"HandGuard", "SkidPlate", "Chassis"]
# Tune & Setup do jogo (TUNE_AND_SETUP: GEARBOX, SHOCKS, GEAR RATIOS, FINAL DRIVE;
# o balanço de freio não aparece no menu de buggy/truck, fica o 0.5 do perfil)
## FinalDriveRatio: só o ATV tem (a final dele é peça: TunedSX 1 ... TunedGP 0);
## com a melhoria atv_marchas a linha some e fica a final contínua
const AJUSTE_SLOTS := ["GearboxType", "Shocks", "FinalDriveRatio"]
const AJUSTE_NOMES := {"GearboxType": "Câmbio", "Shocks": "Amortecedor", "FinalDriveRatio": "Final"}
const PASSO_AJUSTE := 0.05       # NOSSO: passo das marchas e da final (0..1)
const NOMES := {"EngineInternals": "Motor (interno)", "EngineManagement": "Injeção",
	"EngineHeader": "Coletor", "Exhaust": "Escape", "IntakeKit": "Admissão",
	"GearboxLevel": "Câmbio", "Clutch": "Embreagem", "Brake": "Freio",
	"Suspension": "Suspensão", "BodyMass": "Peso", "Tire": "Pneu", "Alloy": "Aro",
	"Bumper": "Para-choque", "Lighting": "Barra de luz", "Nerfbar": "Nerf bar", "HandGuard": "Protetor de mão",
	"SkidPlate": "Protetor de cárter", "Chassis": "Chassi (nosso)"}
const VISUAIS := ["Alloy", "Bumper", "Lighting", "Nerfbar", "HandGuard", "SkidPlate", "Chassis"]   # só aparência: o "Tudo no máximo" não mexe
# slots do catálogo (componentes.xml) que não estão no upgrades.xml
const CATALOGO := ["Tire", "Alloy", "Bumper", "Lighting", "Nerfbar", "HandGuard", "SkidPlate", "Chassis"]
# protetor de cárter da moto: o acabamento de cada um (textura do modelo)
const CARTER := {"SKIDPLATE_01": "inox", "SKIDPLATE_02": "arco-íris", "SKIDPLATE_03": "carbono"}


## {slot: [peça, ...]} da classe, na ordem do XML; e {peça: {efeito: valor}}
static func opcoes(classe: String) -> Dictionary:
	var out := {"slots": {}, "efeitos": {}}
	var x := XMLParser.new()
	if x.open(UPGRADES) != OK:
		return out
	var dentro := false
	var slot := ""
	var comp := ""
	while x.read() == OK:
		var t := x.get_node_type()
		if t == XMLParser.NODE_ELEMENT:
			var n := x.get_node_name()
			if n == classe:
				dentro = true
			elif dentro and n == "Effect" and comp != "":
				out.efeitos[comp][x.get_named_attribute_value_safe("Type")] = x.get_named_attribute_value_safe("Value")
			elif dentro and n.begins_with(slot + "_") and slot != "":
				comp = n
				out.slots[slot].append(n)
				out.efeitos[n] = {}
			elif dentro and not x.is_empty():
				slot = n
				comp = ""
				out.slots[slot] = []
		elif t == XMLParser.NODE_ELEMENT_END and x.get_node_name() == classe:
			break
	_pneus(classe, out)
	return out


## pneus da classe (catálogo, slot Tire, na ordem do jogo) e o atrito de cada
## um na terra comum da pista (o materials.xml dela, Material_1: Override FRICTION
## TYRE <pneu> <valor>; é o que a física usa, terrain.atrito); aros (Alloy) e
## para-choques (Bumper) do catálogo, sem efeito
static func _pneus(classe: String, out: Dictionary) -> void:
	var x := XMLParser.new()
	if x.open(COMPONENTES) != OK:
		return
	var atrito := {}
	var m := XMLParser.new()
	if m.open(Terrain.dado("materials.xml")) == OK:
		while m.read() == OK:
			if m.get_node_type() == XMLParser.NODE_ELEMENT and m.get_node_name() == "Overrides":
				for i in m.get_attribute_count():
					var v := m.get_attribute_value(i).split(" ")
					if v.size() == 4 and v[0] == "FRICTION":
						atrito[v[2]] = v[3]
				break                       # o 1º material é a terra comum (COMMON_1)
	var dentro := false
	var no_tire := false
	var slot := ""
	var lista: Array = []
	while x.read() == OK:
		var t := x.get_node_type()
		if t == XMLParser.NODE_ELEMENT:
			var n := x.get_node_name()
			if n == classe:
				dentro = true
			elif dentro and n in CATALOGO:
				no_tire = n == "Tire"
				slot = n
				lista = []
				out.slots[n] = lista
			elif slot != "" and n == "Component":
				var c := x.get_named_attribute_value_safe("mComponentName")
				lista.append(c)
				out.efeitos[c] = {"atrito na terra": atrito.get(c, "?")} if no_tire else {}
		elif t == XMLParser.NODE_ELEMENT_END:
			var n := x.get_node_name()
			if n in CATALOGO:
				slot = ""
			elif n == classe and dentro:
				break
	# NOSSO: o aro 8 (IG_WHEEL_HEAVYCLASS_08) está pronto no archive e o
	# catálogo não lista: entra como extra no fim (gerar_buggies copia). Só
	# buggy e truck (o ATV não tem HEAVYCLASS)
	if classe in ["Buggy", "Truck"] and out.slots.has("Alloy") and not out.slots.Alloy.has("WHEEL_08"):
		out.slots.Alloy.append("WHEEL_08")
		out.efeitos["WHEEL_08"] = {}


## DefaultConfig do veículo (Name do vehicles.xml) e a classe dele
static func fabrica(veh: String) -> Dictionary:
	var x := XMLParser.new()
	var out := {"classe": "Buggy", "config": {}}
	if x.open(VEICULOS) != OK:
		return out
	var dentro := false
	while x.read() == OK:
		if x.get_node_type() != XMLParser.NODE_ELEMENT:
			continue
		var n := x.get_node_name()
		if n == "Vehicle":
			if dentro:
				break
			dentro = x.get_named_attribute_value_safe("Name") == veh
			if dentro:
				out.classe = x.get_named_attribute_value_safe("Class")
		elif dentro and n == "DefaultConfig":
			for i in x.get_attribute_count():
				out.config[x.get_attribute_name(i)] = x.get_attribute_value(i)
	if out.config.has("NerfBar"):          # ATV: o catálogo chama o slot de Nerfbar
		out.config["Nerfbar"] = out.config.NerfBar
	return out


## nível do câmbio (GearboxLevel) -> o que o Tune & Setup deixa mexer (0x3ec5d0):
## Level2 só a final, Level3/Prototype as marchas e a final, Level0/1 nada
static func ajuste_libera(gearbox_level: String) -> Dictionary:
	var n := gearbox_level.get_slice("_", 1)
	return {"final": n in ["Level2", "Level3", "Prototype"], "marchas": n in ["Level3", "Prototype"]}


## "EngineInternals_Level3" -> "Nível 3"; pneu "MUD_PREMIUM" -> "Lama Premium";
## aro "WHEEL_03" -> "Aro 3"; "BUMPER_03_HEAVYCLASS_LARGE" -> "Para-choque 3"
static func rotulo(peca: String) -> String:
	if peca == "NOT_INSTALLED":
		return "Nenhum"
	# final do ATV (efeito FinalDriveRatio: 1 = a mais curta, 0 = a mais longa;
	# o Matheus estava na longa = 0, RAM)
	if peca.begins_with("FinalDriveRatio_"):
		return {"TunedSX": "Curta+", "SX": "Curta", "Standard": "Média", "GP": "Longa", "TunedGP": "Longa+"}.get(peca.get_slice("_", 1), peca)
	# ATV: o jogo mostra Bumper 01..08 (ACMOD 1..4, DGMOD 5..8), Lightrig e NERFBAR
	if peca.begins_with("BUMPER_ATV_"):
		return "Para-choque %d" % (peca.get_slice("_", 3).to_int() + (4 if peca.contains("DGMOD") else 0))
	if peca.begins_with("LIGHTRIG_ATV_") or peca.begins_with("LIGHTRIG_MX_"):
		return "Barra %d" % peca.get_slice("_", 2).to_int()
	if peca.begins_with("HANDGUARD_"):
		return "Protetor %d" % peca.get_slice("_", 1).to_int()
	if peca.begins_with("SKIDPLATE_"):
		return "Protetor %d (%s)" % [peca.get_slice("_", 1).to_int(), CARTER.get(peca, "")]
	if peca.begins_with("CHASSIS_ATV_"):
		return "Chassi %d" % peca.get_slice("_", 2).to_int()
	if peca.begins_with("NERFBAR_"):
		return "Nerf bar %d" % peca.get_slice("_", peca.get_slice_count("_") - 1).to_int()
	if peca.begins_with("BUMPER_"):
		return "Para-choque %d" % peca.get_slice("_", 1).to_int()
	if peca.begins_with("LIGHTRIG_"):
		return "Barra %d (%s)" % [peca.get_slice("_", 1).to_int(), "grande" if peca.ends_with("LARGE") else "pequena"]
	if peca.begins_with("WHEEL_") and peca.substr(6).is_valid_int():
		return "Aro %d%s" % [peca.substr(6).to_int(), " (extra)" if peca == "WHEEL_08" else ""]
	if peca.begins_with("WHEEL_"):         # ATV: o nome da peça (WHEEL_ITP_Delta_Chrome = ITP Delta Chrome)
		return peca.substr(6).replace("_", " ")
	if not peca.contains("_Level") and not peca.contains("_Prototype") and peca.to_upper() == peca:
		var tipo := {"DIRT": "Terra", "MUD": "Lama", "SAND": "Areia", "SNOW": "Neve", "GENERAL": "Uso geral"}
		var p := peca.split("_")
		return "%s %s" % [tipo.get(p[0], p[0]), {"BUDGET": "Budget", "PREMIUM": "Premium", "PROTOTYPE": "Protótipo"}.get(p[-1], p[-1])]
	var s := peca.get_slice("_", 1)
	var aj := {"Auto": "Automático", "Manual": "Manual", "Soft": "Mole (Soft)", "Medium": "Médio (Medium)", "Hard": "Duro (Hard)"}
	if aj.has(s):
		return aj[s]
	if s.begins_with("Level"):
		return "Nível " + s.substr(5)
	return {"Prototype": "Protótipo"}.get(s, s)


static func salvas(chave: String) -> Dictionary:
	var j = JSON.parse_string(FileAccess.get_file_as_string(SALVAS)) if FileAccess.file_exists(SALVAS) else null
	if typeof(j) == TYPE_DICTIONARY and typeof(j.get("pecas")) == TYPE_DICTIONARY \
			and typeof(j.pecas.get(chave)) == TYPE_DICTIONARY:
		return j.pecas[chave]
	return {}


static func salvar(chave: String, esc: Dictionary) -> void:
	var j = JSON.parse_string(FileAccess.get_file_as_string(SALVAS)) if FileAccess.file_exists(SALVAS) else null
	if typeof(j) != TYPE_DICTIONARY:
		j = {}
	if typeof(j.get("pecas")) != TYPE_DICTIONARY:
		j["pecas"] = {}
	if esc.is_empty():
		j.pecas.erase(chave)
	else:
		j.pecas[chave] = esc
	var f := FileAccess.open(SALVAS, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(j, "\t"))
