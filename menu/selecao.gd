extends PanelContainer
## Menu de veículos do Tab (NOSSO: a tela é nossa até ter a do jogo). Uma aba
## por classe (Buggies, Trucks, ATVs, Motos), com 13 no máximo: a lista
## única de 48 passava da tela e os de baixo não davam pra escolher (o
## Matheus, dez/2026). Na aba, a ordem da lista do jogo (pelo id), as
## variações logo depois e os bônus no fim da classe deles.
## Setas (ou o direcional) pros lados trocam a aba, pra cima e pra baixo
## escolhem, Enter (ou clique) monta; Tab ou Esc fecha (main.gd).

signal escolheu(i: int)          # índice em main.frota_jogo()

const CLASSES := [["BUGGY", "Buggies"], ["TRUCK", "Trucks"], ["ATV", "ATVs"], ["BIKE", "Motos"]]

var lista: ItemList
var abas: Array[Button] = []
var aba := 0
var por_aba := []                # por aba: [índice em frota_jogo(), ...] na ordem da lista
var _frota: Array = []


func montar(frota: Array) -> void:
	_frota = frota
	name = "MenuVeiculos"
	visible = false
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -330
	offset_right = -16
	offset_top = 12
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.08, 0.09, 0.9)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	var topo := HBoxContainer.new()
	col.add_child(topo)
	var grupo := ButtonGroup.new()
	for k in CLASSES.size():
		var b := Button.new()
		b.text = CLASSES[k][1]
		b.toggle_mode = true
		b.button_group = grupo
		b.focus_mode = Control.FOCUS_NONE        # o foco fica na lista
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_mostrar.bind(k))
		topo.add_child(b)
		abas.append(b)
	lista = ItemList.new()
	lista.auto_height = true
	lista.add_theme_font_size_override("font_size", 18)
	lista.item_activated.connect(func(r: int): escolheu.emit(por_aba[aba][r]))
	lista.item_clicked.connect(func(r: int, _p, _b): escolheu.emit(por_aba[aba][r]))
	col.add_child(lista)
	var dica := Label.new()
	dica.text = "Setas: classe e veículo. Enter monta, Tab fecha"
	dica.add_theme_font_size_override("font_size", 13)
	dica.modulate = Color(1, 1, 1, 0.6)
	col.add_child(dica)
	for c in CLASSES:
		por_aba.append([])
	var ordem := range(frota.size())
	ordem.sort_custom(func(a, b): return [_bonus(frota[a]), String(frota[a].id), a] < [_bonus(frota[b]), String(frota[b].id), b])
	for i in ordem:
		var k := classe(frota[i])
		if k >= 0:
			por_aba[k].append(i)


## aba do veículo (pelo começo do id), -1 se não tem
static func classe(v: Dictionary) -> int:
	for k in CLASSES.size():
		if String(v.id).begins_with(CLASSES[k][0]):
			return k
	return -1


static func _bonus(v: Dictionary) -> int:
	return 1 if v.get("bonus", false) else 0


static func rotulo(v: Dictionary) -> String:
	if v.get("bonus", false):
		return "Bônus. %s" % v.name
	return "%d. %s" % [String(v.id).to_int(), v.name]


## abre na aba do veículo de agora, com ele marcado
func abrir(atual: int) -> void:
	visible = true
	var k := classe(_frota[atual]) if atual >= 0 and atual < _frota.size() else 0
	_mostrar(maxi(k, 0))
	var r: int = por_aba[aba].find(atual)
	if r >= 0:
		lista.select(r)
		lista.ensure_current_is_visible()
	lista.grab_focus()


func fechar() -> void:
	visible = false
	lista.release_focus()


func _mostrar(k: int) -> void:
	aba = k
	abas[k].button_pressed = true
	lista.clear()
	for i in por_aba[k]:
		lista.add_item(rotulo(_frota[i]))
	if lista.item_count > 0:
		lista.select(0)
	lista.grab_focus()


## esquerda e direita trocam a aba (a lista só usa cima e baixo); antes da
## interface, senão a ItemList come as setas
func _input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	var d := 0
	if event.is_action_pressed("ui_left"):
		d = -1
	elif event.is_action_pressed("ui_right"):
		d = 1
	if d != 0:
		_mostrar(posmod(aba + d, CLASSES.size()))
		get_viewport().set_input_as_handled()
