extends SceneTree
## Mapa ASCII das cores da lente (luzes.gd): R = vermelho do freio, W = branco
## da ré (as máscaras do luzes.gd com o padrão), w = claro abaixo do limite
## (lente na sombra), r = vermelho escuro, . = outra cor; o mais de trás de
## cada célula no plano x/y de uma caixa do frame do jogo (o que a câmera de
## trás vê), na carroceria e nas peças do corpo, com a pintura de fábrica.
## Com STATS=x0,x1,y0,y1: brilho, saturação e z (mín / mediana / máx) de
## cada classe nesse retângulo (pra pôr o ponto e o limiar).
## FRENTE=1: o mais da frente (maior z, o farol). TEX=1: uma letra por
## material (a lista sai no fim, com o retângulo de UV de cada um na caixa).
##   IDX=<índice na frota_jogo> CAIXA=x0,x1,y0,y1,z0,z1 [CEL=0.01] [STATS=...] \
##     godot --headless --path . -s res://tests/medir/mapa_lente.gd
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const L := preload("res://carro/visual/luzes.gd")
var feito := false


func _process(_dt):
	if feito:
		return true
	feito = true
	if OS.get_environment("CAIXA").split(",").size() != 6:
		print("mapa_lente: falta CAIXA=x0,x1,y0,y1,z0,z1 (e IDX=<índice na frota_jogo>)")
		return true
	var v: Dictionary = Main.frota_jogo()[int(OS.get_environment("IDX"))]
	var c = Car.new()
	Main.configurar(c, v)
	root.add_child(c)
	c.set_physics_process(false)
	c.set_process(false)
	var cx := OS.get_environment("CAIXA").split(",")
	var lo := Vector3(float(cx[0]), float(cx[2]), float(cx[4]))
	var hi := Vector3(float(cx[1]), float(cx[3]), float(cx[5]))
	var cel := float(OS.get_environment("CEL")) if OS.has_environment("CEL") else 0.02
	var nx := int(ceil((hi.x - lo.x) / cel))
	var ny := int(ceil((hi.y - lo.y) / cel))
	var grade := {}
	var frente := OS.get_environment("FRENTE") == "1"
	var por_tex := OS.get_environment("TEX") == "1"
	var letras := {}                 # material -> [letra, uv lo, uv hi]
	var stats := []
	var k_cor: float = c.cor_k()
	var malhas: Array = [c.body_mi]
	for k in c.pecas_corpo:
		malhas.append(c.pecas_corpo[k])
	for mi in malhas:
		var mesh: ArrayMesh = mi.mesh
		var desl: Vector3 = mi.position - c.model_offset
		for s in mesh.get_surface_count():
			var m := mi.get_active_material(s) as StandardMaterial3D
			if m == null:
				continue
			var a := mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ix := PackedInt32Array(range(vs.size()))
			if a[Mesh.ARRAY_INDEX] != null:
				ix = a[Mesh.ARRAY_INDEX]
			var img: Image = null
			if m.albedo_texture:
				img = m.albedo_texture.get_image()
				if img and img.is_compressed():
					img = img.duplicate()
					img.decompress()
			var cols = a[Mesh.ARRAY_COLOR]
			var uvs = a[Mesh.ARRAY_TEX_UV]
			for t in range(0, ix.size(), 3):
				var i := [ix[t], ix[t + 1], ix[t + 2]]
				var p0: Vector3 = vs[i[0]] + desl
				var p1: Vector3 = vs[i[1]] + desl
				var p2: Vector3 = vs[i[2]] + desl
				var bl := p0.min(p1).min(p2)
				var bh := p0.max(p1).max(p2)
				if bh.x < lo.x or bl.x > hi.x or bh.y < lo.y or bl.y > hi.y or bh.z < lo.z or bl.z > hi.z:
					continue
				var lado := maxf(p0.distance_to(p1), maxf(p1.distance_to(p2), p2.distance_to(p0)))
				var n_div := clampi(ceili(lado / 0.005), 2, 60)
				for u in n_div + 1:
					for w in n_div + 1 - u:
						var b := Vector3(u, w, n_div - u - w) / float(n_div)
						var p: Vector3 = p0 * b.x + p1 * b.y + p2 * b.z
						if p.x < lo.x or p.x > hi.x or p.y < lo.y or p.y > hi.y or p.z < lo.z or p.z > hi.z:
							continue
						var cor := Color(1, 1, 1)
						if img and uvs != null:
							cor = L._amostra(img, uvs[i[0]] * b.x + uvs[i[1]] * b.y + uvs[i[2]] * b.z)
						if cols != null and k_cor > 0.0:
							var cv: Color = (cols[i[0]] * b.x + cols[i[1]] * b.y + cols[i[2]] * b.z).srgb_to_linear()
							cor = Color(cor.r * cv.r * k_cor, cor.g * cv.g * k_cor, cor.b * cv.b * k_cor)
						var ch := "."
						var mx := maxf(cor.r, maxf(cor.g, cor.b))
						var mn := minf(cor.r, minf(cor.g, cor.b))
						var sat := (mx - mn) / maxf(mx, 1e-4)
						if L._mascara(cor, 0) > 0.5:
							ch = "R"
						elif L._mascara(cor, 1) > 0.5:
							ch = "W"
						elif sat < 0.45 and mx > 0.05:
							ch = "w"            # claro mais escuro (sombra)
						elif cor.r > cor.g * 1.5 and cor.r > 0.01:
							ch = "r"            # vermelho escuro
						if OS.has_environment("STATS"):
							var sb := OS.get_environment("STATS").split(",")
							if p.x >= float(sb[0]) and p.x <= float(sb[1]) and p.y >= float(sb[2]) and p.y <= float(sb[3]):
								stats.append([mx, sat, ch, p.z])
						if por_tex:
							var nm: String = m.albedo_texture.resource_path.get_file() if m.albedo_texture else String(m.resource_name)
							if not letras.has(nm):
								letras[nm] = [String.chr(65 + letras.size()), Vector2.INF, -Vector2.INF]
							ch = letras[nm][0]
							if uvs != null:
								var uv: Vector2 = uvs[i[0]] * b.x + uvs[i[1]] * b.y + uvs[i[2]] * b.z
								letras[nm][1] = (letras[nm][1] as Vector2).min(uv)
								letras[nm][2] = (letras[nm][2] as Vector2).max(uv)
						var key := Vector2i(int((p.x - lo.x) / cel), int((p.y - lo.y) / cel))
						# o mais de trás (menor z) ganha: é o que a câmera de trás vê (FRENTE: o maior)
						if not grade.has(key) or (p.z > grade[key][1] if frente else p.z < grade[key][1]):
							grade[key] = [ch, p.z]
	print("mapa x %.3f..%.3f (colunas), y %.3f..%.3f (linhas, de cima pra baixo), cel %.3f" % [lo.x, hi.x, lo.y, hi.y, cel])
	for yy in range(ny - 1, -1, -1):
		var linha := "%6.3f " % (lo.y + (yy + 0.5) * cel)
		for xx in nx:
			linha += String(grade[Vector2i(xx, yy)][0]) if grade.has(Vector2i(xx, yy)) else " "
		print(linha)
	var pts := []
	for k in c.points:
		if String(k).begins_with("BRAKE") or String(k).begins_with("REVERSE") or String(k).begins_with("TAIL"):
			pts.append("%s (%.3f, %.3f, %.3f)" % [k, c.points[k].x, c.points[k].y, c.points[k].z])
	print("pontos: ", ", ".join(pts))
	for nm in letras:
		print("%s = %s  uv %s .. %s" % [letras[nm][0], nm, letras[nm][1], letras[nm][2]])
	if not stats.is_empty():
		for qual in ["w", "W", "R", "r", "."]:
			var mxs := []
			var sats := []
			var zs := []
			for st in stats:
				if st[2] == qual:
					mxs.append(st[0])
					sats.append(st[1])
					zs.append(st[3])
			if mxs.is_empty():
				continue
			mxs.sort()
			sats.sort()
			zs.sort()
			print("   z %.3f / %.3f / %.3f" % [zs[0], zs[zs.size() / 2], zs[-1]])
			print("%s: %d amostras, brilho %.3f / %.3f / %.3f, saturação %.3f / %.3f / %.3f (mín / mediana / máx)" % [qual, mxs.size(),
				mxs[0], mxs[mxs.size() / 2], mxs[-1], sats[0], sats[sats.size() / 2], sats[-1]])
	return true
