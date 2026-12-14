extends "res://carro/camadas/carro_base.gd"
## Materiais do jogo (cor do vértice, alfa) e a pintura da carroceria e do
## piloto. Nada aqui mexe na física.
## Camadas do car.gd, de baixo pra cima (uma só chama as de baixo): carro_base,
## carro_materiais, carro_rodas_visual, carro_cabine, carro_modelo,
## carro_efeitos, carro_motor, carro_pneus, carro_rodas, carro_atv,
## carro_dados, car.gd.



## material de uma malha do jogo (carroceria, rodas, peças, volante do
## jogo): descarta a face de trás e multiplica pela cor do vértice
func material_do_jogo(m: StandardMaterial3D) -> void:
	m.cull_mode = MODEL_CULL
	if not _com_cor_vertice():
		return
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	if int(pecas.get("cor_vertice", 1)) >= 2:
		var c := m.albedo_color
		m.albedo_color = Color(c.r * COR_K_SRGB, c.g * COR_K_SRGB, c.b * COR_K_SRGB, c.a)


## a mesma conta pros shaders nossos que desenham por cima de malha do jogo
## (sujeira, ventoinha): multiplicador linear da cor do vértice, 0 = sem
func cor_k() -> float:
	if not _com_cor_vertice():
		return 0.0
	if int(pecas.get("cor_vertice", 1)) >= 2:
		return pow((COR_K_SRGB + 0.055) / 1.055, 2.4)
	return 1.0


static func _com_cor_vertice() -> bool:
	return COR_VERTICE and OS.get_environment("COR_VERTICE") != "0"    # print_tela: antes x depois


static var _alfa_cache := {}


static func _tem_alfa(t: Texture2D) -> bool:
	var k := t.resource_path if t.resource_path != "" else str(t.get_instance_id())
	if not _alfa_cache.has(k):
		var img := t.get_image()
		if img and img.is_compressed():
			img = img.duplicate()
			img.decompress()
		_alfa_cache[k] = img != null and img.detect_alpha() != Image.ALPHA_NONE
	return _alfa_cache[k]


## oficina: pinta o carro com estas cores ({} = de fábrica) na hora, sem
## recarregar o modelo. false = carro sem as camadas (rodar o gerar_pintura)
func pintar(cores: Dictionary) -> bool:
	var t := _textura_pintura(cores)
	if t == null or _mats_pintura.is_empty():
		return false
	cores_pintura = cores.duplicate()
	for m in _mats_pintura:
		m.albedo_texture = t
	if lascas:
		lascas.cor = preload("res://efeitos/lascas.gd").cor_base(self)
	return true


func tem_camadas() -> bool:
	if _pintura == null:
		_pintura = preload("res://carro/visual/pintura.gd").carregar(pasta_carro(), livery_file)
	return _pintura != null and not _mats_pintura.is_empty()


## pinturas resgatadas deste carro (tools/pinturas_resgatadas.py: prontas
## do jogo que ele não usa, sem camadas): nome -> caminho do png
func pinturas_resgatadas() -> Dictionary:
	var out := {}
	var base := pasta_carro()
	if base == "":
		return out
	var d := base.path_join("resgatadas")
	if not DirAccess.dir_exists_absolute(d):
		return out
	for f in DirAccess.get_files_at(d):
		if f.get_extension() == "png":
			out[f.get_basename()] = d.path_join(f)
	return out


## textura da pintura resgatada "nome" (null se não tem)
func textura_resgatada(nome: String) -> ImageTexture:
	var p: String = pinturas_resgatadas().get(nome, "")
	if p == "":
		return null
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(p)) != OK:
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _textura_pintura(cores: Dictionary) -> Texture2D:
	# pintura resgatada: pronta, sem cores, logos nem número (o SandStorm e o
	# WolfTrekker já vêm com o 4)
	if String(cores.get("resgatada", "")) != "":
		var r := textura_resgatada(String(cores.resgatada))
		if r:
			return r
	if _pintura == null:
		_pintura = preload("res://carro/visual/pintura.gd").carregar(pasta_carro(), livery_file)
	if _pintura == null:
		# sem camadas e com resgatadas (moto antiga, bônus): voltar = a pronta
		# de fábrica (pintura.png)
		var lp := pasta_carro().path_join(livery_file)
		if not pinturas_resgatadas().is_empty() and ResourceLoader.exists(lp):
			return load(lp) as Texture2D
		return null
	# o número do piloto (perfil) vai nos quadros do número do carro
	var e := cores
	if piloto_escolhas.has("numero"):
		e = cores.duplicate()
		e["numero"] = piloto_escolhas.numero
	return ImageTexture.create_from_image(_pintura.montar(e))
