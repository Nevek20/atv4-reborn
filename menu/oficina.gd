extends PanelContainer
## Oficina (O; provisório até ter a Garagem: Veículo -> Pintura e Logos,
## Piloto -> Gear e Paint Shop).
## Do jogo: as 3 cores (base, primária, secundária), as 128 da paleta dele
## (16 x 8, carro/visual/pintura.gd), os logos por lugar (áreas do carro, 1º, 2º...,
## logo da folha ou nenhum) e voltar pro de fábrica. A tela é NOSSA. Trocou,
## pinta na hora (car.pintar) e salva por carro (user://oficina.json).

const P := preload("res://carro/visual/pintura.gd")
const NOMES := {"base": "Base", "primary": "Primária", "secondary": "Secundária"}
const AREAS := {"Hood": "Capô", "Side": "Lateral", "Roof": "Teto", "Rear Wing": "Asa",
	"RearWing": "Asa", "Rearwing": "Asa", "FrontWing": "Asa da frente", "Wing": "Asa",
	"Nose": "Bico", "Spoiler": "Aerofólio", "Pillar": "Coluna", "Rearwindow": "Vidro de trás",
	"Windscreen": "Para-brisa", "Intake": "Entrada de ar", "Intakes": "Entradas de ar",
	"Front": "Frente", "Rear": "Traseira", "Back": "Traseira"}
const LADO := 26                  # px de cada quadrinho da paleta
const PP := preload("res://carro/piloto/piloto_pintura.gd")
const Melhorias := preload("res://melhorias.gd")
const VD := preload("res://carro/dados/vehicle_data.gd")
const PECAS := {"roupa": "Roupa", "capacete": "Capacete", "oculos": "Óculos", "luva": "Luva", "bota": "Bota"}
const CORES_PILOTO := {"base": "Base", "primary": "Primária", "secondary": "Secundária", "text": "Texto"}

var main
var camada := "base"
var paleta: Array[Color] = []
var _abas := {}                   # camada -> Button
var _quadros: Array[Button] = []
var _amostra: ColorRect
var _linha_resg: HBoxContainer       # pintura resgatada (só nos carros que têm)
var _nome_resg: Label
var _aviso: Label
var _pag_pintura: VBoxContainer
var _pag_logos: VBoxContainer
var _lista_logos: VBoxContainer
var _nomes_lugar := {}            # chave do lugar -> Label com o logo escolhido
var _pag_piloto: VBoxContainer
var _pp = null                     # carro/piloto/piloto_pintura.gd (as camadas)
var _nomes_peca := {}              # peça -> Label com o modelo
var _linha_roupa: HBoxContainer    # roupa pronta do piloto (a Fury do modo história)
var _nome_roupa: Label
var camada_piloto := "base"
var _abas_piloto := {}
var _quadros_piloto: Array[Button] = []
var _amostra_piloto: ColorRect
var _pag_upgrade: VBoxContainer
var _pag_ajuste: VBoxContainer
var _lista_aj: VBoxContainer
var _info_aj: Label
var _aj_dados = null               # VehicleData do carro (relação de cada marcha)
var _aj_fab := {}                  # factory_tuning sem troca (marchas e final do perfil)
var _lista_upg: VBoxContainer
var _resumo_upg: Label
var _upg := {}                     # opções da classe (carro/dados/pecas.gd opcoes)
var _upg_fab := {}                 # DefaultConfig do carro
var _upg_esc := {}                 # escolha ainda não aplicada {slot: peça}
var _upg_veh := ""
var _upg_chave := ""


func _init(m) -> void:
	main = m
	name = "Oficina"
	visible = false
	position = Vector2(16, 60)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.08, 0.09, 0.9)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(12)
	add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	# Pintura | Logos
	var topo := HBoxContainer.new()
	col.add_child(topo)
	var g_pag := ButtonGroup.new()
	for par in [["Pintura", true], ["Logos", false], ["Piloto", false], ["Upgrade", false], ["Ajuste", false]]:
		var b := Button.new()
		b.text = par[0]
		b.toggle_mode = true
		b.button_group = g_pag
		b.button_pressed = par[1]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(_pagina.bind(par[0]))
		topo.add_child(b)
	_pag_pintura = VBoxContainer.new()
	_pag_pintura.add_theme_constant_override("separation", 10)
	col.add_child(_pag_pintura)
	_pag_logos = VBoxContainer.new()
	_pag_logos.add_theme_constant_override("separation", 6)
	_pag_logos.visible = false
	col.add_child(_pag_logos)
	_pag_piloto = VBoxContainer.new()
	_pag_piloto.add_theme_constant_override("separation", 8)
	_pag_piloto.visible = false
	col.add_child(_pag_piloto)
	_pag_upgrade = VBoxContainer.new()
	_pag_upgrade.add_theme_constant_override("separation", 6)
	_pag_upgrade.visible = false
	col.add_child(_pag_upgrade)
	_pag_ajuste = VBoxContainer.new()
	_pag_ajuste.add_theme_constant_override("separation", 6)
	_pag_ajuste.visible = false
	col.add_child(_pag_ajuste)
	_montar_pintura()
	_montar_logos()
	_montar_piloto()
	_montar_upgrade()
	_montar_ajuste()
	_aviso = Label.new()
	_aviso.add_theme_color_override("font_color", Color(1, 0.75, 0.3))
	_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD
	_aviso.custom_minimum_size.x = 16 * (LADO + 2)
	col.add_child(_aviso)


