extends SceneTree
## Pista CL_01 (etapa 1, nov/2026): relevo e material do stream (STREAMT/CL/
## CL01.000 pelo tools/extrair_material.py, 12 x 12 tiles, Z0 1536) x a RAM
## dos saves do Matheus parados na largada (atv_cl01_largada e
## atv_parado_vira: contato das 4 rodas W+0x130 e material W+0x140, mundo do
## jogo). Confere:
##  - Z0 = 1536 (a struct do relevo, *0x7f48dc: z de 1536 a 3072);
##  - altura nas 8 rodas = 4.000 (chão plano da largada) a 1 mm;
##  - material nas 8 rodas = o da RAM (0 e 1: COMMON_1 e COMMON_2);
##  - a largada do main (PISTAS.cl01) = centro das rodas e a frente do save;
##  - o ATV_10 solto na largada assenta com as 4 rodas no chão e fica parado.
## Sem o terreno gerado (assets/pista/terreno/cl01_*, fora do git) só avisa.
## Uso: godot --headless --path . -s res://tests/teste_cl01.gd

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Terrain := preload("res://pista/terrain.gd")

# contato das rodas no mundo do jogo (x, y, z) e material (W+0x140), da
# saída do tools/extrair_material.py --ram nos 2 saves
const RODAS_RAM := [
	[Vector3(832.87, 4.000, 2400.04), 0], [Vector3(832.86, 4.000, 2401.39), 0],
	[Vector3(831.82, 4.000, 2400.02), 1], [Vector3(831.79, 4.000, 2401.37), 1],
	[Vector3(832.85, 4.000, 2399.83), 0], [Vector3(832.84, 4.000, 2401.18), 0],
	[Vector3(831.80, 4.000, 2399.81), 0], [Vector3(831.77, 4.000, 2401.17), 1],
]
const FRENTE_RAM := Vector3(0.0157, -0.0118, -0.9998)   # atv_cl01_largada (re/atv_ram.py)

var terrain
var car
var falhas := 0
var passos := 0
var pos0: Vector3


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _initialize() -> void:
	if not FileAccess.file_exists("res://assets/pista/terreno/cl01_height.bin"):
		print("teste_cl01: ok (sem assets/pista/terreno/cl01_*: python tools/extrair_material.py <dados>/stream/CL01.000 assets/pista/terreno --textura --materiais data/materials_cl01.xml)")
		quit(0)
		return
	Terrain.usar_pista("cl01")
	if Terrain.Z0 != 1536.0:
		_falha("Z0 %.0f (esperado 1536)" % Terrain.Z0)
	terrain = Terrain.new()
	root.add_child(terrain)
	var v := {}
	for x in Main.frota_jogo():
		if x.id == "ATV_10":
			v = x
	car = Car.new()
	Main.configurar(car, v)
	car.terrain = terrain
	root.add_child(car)


## altura, material e largada x RAM (no 1º passo: o _ready do terreno já rodou)
func _conferir_chao() -> void:
	var dmax := 0.0
	for r in RODAS_RAM:
		var p: Vector3 = Terrain.do_jogo(r[0])
		var h: float = terrain.height_at(p.x, p.z)
		dmax = maxf(dmax, absf(h - r[0].y))
		var m: int = terrain.material_at(p.x, p.z)
		if m != r[1]:
			_falha("material em %s: %d (RAM %d)" % [str(r[0]), m, r[1]])
	print("  altura nas 8 rodas da RAM: maior diferença %.2f mm" % (dmax * 1000.0))
	if dmax > 0.001:
		_falha("altura da largada fora da RAM (%.2f mm)" % (dmax * 1000.0))
	# largada do main = centro das 4 rodas do atv_cl01_largada e a frente dele
	var c := Vector3.ZERO
	for i in 4:
		c += Terrain.do_jogo(RODAS_RAM[i][0]) / 4.0
	var sp: Vector2 = Main.PISTAS.cl01.spawn
	var f: Vector3 = Terrain.dir_do_jogo(FRENTE_RAM)
	var yaw_ram := rad_to_deg(atan2(f.x, f.z))
	print("  largada: (%.2f, %.2f) x centro das rodas (%.2f, %.2f); frente %.1f° x RAM %.1f°" % [sp.x, sp.y, c.x, c.z, Main.PISTAS.cl01.yaw, yaw_ram])
	if Vector2(c.x, c.z).distance_to(sp) > 0.05:
		_falha("largada longe do centro das rodas da RAM")
	if absf(Main.PISTAS.cl01.yaw - yaw_ram) > 0.2:
		_falha("frente da largada fora da RAM")


func _physics_process(_dt: float) -> bool:
	if car == null or not car.is_inside_tree():
		return false
	var sp: Vector2 = Main.PISTAS.cl01.spawn
	if passos == 0:
		_conferir_chao()
		car.reset_to(Vector3(sp.x, terrain.height_at(sp.x, sp.y) + 0.8, sp.y), deg_to_rad(Main.PISTAS.cl01.yaw))
		car.test_input = {"thr": 0.0, "brk": 0.0, "steer": 0.0, "lean": 0.0}
	passos += 1
	if passos == 25:
		pos0 = car.global_position
	if passos < 150:          # 3 s
		return false
	var n := 0
	for w in car.wheels:
		if w.hit:
			n += 1
	var anda: float = Vector2(car.global_position.x - pos0.x, car.global_position.z - pos0.z).length()
	print("  ATV_10 na largada: %d rodas no chão, %.3f m/s, andou %.1f cm de 0.5 a 3 s" % [n, car.linear_velocity.length(), anda * 100.0])
	if n != 4:
		_falha("ATV parado na largada sem as 4 rodas no chão")
	if car.linear_velocity.length() > 0.05 or anda > 0.05:
		_falha("ATV parado na largada se mexendo")
	print("teste_cl01: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	return true
