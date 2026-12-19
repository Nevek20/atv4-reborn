extends RefCounted
## Lê os XMLs de física do ATV Offroad Fury 4.
## O jogo carrega o XML base da classe (ex: Truck) e depois aplica por cima
## o XML do veículo, que só traz o que muda. Aqui é igual: base + override.
##
## Cada nó vira {"a": {atributos}, "k": {tag_filho: nó}}.

const Melhorias := preload("res://melhorias.gd")

var root := {"a": {}, "k": {}}
static var _k_buggy := PackedFloat32Array()


func load_files(paths: Array) -> void:
	for p in paths:
		root = _merge(root, _parse(p))


static func _parse(path: String) -> Dictionary:
	var top := {"a": {}, "k": {}}
	var p := XMLParser.new()
	if p.open(path) != OK:
		push_error("Não consegui abrir %s" % path)
		return top
	var stack: Array = [top]
	while p.read() == OK:
		var t := p.get_node_type()
		if t == XMLParser.NODE_ELEMENT:
			var n := {"a": {}, "k": {}}
			for i in p.get_attribute_count():
				n["a"][p.get_attribute_name(i)] = p.get_attribute_value(i)
			stack.back()["k"][p.get_node_name()] = n
			if not p.is_empty():
				stack.append(n)
		elif t == XMLParser.NODE_ELEMENT_END:
			stack.pop_back()
	return top["k"].get("Root", top)


static func _merge(base: Dictionary, over: Dictionary) -> Dictionary:
	for k in over["a"]:
		base["a"][k] = over["a"][k]
	for k in over["k"]:
		if base["k"].has(k):
			_merge(base["k"][k], over["k"][k])
		else:
			base["k"][k] = over["k"][k]
	return base


func node(path: String) -> Dictionary:
	var n := root
	for part in path.split("/", false):
		if not n["k"].has(part):
			return {}
		n = n["k"][part]
	return n


func has(path: String, attr: String) -> bool:
	var n := node(path)
	return not n.is_empty() and n["a"].has(attr)


func f(path: String, attr: String, def := 0.0) -> float:
	var n := node(path)
	if n.is_empty() or not n["a"].has(attr):
		return def
	var s: String = n["a"][attr]
	if s == "true":
		return 1.0
	if s == "false":
		return 0.0
	return s.to_float()


## valor "tunado": o jogo interpola entre _non_tuned e _fully_tuned
## conforme o nível da peça instalada (0 = de fábrica, 1 = no máximo)
func tuned(path: String, attr: String, t: float) -> float:
	var a := f(path, attr + "_non_tuned")
	var b := f(path, attr + "_fully_tuned", a)
	return lerpf(a, b, t)


## ATV (melhoria nossa "atv_marchas"): no atv_base.xml cada marcha tem
## _non_tuned = _fully_tuned (o ajuste não muda nada). Ganha a faixa do buggy:
## a mesma proporção fully / non do buggy_base.xml (1.78, 2.04, 2.05, 1.82,
## 1.43), com a de fábrica no meio (GearRatioTuning 0.5 = a relação do XML:
## física e rivais iguais de fábrica)
func marchas_atv() -> void:
	var r := node("Gearbox/Ratios")
	if r.is_empty():
		return
	var k := _proporcao_buggy()
	for g in range(1, 6):
		var a := f("Gearbox/Ratios", "Gear_%d_non_tuned" % g)
		var b := f("Gearbox/Ratios", "Gear_%d_fully_tuned" % g, a)
		if a <= 0.0 or absf(a - b) > 1e-4 or g > k.size():
			continue
		var kg := k[g - 1]
		r["a"]["Gear_%d_non_tuned" % g] = str(2.0 * a / (1.0 + kg))
		r["a"]["Gear_%d_fully_tuned" % g] = str(2.0 * a * kg / (1.0 + kg))


## ATV (atv_marchas): quanto do ajuste (0..1, centrado no 0.5 de fábrica) o
## câmbio libera. NOSSO (Matheus dez/2026: o Protótipo vem dos desafios de
## patrocinador, não da loja): de fábrica bloqueado, cada nível abre mais e o
## Protótipo abre a faixa toda
const FAIXA_ATV := {"Level0": 0.0, "Level1": 0.5, "Level2": 0.75, "Prototype": 1.0}


static func faixa_atv(gearbox_level: String) -> float:
	return float(FAIXA_ATV.get(gearbox_level.get_slice("_", 1), 0.0))


## fração do ajuste presa na faixa que o câmbio libera
static func prende_atv(v: float, faixa: float) -> float:
	return clampf(v, 0.5 - faixa * 0.5, 0.5 + faixa * 0.5)


static func _proporcao_buggy() -> PackedFloat32Array:
	if _k_buggy.is_empty():
		var b := _parse("res://data/vehicles/buggy_base.xml")
		var a: Dictionary = b.get("k", {}).get("Gearbox", {}).get("k", {}).get("Ratios", {}).get("a", {})
		for g in range(1, 6):
			var non := float(a.get("Gear_%d_non_tuned" % g, "0"))
			_k_buggy.append(float(a.get("Gear_%d_fully_tuned" % g, "0")) / non if non > 0.0 else 1.0)
	return _k_buggy