func _montar_pintura() -> void:
	# pintura resgatada (tools/pinturas_resgatadas.py): pronta do jogo, que
	# ele não usa; no lugar da montada pelas camadas
	_linha_resg = HBoxContainer.new()
	_pag_pintura.add_child(_linha_resg)
	var lr := Label.new()
	lr.text = "Pintura"
	lr.custom_minimum_size.x = 90
	_linha_resg.add_child(lr)
	for d in [-1, 0, 1]:
		if d == 0:
			_nome_resg = Label.new()
			_nome_resg.custom_minimum_size.x = 220
			_nome_resg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_linha_resg.add_child(_nome_resg)
			continue
		var b := Button.new()
		b.text = "◀" if d < 0 else "▶"
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_passo_resgatada.bind(d))
		_linha_resg.add_child(b)
	var abas := HBoxContainer.new()
	_pag_pintura.add_child(abas)
	var grupo := ButtonGroup.new()
	for k in P.CORES:
		var b := Button.new()
		b.text = NOMES[k]
		b.toggle_mode = true
		b.button_group = grupo
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_aba.bind(k))
		abas.add_child(b)
		_abas[k] = b
	var padrao := Button.new()
	padrao.text = "De fábrica"
	padrao.focus_mode = Control.FOCUS_NONE
	padrao.pressed.connect(_padrao_cores)
	abas.add_child(padrao)
	var linha := HBoxContainer.new()
	_pag_pintura.add_child(linha)
	var l := Label.new()
	l.text = "Cor escolhida"
	linha.add_child(l)
	_amostra = ColorRect.new()
	_amostra.custom_minimum_size = Vector2(60, 22)
	linha.add_child(_amostra)
	var grade := GridContainer.new()
	grade.columns = 16
	grade.add_theme_constant_override("h_separation", 2)
	grade.add_theme_constant_override("v_separation", 2)
	_pag_pintura.add_child(grade)
	paleta = P.paleta()
	for i in paleta.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(LADO, LADO)
		b.focus_mode = Control.FOCUS_NONE
		for estado in ["normal", "hover", "pressed"]:
			var s := StyleBoxFlat.new()
			s.bg_color = paleta[i]
			if estado != "normal":
				s.set_border_width_all(2)
				s.border_color = Color.WHITE
			b.add_theme_stylebox_override(estado, s)
		b.pressed.connect(_escolher.bind(i))
		grade.add_child(b)
		_quadros.append(b)


func _montar_logos() -> void:
	var botoes := HBoxContainer.new()
	_pag_logos.add_child(botoes)
	for par in [["Nenhum em todos", _sem_logos], ["De fábrica", _padrao_logos]]:
		var b := Button.new()
		b.text = par[0]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(par[1])
		botoes.add_child(b)
	var rolar := ScrollContainer.new()
	rolar.custom_minimum_size = Vector2(16 * (LADO + 2), 340)
	rolar.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_pag_logos.add_child(rolar)
	_lista_logos = VBoxContainer.new()
	_lista_logos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolar.add_child(_lista_logos)


func abrir() -> void:
	visible = not visible
	if not visible:
		return
	var car = main.car
	_aviso.text = ""
	if paleta.is_empty():
		_aviso.text = "Sem a paleta: rode o tools/gerar_pintura.py (docs/comandos.md)."
	elif not car.tem_camadas():
		_aviso.text = "Este carro não tem as camadas da pintura: rode o tools/gerar_pintura.py de novo."
	# camadas que o carro não tem (o XML sem a cor) ficam apagadas
	var tem: Dictionary = car._pintura.fabrica if car.get("_pintura") else {}
	for k in P.CORES:
		_abas[k].disabled = tem.get(k) == null
	if _abas[camada].disabled:
		camada = "base"
	_abas[camada].button_pressed = true
	_atualizar()
	_mostrar_resgatada()
	_refazer_logos()
	_mostrar_piloto()
	_abrir_upgrade()
	_abrir_ajuste()


func _pagina(nome: String) -> void:
	_pag_pintura.visible = nome == "Pintura"
	_pag_logos.visible = nome == "Logos"
	_pag_piloto.visible = nome == "Piloto"
	_pag_upgrade.visible = nome == "Upgrade"
	_pag_ajuste.visible = nome == "Ajuste"
	if nome == "Ajuste":
		_mostrar_ajuste()          # o câmbio escolhido no Upgrade libera o que ajustar


func _aba(k: String) -> void:
	camada = k
	_atualizar()


func _cor_atual() -> Color:
	var car = main.car
	var v = car.cores_pintura.get(camada)
	if v == null and car.get("_pintura"):
		v = car._pintura.fabrica.get(camada)
	return v if v is Color else Color.WHITE


func _atualizar() -> void:
	var c := _cor_atual()
	_amostra.color = c
	for i in _quadros.size():
		var s: StyleBoxFlat = _quadros[i].get_theme_stylebox("normal")
		var marcado := paleta[i] == c
		s.set_border_width_all(3 if marcado else 0)
		s.border_color = Color.WHITE


## pinta e salva (cores e logos juntos, no car.cores_pintura). Mexer em
## cor ou logo volta pra pintura montada (sai da resgatada)
func _aplicar(estado: Dictionary, manter_resgatada := false) -> void:
	var car = main.car
	if not manter_resgatada:
		estado.erase("resgatada")
	if car.pintar(estado):
		P.salvar(car.chave(), estado)
	_mostrar_resgatada()


## "" = a montada, depois as resgatadas do carro em ordem
func _resgatadas() -> Array:
	var n: Array = main.car.pinturas_resgatadas().keys()
	n.sort()
	return [""] + n


