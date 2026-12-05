extends RefCounted
## Olhar livre na câmera do guidão do ATV (NOSSO, o Matheus pediu dez/2026:
## "poder virar a câmera, mas até um ponto q n dê pra ver os defeitos").
## Mouse com o botão direito apertado ou analógico direito, como a câmera do
## piloto; soltou, volta pro centro. A câmera gira em volta dela mesma (fica
## presa no lugar do jogo). O giro para antes da borda do corte das luvas
## (cotovelo e quadril: piloto.cortes_fp) entrar na tela: o limite muda com a
## pose do piloto (virando todo, o cotovelo fica só uns 8° pra fora da tela;
## parado, bem mais). Conferido em tests/teste_braco_guidao.gd.

const LADO := deg_to_rad(100.0)       # o máximo que o comando pede
const CIMA := deg_to_rad(30.0)
const BAIXO := deg_to_rad(45.0)
const SUAVE := 0.08                   # s (o mesmo da câmera do piloto)
const MOUSE_SENS := 0.005             # rad por pixel
const ZONA_MORTA := 0.15
const FOLGA := 0.03                   # m: a borda fica a isso da beira da tela

var livre := Vector2.ZERO             # (lado, cima) em rad, + = esquerda / cima
var _alvo := Vector2.ZERO
var _mouse := false


func mouse_botao(apertado: bool) -> void:
	_mouse = apertado
	if not apertado:
		_alvo = Vector2.ZERO


func mouse_arrasto(rel: Vector2) -> void:
	if _mouse:
		_alvo = Vector2(clampf(_alvo.x - rel.x * MOUSE_SENS, -LADO, LADO),
			clampf(_alvo.y - rel.y * MOUSE_SENS, -BAIXO, CIMA))


## pedido: livre = alvo forçado (print_tela LIVRE=lado,cima)
func forcar(alvo: Vector2) -> void:
	_mouse = true
	_alvo = alvo


func reiniciar() -> void:
	livre = Vector2.ZERO
	_alvo = Vector2.ZERO
	_mouse = false


## um quadro: anda pro pedido e corta no limite. base = câmera sem o olhar
## livre (mundo), cortes = borda do corte no mundo, tv = tan da meia altura do
## FOV, aspecto = largura / altura, perto = near. Devolve o giro (lado, cima)
func passo(dt: float, base: Transform3D, cortes: PackedVector3Array, tv: float, aspecto: float, perto: float) -> Vector2:
	if not _mouse:
		_alvo = Vector2.ZERO
		if Input.get_connected_joypads().size() > 0:
			var ax := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
			if ax.length() > ZONA_MORTA:
				ax = ax.normalized() * (ax.length() - ZONA_MORTA) / (1.0 - ZONA_MORTA)
				_alvo = Vector2(-ax.x * LADO, -ax.y * (BAIXO if ax.y > 0.0 else CIMA))
	livre += (_alvo - livre) * (1.0 - exp(-dt / SUAVE))
	livre = limitar(livre, base, cortes, tv, aspecto, perto)
	return livre


## o giro mais perto do pedido sem corte na tela (cortes vazio = sem limite): primeiro tira do "cima",
## depois do lado (desliza pela parede)
static func limitar(g: Vector2, base: Transform3D, cortes: PackedVector3Array, tv: float, aspecto: float, perto: float) -> Vector2:
	if cortes.is_empty() or g == Vector2.ZERO:
		return g
	var loc := PackedVector3Array()
	loc.resize(cortes.size())
	var bt := base.basis.orthonormalized().transposed()
	for i in cortes.size():
		loc[i] = bt * (cortes[i] - base.origin)
	if ok(g, loc, tv, aspecto, perto):
		return g
	if ok(Vector2(g.x, 0.0), loc, tv, aspecto, perto):
		return Vector2(g.x, g.y * _corte(func(f): return ok(Vector2(g.x, g.y * f), loc, tv, aspecto, perto)))
	if not ok(Vector2.ZERO, loc, tv, aspecto, perto):
		return Vector2.ZERO
	return Vector2(g.x * _corte(func(f): return ok(Vector2(g.x * f, 0.0), loc, tv, aspecto, perto)), 0.0)


## a maior fração (0..1) em que a função ainda dá certo (busca binária)
static func _corte(f_ok: Callable) -> float:
	var lo := 0.0
	var hi := 1.0
	for i in 10:
		var m := (lo + hi) * 0.5
		if f_ok.call(m):
			lo = m
		else:
			hi = m
	return lo


## a borda do corte na tela com a câmera base girada por g (folga em m: com
## folga > 0 conta o que está a menos disso da beira)
static func na_tela(g: Vector2, base: Transform3D, cortes: PackedVector3Array, tv: float, aspecto: float,
		perto: float, folga: float) -> bool:
	var loc := PackedVector3Array()
	loc.resize(cortes.size())
	var bt := base.basis.orthonormalized().transposed()
	for i in cortes.size():
		loc[i] = bt * (cortes[i] - base.origin)
	return not ok(g, loc, tv, aspecto, perto, folga)


## nenhum ponto da borda (com a folga) dentro do campo de visão girado por g.
## loc = pontos no frame da câmera base (olha pra -Z)
static func ok(g: Vector2, loc: PackedVector3Array, tv: float, aspecto: float, perto: float, folga := FOLGA) -> bool:
	var r := (Basis(Vector3.UP, g.x) * Basis(Vector3.RIGHT, g.y)).transposed()
	var th := tv * aspecto
	# planos do campo de visão (normal pra fora, frame da câmera girada)
	var nd := Vector3(1.0, 0.0, th).normalized()
	var ne := Vector3(-1.0, 0.0, th).normalized()
	var nc := Vector3(0.0, 1.0, tv).normalized()
	var nb := Vector3(0.0, -1.0, tv).normalized()
	for p in loc:
		var q := r * p
		if q.z + perto > folga:
			continue
		if nd.dot(q) > folga or ne.dot(q) > folga or nc.dot(q) > folga or nb.dot(q) > folga:
			continue
		return false
	return true


## base girada pelo olhar livre
static func girar(base: Basis, g: Vector2) -> Basis:
	return base * Basis(Vector3.UP, g.x) * Basis(Vector3.RIGHT, g.y)
