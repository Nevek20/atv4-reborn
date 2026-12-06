extends SceneTree
## Queda no treino livre (main._piloto_caido, dez/2026): o piloto no chão
## há mais de 2 s pede a reposição (0x1833d8) e, como na corrida, ela vem
## com a espera de 0.3 s e a tela preta (pista/repor_carro.gd + menu/fader.gd).
## No treino livre o ponto é o mesmo lugar, de pé (NOSSO). Confere: a tela
## escurece quando o pedido sai (2 s), está preta quando o ATV é reposto
## (0.3 s depois), o piloto volta pro banco e a tela clareia.
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_queda_livre.gd

const DT := 1.0 / 50.0

var main
var q := 0
var fase := 0
var falhas := 0
var passo_queda := 0
var passo_escuro := -1
var passo_reposto := -1
var alfa_reposto := 0.0
var passo_claro := -1


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _falha(m: String) -> void:
	falhas += 1
	print("  FALHA: " + m)


func _physics_process(_dt: float) -> bool:
	q += 1
	if main.car == null:
		if q > 300:
			print("teste_queda_livre: FALHA (sem carro)")
			return true
		return false
	match fase:
		0:
			if q == 5:
				var idx := -1
				var fr: Array = main.frota_jogo()
				for i in fr.size():
					if fr[i].id == "ATV_04":
						idx = i
				if idx < 0:
					print("teste_queda_livre: FALHA (sem o ATV_04)")
					return true
				main.car.queue_free()
				main.spawn_vehicle(idx, main.spawn_point(), deg_to_rad(main.spawn_yaw()))
			if q == 60:
				if main.corrida and main.corrida.ia and main.corrida.ia.repor_jog:
					_falha("não está no treino livre")
					return _fim()
				main.car.cair(2)
				passo_queda = q
				fase = 1
		1:
			var f = main.fader
			if passo_escuro < 0 and f.alvo > 0.0:
				passo_escuro = q
			if passo_reposto < 0 and main.car.piloto_no_carro:
				passo_reposto = q
				alfa_reposto = f.alfa
			if passo_reposto > 0 and passo_claro < 0 and f.alfa <= 0.0 and f.alvo <= 0.0:
				passo_claro = q
			if passo_claro > 0 or q - passo_queda > 250:
				return _fim()
	return false


func _fim() -> bool:
	var te := (passo_escuro - passo_queda) * DT
	var tr := (passo_reposto - passo_escuro) * DT
	var tc := (passo_claro - passo_reposto) * DT
	print("queda no treino livre: tela escurece %.2f s depois da queda (2 s), ATV reposto %.2f s depois (0.3) com a tela a %.2f (1), clareia em %.2f s (0.2)" % [
		te, tr, alfa_reposto, tc])
	if passo_escuro < 0 or absf(te - 2.0) > 0.06:
		_falha("a tela não escureceu no pedido da reposição")
	if passo_reposto < 0 or absf(tr - 0.3) > 0.05:
		_falha("reposição fora da espera de 0.3 s")
	if alfa_reposto < 0.999:
		_falha("reposto com a tela ainda clara (%.2f)" % alfa_reposto)
	if passo_claro < 0 or tc > 0.35:
		_falha("a tela não voltou")
	if main.car.ragdoll != null or not main.car.piloto_no_carro:
		_falha("piloto não voltou pro banco")
	print("teste_queda_livre: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	quit()
	return true