func _mostrar_resgatada() -> void:
	var lista := _resgatadas()
	_linha_resg.visible = lista.size() > 1
	var r := String(main.car.cores_pintura.get("resgatada", ""))
	# a Fury é a pintura do modo história (0x17cc90), não abandonada; bônus
	# travado até terminar o modo história quando ele existir (Pendente)
	var base := "Montada (cores e logos)" if main.car.tem_camadas() else "De fábrica (pronta)"
	_nome_resg.text = base if r == "" else "%s (%s)" % [r, "modo história" if r == "Fury" else "resgatada"]


func _passo_resgatada(d: int) -> void:
	var lista := _resgatadas()
	var r := String(main.car.cores_pintura.get("resgatada", ""))
	var i := posmod(maxi(lista.find(r), 0) + d, lista.size())
	var estado: Dictionary = main.car.cores_pintura.duplicate()
	if lista[i] == "":
		estado.erase("resgatada")
	else:
		estado["resgatada"] = lista[i]
	_aplicar(estado, true)


func _escolher(i: int) -> void:
	var estado: Dictionary = main.car.cores_pintura.duplicate()
	estado[camada] = paleta[i]
	_aplicar(estado)
	_atualizar()


func _padrao_cores() -> void:
	var estado := {}
	if main.car.cores_pintura.has("logos"):
		estado["logos"] = main.car.cores_pintura.logos
	_aplicar(estado)
	_atualizar()


## ---------------------------------------------------------------- logos
## uma linha por lugar: "1º  ◀ nome ▶  Nenhum", agrupado pela área
func _refazer_logos() -> void:
	for c in _lista_logos.get_children():
		c.queue_free()
	_nomes_lugar.clear()
	var p = main.car.get("_pintura")
	var lugares: Array = p.lugares() if p else []
	if lugares.is_empty():
		var l := Label.new()
		l.text = "Este carro não tem os lugares de logo (rode o tools/gerar_pintura.py de novo)."
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		_lista_logos.add_child(l)
		return
	var area_antes := ""
	for lg in lugares:
		if lg.area != area_antes:
			area_antes = lg.area
			var t := Label.new()
			t.text = AREAS.get(lg.area, lg.area)
			t.add_theme_font_size_override("font_size", 18)
			t.add_theme_color_override("font_color", Color(1, 0.8, 0.4))
			_lista_logos.add_child(t)
		var linha := HBoxContainer.new()
		_lista_logos.add_child(linha)
		var n := Label.new()
		n.text = "%dº" % int(lg.lugar)
		n.custom_minimum_size.x = 36
		linha.add_child(n)
		var menos := Button.new()
		menos.text = "◀"
		menos.focus_mode = Control.FOCUS_NONE
		menos.pressed.connect(_passo_logo.bind(lg.chave, -1))
		linha.add_child(menos)
		var nome := Label.new()
		nome.custom_minimum_size.x = 300
		nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nome.clip_text = true
		linha.add_child(nome)
		var mais := Button.new()
		mais.text = "▶"
		mais.focus_mode = Control.FOCUS_NONE
		mais.pressed.connect(_passo_logo.bind(lg.chave, 1))
		linha.add_child(mais)
		# nenhum direto (o No_Logo do jogo), sem dar a volta na lista
		var nenhum := Button.new()
		nenhum.text = "Nenhum"
		nenhum.focus_mode = Control.FOCUS_NONE
		nenhum.pressed.connect(_nenhum_logo.bind(lg.chave))
		linha.add_child(nenhum)
		_nomes_lugar[lg.chave] = nome
	_mostrar_logos()


func _logo_atual(chave: String) -> String:
	var escolhas = main.car.cores_pintura.get("logos", {})
	if escolhas is Dictionary and escolhas.has(chave):
		return String(escolhas[chave])
	return main.car._pintura.logo_padrao(chave)


func _mostrar_logos() -> void:
	for chave in _nomes_lugar:
		var nm := _logo_atual(chave)
		_nomes_lugar[chave].text = nm if nm != "" else "(nenhum)"


## anda na lista da folha (o "nenhum" fica antes do 1º)
func _passo_logo(chave: String, d: int) -> void:
	var p = main.car._pintura
	var opcoes: Array = [""] + p.nomes_logos(chave)
	var i := opcoes.find(_logo_atual(chave))
	i = posmod(i + d, opcoes.size())
	var estado: Dictionary = main.car.cores_pintura.duplicate(true)
	var escolhas: Dictionary = estado.get("logos", {}).duplicate()
	escolhas[chave] = opcoes[i]
	estado["logos"] = escolhas
	_aplicar(estado)
	_mostrar_logos()


func _nenhum_logo(chave: String) -> void:
	var estado: Dictionary = main.car.cores_pintura.duplicate(true)
	var escolhas: Dictionary = estado.get("logos", {}).duplicate()
	escolhas[chave] = ""
	estado["logos"] = escolhas
	_aplicar(estado)
	_mostrar_logos()


func _sem_logos() -> void:
	var estado: Dictionary = main.car.cores_pintura.duplicate(true)
	var escolhas := {}
	for lg in main.car._pintura.lugares():
		escolhas[lg.chave] = ""
	estado["logos"] = escolhas
	_aplicar(estado)
	_mostrar_logos()


func _padrao_logos() -> void:
	var estado: Dictionary = main.car.cores_pintura.duplicate(true)
	estado.erase("logos")
	_aplicar(estado)
	_mostrar_logos()