## curva do jogo: NumValues pontos igualmente espaçados de 0 até o máximo
func curve(path: String) -> Dictionary:
	var n := node(path)
	var c := {"v": PackedFloat32Array([0.0]), "max": 1.0, "scale": 1.0}
	if n.is_empty():
		return c
	var a: Dictionary = n["a"]
	var num := int(a.get("NumValues", "0"))
	var vals := PackedFloat32Array()
	for i in num:
		vals.append(String(a.get("Value%d" % i, "0")).to_float())
	if vals.is_empty():
		return c
	c["v"] = vals
	for k in ["RpmMax", "SpeedMax", "AccelerationMax", "SideslipMax", "VelocityMax", "Max"]:
		if a.has(k):
			c["max"] = String(a[k]).to_float()
			break
	for k in ["TorqueScale", "OrdinateScale", "ForceScale", "Scale", "AccelerationScale", "DampingScale"]:
		if a.has(k):
			c["scale"] = String(a[k]).to_float()
			break
	return c


static func sample(c: Dictionary, x: float) -> float:
	var v: PackedFloat32Array = c["v"]
	if v.size() == 1:
		return v[0]
	var pos := clampf(x / c["max"], 0.0, 1.0) * (v.size() - 1)
	var i := mini(int(pos), v.size() - 2)
	return lerpf(v[i], v[i + 1], pos - i)


## integral da curva de 0 até x (usada na mola progressiva)
static func integrate(c: Dictionary, x: float) -> float:
	var v: PackedFloat32Array = c["v"]
	var xmax: float = c["max"]
	if v.size() == 1:
		return v[0] * x
	var seg := xmax / (v.size() - 1)
	var total := 0.0
	var i := 0
	while i < v.size() - 1 and x > i * seg:
		var x0 := i * seg
		var x1 := minf(x, (i + 1) * seg)
		var y0 := v[i]
		var y1 := lerpf(v[i], v[i + 1], (x1 - x0) / seg)
		total += (y0 + y1) * 0.5 * (x1 - x0)
		i += 1
	if x > xmax:
		total += v[v.size() - 1] * (x - xmax)
	return total


## "trio de atrito" do jogo: valor pra atrito máximo, mínimo e especial.
## Igual à função 0x21d8b0 do executável.
func ftriple(path: String, stem: String) -> Dictionary:
	return {"max": f(path, "Maximum_friction_" + stem), "min": f(path, "Minimum_friction_" + stem),
		"sp": f(path, "Special_friction_" + stem, f(path, "Maximum_friction_" + stem)),
		"lmax": f(path, "Maximum_friction", 1.0), "lmin": f(path, "Minimum_friction", 0.1)}


static func triple(t: Dictionary, mu: float) -> float:
	if mu <= t.lmin:
		return t.min
	if mu > 1.0:
		return t.sp
	if mu >= t.lmax:
		return t.max
	return t.min + (mu - t.lmin) / (t.lmax - t.lmin) * (t.max - t.min)


## trio de curvas (x velocidade). Igual à função 0x21d938 do executável.
func fcurves(path: String, stem := "acceleration_vs_speed") -> Dictionary:
	var n := node(path)
	var a: Dictionary = n["a"] if not n.is_empty() else {}
	return {"max": curve(path + "/Maximum_friction_" + stem),
		"min": curve(path + "/Minimum_friction_" + stem),
		"sp": curve(path + "/Special_friction_" + stem),
		"lmax": String(a.get("Maximum_friction", "1")).to_float(),
		"lmin": String(a.get("Minimum_friction", "0.1")).to_float()}


static func fcurve_eval(c: Dictionary, mu: float, x: float) -> float:
	if mu <= c.lmin:
		return sample(c.min, x)
	if mu > 1.0:
		return sample(c.sp, x)
	if mu >= c.lmax:
		return sample(c.max, x)
	var lo := sample(c.min, x)
	return lo + (mu - c.lmin) / (c.lmax - c.lmin) * (sample(c.max, x) - lo)


