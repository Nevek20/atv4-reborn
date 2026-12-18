extends RefCounted
## Perfil do jogador (NOSSO, provisório): o que o menu precisa guardar entre
## uma sessão e outra. No jogo isso vai no save do memory card (cProfile);
## aqui fica no mesmo user://oficina.json das cores e peças, na chave
## "perfil", até a fase do perfil e save de verdade (docs/historico.md,
## Pendente).
##   veiculo  = id do veículo do jogador (vehicles.xml Name, ex. BUGGY_10)
##   creditos = dinheiro pra comprar veículo e peça (o jogo começa com 0)

const ARQ := "user://oficina.json"
const CHAVE := "perfil"
const PADRAO := {"veiculo": "BUGGY_10", "creditos": 0}


static func carregar() -> Dictionary:
	var out := PADRAO.duplicate()
	var j = JSON.parse_string(FileAccess.get_file_as_string(ARQ)) if FileAccess.file_exists(ARQ) else null
	if typeof(j) == TYPE_DICTIONARY and typeof(j.get(CHAVE)) == TYPE_DICTIONARY:
		for k in PADRAO:
			if j[CHAVE].has(k):
				out[k] = j[CHAVE][k]
	return out


static func salvar(p: Dictionary) -> void:
	var j = JSON.parse_string(FileAccess.get_file_as_string(ARQ)) if FileAccess.file_exists(ARQ) else null
	if typeof(j) != TYPE_DICTIONARY:
		j = {}
	var e: Dictionary = j.get(CHAVE, {})
	for k in p:
		e[k] = p[k]
	j[CHAVE] = e
	var f := FileAccess.open(ARQ, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(j, "\t"))
		f.close()


## índice do veículo do perfil na frota do jogo (main.frota_jogo()); 0 se o
## id não está na frota (carro ainda não portado)
static func indice(frota: Array) -> int:
	var id := String(carregar().veiculo)
	for i in frota.size():
		if String(frota[i].id) == id:
			return i
	return 0