## ---------------------------------------------------------------- piloto
## Gear: um modelo por peça (roupa, capacete, óculos, luva, bota; 12 cada, do
## CLOTHING.xml); Paint Shop: base, primária, secundária e texto pro piloto
## todo, na paleta do jogo. "De fábrica" = as cores da roupa escolhida
## (DefaultColours), "Perfil padrão" = tudo de volta
## Change Rider do jogo (sexo, rosto, cabelo e número 00..99; nome ainda não).
## O número vai nas costas do piloto e nos quadros do número do carro
const PILOTO_EXTRA := {"sexo": "Sexo", "rosto": "Rosto", "cabelo": "Cabelo", "numero": "Número"}


func _montar_piloto() -> void:
	var t0 := Label.new()
	t0.text = "Piloto"
	t0.add_theme_color_override("font_color", Color(1, 0.8, 0.4))
	_pag_piloto.add_child(t0)
	# roupa pronta do jogo (tools/pinturas_resgatadas.py): a Fury do modo
	# história no lugar da montada (equipamento e cores)
	_linha_roupa = HBoxContainer.new()
	_pag_piloto.add_child(_linha_roupa)
	var lr := Label.new()
	lr.text = "Roupa"
	lr.custom_minimum_size.x = 90
	_linha_roupa.add_child(lr)
	for d in [-1, 0, 1]:
		if d == 0:
			_nome_roupa = Label.new()
			_nome_roupa.custom_minimum_size.x = 220
			_nome_roupa.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_linha_roupa.add_child(_nome_roupa)
			continue
		var b := Button.new()
		b.text = "◀" if d < 0 else "▶"
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_passo_roupa.bind(d))
		_linha_roupa.add_child(b)
	for k in PILOTO_EXTRA:
		var linha := HBoxContainer.new()
		_pag_piloto.add_child(linha)
		var l := Label.new()
		l.text = PILOTO_EXTRA[k]
		l.custom_minimum_size.x = 90
		linha.add_child(l)
		# número: ◀◀ ▶▶ pulam de 10 (NOSSO, o jogo digita)
		var passos := [[-10, "◀◀"], [-1, "◀"], [0, ""], [1, "▶"], [10, "▶▶"]] if k == "numero" \
			else [[-1, "◀"], [0, ""], [1, "▶"]]
		for ps in passos:
			if ps[0] == 0:
				var nome := Label.new()
				nome.custom_minimum_size.x = 120
				nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				linha.add_child(nome)
				_nomes_peca[k] = nome
				continue
			var b := Button.new()
			b.text = ps[1]
			b.focus_mode = Control.FOCUS_NONE
			b.pressed.connect(_passo_extra.bind(k, ps[0]))
			linha.add_child(b)
	var titulo := Label.new()
	titulo.text = "Equipamento"
	titulo.add_theme_color_override("font_color", Color(1, 0.8, 0.4))
	_pag_piloto.add_child(titulo)
	for k in PECAS:
		var linha := HBoxContainer.new()
		_pag_piloto.add_child(linha)
		var l := Label.new()
		l.text = PECAS[k]
		l.custom_minimum_size.x = 90
		linha.add_child(l)
		var menos := Button.new()
		menos.text = "◀"
		menos.focus_mode = Control.FOCUS_NONE
		menos.pressed.connect(_passo_peca.bind(k, -1))
		linha.add_child(menos)
		var nome := Label.new()
		nome.custom_minimum_size.x = 120
		nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		linha.add_child(nome)
		var mais := Button.new()
		mais.text = "▶"
		mais.focus_mode = Control.FOCUS_NONE
		mais.pressed.connect(_passo_peca.bind(k, 1))
		linha.add_child(mais)
		_nomes_peca[k] = nome
	var t2 := Label.new()
	t2.text = "Cores"
	t2.add_theme_color_override("font_color", Color(1, 0.8, 0.4))
	_pag_piloto.add_child(t2)
	var abas := HBoxContainer.new()
	_pag_piloto.add_child(abas)
	var grupo := ButtonGroup.new()
	for k in CORES_PILOTO:
		var b := Button.new()
		b.text = CORES_PILOTO[k]
		b.toggle_mode = true
		b.button_group = grupo
		b.button_pressed = k == "base"
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func(): camada_piloto = k; _mostrar_piloto())
		abas.add_child(b)
		_abas_piloto[k] = b
	var linha_cor := HBoxContainer.new()
	_pag_piloto.add_child(linha_cor)
	var lc := Label.new()
	lc.text = "Cor escolhida"
	linha_cor.add_child(lc)
	_amostra_piloto = ColorRect.new()
	_amostra_piloto.custom_minimum_size = Vector2(60, 22)
	linha_cor.add_child(_amostra_piloto)
	var grade := GridContainer.new()
	grade.columns = 16
	grade.add_theme_constant_override("h_separation", 2)
	grade.add_theme_constant_override("v_separation", 2)
	_pag_piloto.add_child(grade)
	for i in paleta.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(LADO, LADO)
		b.focus_mode = Control.FOCUS_NONE
		for estado in ["normal", "hover", "pressed"]:
			var st := StyleBoxFlat.new()
			st.bg_color = paleta[i]
			if estado != "normal":
				st.set_border_width_all(2)
				st.border_color = Color.WHITE
			b.add_theme_stylebox_override(estado, st)
		b.pressed.connect(_cor_piloto.bind(i))
		grade.add_child(b)
		_quadros_piloto.append(b)
	var botoes := HBoxContainer.new()
	_pag_piloto.add_child(botoes)
	for par in [["Cores de fábrica", _piloto_cores_fabrica], ["Perfil padrão", _piloto_padrao]]:
		var b := Button.new()
		b.text = par[0]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(par[1])
		botoes.add_child(b)


func _pp_ok() -> bool:
	if _pp == null:
		_pp = PP.carregar()
	return _pp != null