## Peças de fábrica do veículo -> quanto cada grupo de valores anda de
## _non_tuned até _fully_tuned (0..1). Lê a DefaultConfig do veículo
## (vehicles.xml, 14887) e os efeitos de cada peça (upgrades.xml, 14889).
## Conferido no save state do Renegade: torque 1.7626 = 0.81, massa e
## embreagem no fully_tuned, final 1.1636 = 0.61. Relação final como o
## 0x21d2c8: GearboxLevel_Level0/1 dão FinalDriveRatio 0.45/0.53 e
## Level2/3/Prototype dão CustomFinalDriveRatio (= GearRatioTuning
## FinalDrive). RAM: Inferno, Bulldog, Phantom e Buccaneer de fábrica (Level0)
## 0.45; Renegade, Storm e Goliath 0.61.
## troca = peças compradas {slot: peça} por cima da DefaultConfig (carro/dados/pecas.gd)
## e o Tune & Setup em troca.GearRatioTuning {Gear1..Gear5, FinalDrive: 0..1}
## livre_atv (melhoria nossa "atv_marchas"): no ATV a final custom do perfil
## (Tune & Setup) entra no lugar da peça FinalDriveRatio
static func factory_tuning(veh_xml: String, upg_xml: String, veh_name: String, troca := {}, livre_atv := Melhorias.ligada("atv_marchas")) -> Dictionary:
	var cfg := {}
	var gears := {}
	var final_perfil := -1.0
	var bias := 0.5
	var cls := "Buggy"
	var x := XMLParser.new()
	if x.open(veh_xml) == OK:
		var inside := false
		while x.read() == OK:
			if x.get_node_type() == XMLParser.NODE_ELEMENT:
				var n := x.get_node_name()
				if n == "Vehicle":
					inside = x.get_named_attribute_value_safe("Name") == veh_name
					if inside:
						cls = x.get_named_attribute_value_safe("Class")
				elif inside and n == "DefaultConfig":
					for i in x.get_attribute_count():
						cfg[x.get_attribute_name(i)] = x.get_attribute_value(i)
				elif inside and n == "CustomTunings":
					bias = x.get_named_attribute_value_safe("FrontBrakeBias").to_float()
				elif inside and n == "GearRatioTuning":
					for i in x.get_attribute_count():
						gears[x.get_attribute_name(i)] = x.get_attribute_value(i).to_float()
			elif x.get_node_type() == XMLParser.NODE_ELEMENT_END and x.get_node_name() == "Vehicle":
				if inside:
					break
	for slot in troca:
		if troca[slot] is Dictionary:
			if slot == "GearRatioTuning":       # Tune & Setup: marchas e final custom (perfil)
				for k in troca[slot]:
					if k == "FrontBrakeBias":     # aba BRAKES (0x20aac8 grava no perfil +0x20)
						bias = float(troca[slot][k])
					else:
						gears[k] = float(troca[slot][k])
				final_perfil = float(troca[slot].get("FinalDrive", -1.0))
		else:
			cfg[slot] = troca[slot]
	# efeitos por peça, só da classe do veículo
	var fx := {}
	if x.open(upg_xml) == OK:
		var in_cls := false
		var comp := ""
		while x.read() == OK:
			var t := x.get_node_type()
			if t == XMLParser.NODE_ELEMENT:
				var n := x.get_node_name()
				if n == cls:
					in_cls = true
				elif in_cls and n == "Effect" and comp != "":
					fx[comp][x.get_named_attribute_value_safe("Type")] = x.get_named_attribute_value_safe("Value").to_float()
				elif in_cls and not x.is_empty():
					comp = n
					fx[comp] = {}
			elif t == XMLParser.NODE_ELEMENT_END and x.get_node_name() == cls:
				in_cls = false
	var sum := func(effect: String) -> float:
		var s := 0.0
		for slot in cfg:
			var c: String = cfg[slot]
			if fx.has(c) and fx[c].has(effect):
				s += fx[c][effect]
		return s
	var pick := func(effect: String, def: float) -> float:
		for slot in cfg:
			var c: String = cfg[slot]
			if fx.has(c) and fx[c].has(effect):
				return fx[c][effect]
		return def
	var tem := func(effect: String) -> bool:
		for slot in cfg:
			var c: String = cfg[slot]
			if fx.has(c) and fx[c].has(effect):
				return true
		return false
	var livre := cls == "ATV" and livre_atv
	var faixa := faixa_atv(String(cfg.get("GearboxLevel", ""))) if livre else 1.0
	var g := []
	for i in range(1, 6):
		var v: float = gears.get("Gear%d" % i, 0.5)
		g.append(prende_atv(v, faixa) if livre else v)
	var final: float = gears.get("FinalDrive", 0.5)
	var final_custom := float(gears.get("FinalDrive", 0.5))
	if not tem.call("CustomFinalDriveRatio") and tem.call("FinalDriveRatio"):
		final = clampf(sum.call("FinalDriveRatio"), 0.0, 1.0)
		# ATV com a melhoria: a final é contínua (aba Ajuste) na faixa que o
		# câmbio libera; sem ajuste no perfil (ou câmbio de fábrica) fica a
		# da peça (Standard 0.5 de fábrica)
		if livre:
			if final_perfil >= 0.0 and faixa > 0.0:
				final = prende_atv(final_perfil, faixa)
			final_custom = final
	return {
		"engine": sum.call("EngineDriveTorque"),
		"brake": pick.call("BrakeDeceleration", 0.0),
		"susp": pick.call("FrontSuspMaxCompression", 1.0),
		"understeer": pick.call("UndersteerCoefficient", 0.0),
		"final": final,
		"shift": pick.call("AutoGearChangeTime", 0.0),
		"mass": pick.call("Mass", 0.0),
		"spring": pick.call("FrontSuspSpringRate", 0.5),
		"damping": pick.call("FrontSuspDamping", 0.91),
		"gears": g,
		"final_custom": final_custom,   # a do perfil (Tune & Setup); ATV livre: a que vale
		"classe": cls,
		"front_bias": bias,
		"config": cfg,
	}