func _esc_piloto() -> Dictionary:
	return _pp.completo(main.car.piloto_escolhas) if _pp_ok() else {}


func _mostrar_piloto() -> void:
	if not _pp_ok():
		for k in _nomes_peca:
			_nomes_peca[k].text = "-"
		_aviso.text = "Sem as camadas do piloto: rode o tools/piloto.py (docs/comandos.md)."
		return
	if main.car.get("piloto") == null and _pag_piloto.visible:
		_aviso.text = "Este carro está sem o piloto (rode o tools/piloto.py)."
	var e := _esc_piloto()
	var rr := String(e.get("resgatada", ""))
	_linha_roupa.visible = not PP.resgatadas().is_empty()
	_nome_roupa.text = "Montada (equipamento e cores)" if rr == "" else "%s (%s)" % [rr, "modo história" if rr == "Fury" else "resgatada"]
	for k in _nomes_peca:
		if k == "sexo":
			_nomes_peca[k].text = "Feminino" if String(e.sexo) == "f" else "Masculino"
		elif k == "cabelo":
			var cab: Array = _pp.info.get("cabelos", [])
			var i := int(e.cabelo) - 1
			_nomes_peca[k].text = String(cab[i]).capitalize() if i >= 0 and i < cab.size() else str(e.cabelo)
		elif k == "rosto":
			_nomes_peca[k].text = "Rosto %d" % int(e.rosto)
		elif k == "numero":
			_nomes_peca[k].text = "%02d" % String(e.get("numero", "00")).to_int()
		else:
			_nomes_peca[k].text = "Modelo %d" % int(e[k])
	var v: Array = e.cores[camada_piloto]
	var c := Color8(int(v[0]), int(v[1]), int(v[2]))
	_amostra_piloto.color = c
	for i in _quadros_piloto.size():
		var st: StyleBoxFlat = _quadros_piloto[i].get_theme_stylebox("normal")
		st.set_border_width_all(3 if paleta[i] == c else 0)
		st.border_color = Color.WHITE


## mexer em equipamento, cor, rosto ou cabelo volta pra roupa montada (sai
## da pronta); sexo e número ficam (manter)
func _aplicar_piloto(esc: Dictionary, manter := false) -> void:
	if not manter:
		esc.erase("resgatada")
	if main.car.pintar_piloto(esc):
		PP.salvar(esc)
	_mostrar_piloto()


## "" = a montada, depois as roupas prontas em ordem
func _passo_roupa(d: int) -> void:
	var lista: Array = PP.resgatadas().keys()
	lista.sort()
	lista.push_front("")
	var esc: Dictionary = main.car.piloto_escolhas.duplicate(true)
	var i := posmod(maxi(lista.find(String(esc.get("resgatada", ""))), 0) + d, lista.size())
	if lista[i] == "":
		esc.erase("resgatada")
	else:
		esc["resgatada"] = lista[i]
	_aplicar_piloto(esc, true)


func _passo_peca(k: String, d: int) -> void:
	if not _pp_ok():
		return
	var esc: Dictionary = main.car.piloto_escolhas.duplicate(true)
	var n := maxi(_pp.quantos(k), 1)
	esc[k] = posmod(int(_esc_piloto()[k]) - 1 + d, n) + 1
	_aplicar_piloto(esc)


func _passo_extra(k: String, d: int) -> void:
	if not _pp_ok():
		return
	var esc: Dictionary = main.car.piloto_escolhas.duplicate(true)
	var e := _esc_piloto()
	if k == "sexo":
		esc["sexo"] = "m" if String(e.sexo) == "f" else "f"
	elif k == "numero":
		esc["numero"] = "%02d" % posmod(String(e.get("numero", "00")).to_int() + d, 100)
	else:
		var n := maxi((_pp.info.get("rostos", {}).get(String(e.sexo), []) as Array).size(), 1) if k == "rosto" \
			else maxi((_pp.info.get("cabelos", []) as Array).size(), 1)
		esc[k] = posmod(int(e[k]) - 1 + d, n) + 1
	_aplicar_piloto(esc, k in ["sexo", "numero"])


func _cor_piloto(i: int) -> void:
	if not _pp_ok():
		return
	var esc: Dictionary = main.car.piloto_escolhas.duplicate(true)
	var cores: Dictionary = esc.get("cores", {}).duplicate()
	cores[camada_piloto] = [paleta[i].r8, paleta[i].g8, paleta[i].b8]
	esc["cores"] = cores
	_aplicar_piloto(esc)


func _piloto_cores_fabrica() -> void:
	if not _pp_ok():
		return
	var esc: Dictionary = main.car.piloto_escolhas.duplicate(true)
	esc["cores"] = _pp.cores_da_roupa(int(_esc_piloto().roupa))
	_aplicar_piloto(esc)


func _piloto_padrao() -> void:
	_aplicar_piloto({})


func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode in [KEY_ESCAPE, KEY_O]:
		visible = false
		get_viewport().set_input_as_handled()


## ---------------------------------------------------------------- upgrade
## Garage > Vehicle > Upgrade do jogo: uma peça por slot (upgrades.xml da
## classe). Mexer nas setas só escolhe; "Aplicar" salva e monta o carro de
## novo no lugar (a física lê as peças no _ready). NOSSO: a tela
const PECAS_UPG := preload("res://carro/dados/pecas.gd")


func _montar_upgrade() -> void:
	var t := Label.new()
	t.text = "Peças (efeitos do upgrades.xml; Aplicar monta o carro de novo)"
	t.add_theme_color_override("font_color", Color(1, 0.8, 0.4))
	_pag_upgrade.add_child(t)
	_lista_upg = VBoxContainer.new()
	_lista_upg.add_theme_constant_override("separation", 4)
	_pag_upgrade.add_child(_lista_upg)
	_resumo_upg = Label.new()
	_resumo_upg.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
	_pag_upgrade.add_child(_resumo_upg)
	var botoes := HBoxContainer.new()
	_pag_upgrade.add_child(botoes)
	for par in [["De fábrica", _upg_fabrica], ["Tudo no máximo", _upg_maximo], ["Aplicar", _upg_aplicar]]:
		var b := Button.new()
		b.text = par[0]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(par[1])
		botoes.add_child(b)


func _abrir_upgrade() -> void:
	var car = main.car
	var veh: String = car.vehicle_id
	# reabrir no mesmo carro mantém a escolha que ainda não foi aplicada (no
	# jogo, ir trocando peça fazia outra voltar: aqui cada slot é só dele)
	var mesmo: bool = veh == _upg_veh and car.chave() == _upg_chave
	_upg_veh = veh
	_upg_chave = car.chave()
	var f: Dictionary = PECAS_UPG.fabrica(_upg_veh)
	_upg_fab = f.config
	_upg = PECAS_UPG.opcoes(f.classe)
	# barra de luz: só as do tamanho do carro (LightRigCategory, pecas.json "luzes")
	if _upg.slots.has("Lighting"):
		var lz: Dictionary = car.pecas.get("luzes", {})
		_upg.slots.Lighting = _upg.slots.Lighting.filter(func(p): return p == "NOT_INSTALLED" or lz.has(p))
	# aro: só os que o gerar_buggies copiou (pecas.json "aros"; pasta antiga
	# do ATV não tinha nenhum e escolher não mudava nada)
	if _upg.slots.has("Alloy"):
		var ar: Dictionary = car.pecas.get("aros", {})
		_upg.slots.Alloy = _upg.slots.Alloy.filter(func(p): return ar.has(p))
	# nerf bar (ATV): só os que o gerar_buggies converteu (pecas.json "nerfbars")
	if _upg.slots.has("Nerfbar"):
		var nb: Dictionary = car.pecas.get("nerfbars", {})
		_upg.slots.Nerfbar = _upg.slots.Nerfbar.filter(func(p): return nb.has(p))
	# moto: protetores de mão e de cárter que o gerar_buggies converteu
	for par in [["HandGuard", "protetores_mao"], ["SkidPlate", "protetores_carter"]]:
		if _upg.slots.has(par[0]):
			var pm: Dictionary = car.pecas.get(par[1], {})
			_upg.slots[par[0]] = (_upg.slots[par[0]] as Array).filter(func(p): return p == "NOT_INSTALLED" or pm.has(p))
	# chassi (ATV, NOSSO): os que o gerar_buggies converteu (pecas.json "chassis_atv")
	if _upg.slots.has("Chassis"):
		var ch: Dictionary = car.pecas.get("chassis_atv", {}) if car._tem("chassi_escolha") else {}
		_upg.slots.Chassis = _upg.slots.Chassis.filter(func(p): return ch.has(p))
	if not mesmo:
		_upg_esc = (car.pecas_escolhidas as Dictionary).duplicate()
	for c in _lista_upg.get_children():
		c.queue_free()
	for slot in PECAS_UPG.SLOTS:
		if not _upg.slots.has(slot) or not _upg_fab.has(slot) or (_upg.slots[slot] as Array).is_empty():
			continue
		if car.ACESSORIOS.has(slot) and not car.tem_acessorio(slot):
			continue                     # Storm e Chimera (RallyCompMap): sem para-choque e barra
		var linha := HBoxContainer.new()
		_lista_upg.add_child(linha)
		var l := Label.new()
		l.text = PECAS_UPG.NOMES.get(slot, slot)
		l.custom_minimum_size.x = 130
		linha.add_child(l)
		for d in [-1, 1]:
			var b := Button.new()
			b.text = "◀" if d < 0 else "▶"
			b.focus_mode = Control.FOCUS_NONE
			b.pressed.connect(_upg_passo.bind(slot, d))
			linha.add_child(b)
			if d < 0:
				var nome := Label.new()
				nome.name = "Nome"
				nome.custom_minimum_size.x = 170
				nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				linha.add_child(nome)
		var fx := Label.new()
		fx.name = "Efeito"
		fx.modulate = Color(1, 1, 1, 0.7)
		linha.add_child(fx)
		linha.set_meta("slot", slot)
	_mostrar_upgrade()


func _upg_peca(slot: String) -> String:
	return String(_upg_esc.get(slot, _upg_fab.get(slot, "")))


func _mostrar_upgrade() -> void:
	for linha in _lista_upg.get_children():
		if not linha.has_meta("slot"):
			continue
		var slot: String = linha.get_meta("slot")
		var p := _upg_peca(slot)
		var nome: Label = linha.get_node("Nome")
		nome.text = PECAS_UPG.rotulo(p) + ("  (fábrica)" if p == _upg_fab.get(slot) else "")
		var fx: Dictionary = _upg.efeitos.get(p, {})
		var txt: Array = []
		for k in fx:
			if k == "atrito na terra":
				txt.append("atrito na terra %s" % fx[k])
			elif String(fx[k]) != "" and k not in ["EngineFrictionTorque", "EngineInertia", "ClutchTorque",
					"RearSuspMaxCompression", "ManualGearChangeTime"]:
				txt.append("%s %s" % [k, fx[k]])
			elif String(fx[k]) == "":
				txt.append(k)
		if slot in ["Bumper", "Lighting", "Nerfbar", "HandGuard", "SkidPlate"] and p != "NOT_INSTALLED":
			txt.append("só visual (no jogo não mexe na física)")
		if slot == "Chassis":
			txt.append("melhoria nossa, só visual" + ("" if p in ["CHASSIS_ATV_01", "CHASSIS_ATV_02"] else "; o jogo não usa esse chassi"))
		(linha.get_node("Efeito") as Label).text = ", ".join(txt)
	# o que a física vai usar (0..1 entre _non_tuned e _fully_tuned)
	var t: Dictionary = preload("res://carro/dados/vehicle_data.gd").factory_tuning(PECAS_UPG.VEICULOS, PECAS_UPG.UPGRADES, _upg_veh, _upg_esc)
	_resumo_upg.text = "Motor %.2f   Freio %.2f   Suspensão %.2f (subesterço %.2f)   Final %.2f   Embreagem %.2f   Peso %.2f" % [
		t.engine, t.brake, t.susp, t.understeer, t.final, t.shift, t.mass]
	var mudou: bool = _upg_esc != main.car.pecas_escolhidas
	_aviso.text = "Peças mudadas: aperte Aplicar." if mudou else ""


func _upg_passo(slot: String, d: int) -> void:
	var lista: Array = _upg.slots.get(slot, [])
	if lista.is_empty():
		return
	var i := posmod(lista.find(_upg_peca(slot)) + d, lista.size())
	if lista[i] == _upg_fab.get(slot):
		_upg_esc.erase(slot)
	else:
		_upg_esc[slot] = lista[i]
	_mostrar_upgrade()


func _upg_fabrica() -> void:
	for slot in PECAS_UPG.SLOTS:          # só as peças; o Tune & Setup tem o dele
		_upg_esc.erase(slot)
	_mostrar_upgrade()


func _upg_maximo() -> void:
	for slot in PECAS_UPG.SLOTS:
		if slot in PECAS_UPG.VISUAIS:     # aro e para-choque: aparência, não "máximo"
			continue
		var lista: Array = _upg.slots.get(slot, [])
		if lista.is_empty() or not _upg_fab.has(slot):
			continue
		var ult: String = lista[-1]
		if ult == _upg_fab.get(slot):
			_upg_esc.erase(slot)
		else:
			_upg_esc[slot] = ult
	_mostrar_upgrade()


func _upg_aplicar() -> void:
	PECAS_UPG.salvar(main.car.chave(), _upg_esc)
	main.remontar_carro()
	_aviso.text = "Peças aplicadas."


## ---------------------------------------------------------------- ajuste
## Garage > Vehicle > Tune & Setup do jogo: GEARBOX (auto/manual), SHOCKS
## (Soft/Medium/Hard), GEAR RATIOS e FINAL DRIVE. Marchas e final andam de 0
## a 1 entre o _non_tuned e o _fully_tuned do XML de física (o menu mostra a
## relação; 0x3ec5d0 grava a fração) e só com câmbio que deixa: Level2 a
## final, Level3/Prototype as marchas também. Fica na mesma escolha pendente
## do Upgrade (Aplicar monta o carro de novo). NOSSO: a tela e o passo 0.05.
func _montar_ajuste() -> void:
	var t := Label.new()
	t.text = "Tune & Setup (Aplicar monta o carro de novo)"
	t.add_theme_color_override("font_color", Color(1, 0.8, 0.4))
	_pag_ajuste.add_child(t)
	_lista_aj = VBoxContainer.new()
	_lista_aj.add_theme_constant_override("separation", 4)
	_pag_ajuste.add_child(_lista_aj)
	_info_aj = Label.new()
	_info_aj.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
	_info_aj.autowrap_mode = TextServer.AUTOWRAP_WORD
	_info_aj.custom_minimum_size.x = 520
	_pag_ajuste.add_child(_info_aj)
	var botoes := HBoxContainer.new()
	_pag_ajuste.add_child(botoes)
	for par in [["De fábrica", _aj_fabrica], ["Aplicar", _upg_aplicar]]:
		var b := Button.new()
		b.text = par[0]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(par[1])
		botoes.add_child(b)


func _linha_aj(rotulo: String, chave: String) -> void:
	var linha := HBoxContainer.new()
	linha.set_meta("chave", chave)
	_lista_aj.add_child(linha)
	var l := Label.new()
	l.text = rotulo
	l.custom_minimum_size.x = 130
	linha.add_child(l)
	for d in [-1, 1]:
		var b := Button.new()
		b.name = "Menos" if d < 0 else "Mais"
		b.text = "◀" if d < 0 else "▶"
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_aj_passo.bind(chave, d))
		linha.add_child(b)
		if d < 0:
			var nome := Label.new()
			nome.name = "Nome"
			nome.custom_minimum_size.x = 200
			nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			linha.add_child(nome)


func _abrir_ajuste() -> void:
	var car = main.car
	_aj_dados = preload("res://carro/dados/vehicle_data.gd").new()
	_aj_dados.load_files(car.data_files)
	if _aj_livre_atv():
		_aj_dados.marchas_atv()          # NOSSO: o ATV ganha a faixa de marchas do buggy
	_aj_fab = preload("res://carro/dados/vehicle_data.gd").factory_tuning(PECAS_UPG.VEICULOS, PECAS_UPG.UPGRADES, _upg_veh)
	for c in _lista_aj.get_children():
		c.queue_free()
	var atv := String(car.vehicle_id).begins_with("ATV")
	for slot in PECAS_UPG.AJUSTE_SLOTS:
		if slot == "FinalDriveRatio" and _aj_livre_atv():
			continue                     # a final contínua entra no lugar da peça
		if _upg.slots.has(slot) and _upg_fab.has(slot):
			_linha_aj(PECAS_UPG.AJUSTE_NOMES[slot], slot)
	# ATV no modo fiel: marchas fixas (non = fully no XML) e a final é a peça
	if atv and not _aj_livre_atv():
		_mostrar_ajuste()
		return
	var n: int = int(_aj_dados.f("Gearbox", "Number_of_forward_gears", 5))
	for g in range(1, n + 1):
		_linha_aj("Marcha %d" % g, "Gear%d" % g)
	_linha_aj("Final", "FinalDrive")
	_mostrar_ajuste()


## ATV: quanto o câmbio escolhido libera (0 = bloqueado, 1 = a faixa toda)
func _aj_faixa() -> float:
	return VD.faixa_atv(_upg_peca("GearboxLevel"))


## ATV com a melhoria atv_marchas: marchas e final como nos buggies
func _aj_livre_atv() -> bool:
	return String(main.car.vehicle_id).begins_with("ATV") and Melhorias.ligada("atv_marchas")


## fração 0..1 de uma marcha ou da final (escolha pendente ou a do perfil)
func _aj_valor(chave: String) -> float:
	var gt: Dictionary = _upg_esc.get("GearRatioTuning", {})
	if gt.has(chave):
		# ATV: o que vale é o preso na faixa do câmbio de agora (a física prende igual)
		return VD.prende_atv(float(gt[chave]), _aj_faixa()) if _aj_livre_atv() else float(gt[chave])
	if chave == "FinalDrive":
		return float(_aj_fab.get("final_custom", 0.5))
	return float(_aj_fab.gears[int(chave.substr(4)) - 1])


func _mostrar_ajuste() -> void:
	if _aj_dados == null:
		return
	var lib: Dictionary = PECAS_UPG.ajuste_libera(_upg_peca("GearboxLevel"))
	if _aj_livre_atv():
		# NOSSO: qualquer câmbio melhorado libera tudo; a faixa cresce com o nível
		var livre: bool = _aj_faixa() > 0.0
		lib = {"final": livre, "marchas": livre}
	for linha in _lista_aj.get_children():
		if not linha.has_meta("chave"):
			continue
		var k: String = linha.get_meta("chave")
		var nome: Label = linha.get_node("Nome")
		var livre := true
		if k in PECAS_UPG.AJUSTE_SLOTS:
			var p := _upg_peca(k)
			nome.text = PECAS_UPG.rotulo(p) + ("  (fábrica)" if p == _upg_fab.get(k) else "")
		else:
			var f := _aj_valor(k)
			var rel: float = _aj_dados.tuned("Gearbox/Ratios", "Final_drive" if k == "FinalDrive" else "Gear_%s" % k.substr(4), f)
			nome.text = "%.2f  (%d%%)" % [rel, roundi(f * 100.0)]
			livre = lib.final if k == "FinalDrive" else lib.marchas
		for b in ["Menos", "Mais"]:
			(linha.get_node(b) as Button).disabled = not livre
		nome.modulate = Color(1, 1, 1, 1.0 if livre else 0.4)
	# textos do jogo (TUNING_INFO_*), em português
	var info: Array = []
	if _aj_livre_atv():
		info.append("ATV: marchas e final ajustáveis é melhoria nossa (no jogo as marchas são fixas e a final é Curta/Média/Longa).")
		var fx := _aj_faixa()
		info.append("Câmbio de fábrica: bloqueado. Nível 1: metade da faixa, Nível 2: três quartos, Protótipo: toda." if fx <= 0.0
			else "Este câmbio deixa ajustar de %d%% a %d%%." % [roundi((0.5 - fx * 0.5) * 100.0), roundi((0.5 + fx * 0.5) * 100.0)])
	elif not lib.marchas:
		info.append("Pra ajustar as marchas precisa do câmbio %s%s." % ["Protótipo" if String(main.car.vehicle_id).begins_with("ATV") else "Nível 3 ou Protótipo", "" if lib.final else "; a final, Nível 2 ou mais"])
	info.append("Marchas altas: mais aceleração (pistas curtas e travadas). Baixas: mais velocidade final (retas longas).")
	info.append("Amortecedor mole: anda mais macio, menos estável em alta. Duro: mais seco, mais estável em alta.")
	_info_aj.text = "\n".join(info)
	var mudou: bool = _upg_esc != main.car.pecas_escolhidas
	_aviso.text = "Ajuste mudado: aperte Aplicar." if mudou else ""


func _aj_passo(chave: String, d: int) -> void:
	if chave in PECAS_UPG.AJUSTE_SLOTS:
		var lista: Array = _upg.slots.get(chave, [])
		if lista.is_empty():
			return
		var i := posmod(lista.find(_upg_peca(chave)) + d, lista.size())
		if lista[i] == _upg_fab.get(chave):
			_upg_esc.erase(chave)
		else:
			_upg_esc[chave] = lista[i]
	else:
		var gt: Dictionary = (_upg_esc.get("GearRatioTuning", {}) as Dictionary).duplicate()
		var v := clampf(_aj_valor(chave) + d * PECAS_UPG.PASSO_AJUSTE, 0.0, 1.0)
		if _aj_livre_atv():
			v = VD.prende_atv(v, _aj_faixa())
		gt[chave] = snappedf(v, 0.001)
		_upg_esc["GearRatioTuning"] = gt
	_mostrar_ajuste()


func _aj_fabrica() -> void:
	for slot in PECAS_UPG.AJUSTE_SLOTS:
		_upg_esc.erase(slot)
	_upg_esc.erase("GearRatioTuning")
	_mostrar_ajuste()
