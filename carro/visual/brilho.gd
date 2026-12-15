extends RefCounted
## Brilho da lataria (dez/2026; porta do jogo, mapa no engenharia_reversa,
## "Brilho da lataria"). O desenho da carroceria (0x22ace8) faz uma passada a
## mais, só nos lotes pintados (máscara +0x6e), com o brilho do sol do
## Environment.xml (Lighting/Specular: Colour, Dir e VehicleSpecular Power,
## Max, FresnelMin/Max, MultipassFadeStart/End). Força da passada =
## Max x ((1 - sombra) + InShadowMultiply x sombra) x (1 - sujeira) (0x22ace8:
## modelo+0x58 = nível da sujeira), empacotada num alfa do PS2 (0x286c08:
## força x 127). A conta por vértice roda no microcódigo do VU (não lido):
## aqui, Phong do sol com expoente Power e Fresnel de FresnelMin a FresnelMax
## pela borda, por VÉRTICE como o PS2 (Gouraud), somado por cima da pintura.
## A passada some de MultipassFadeStart a MultipassFadeEnd m da câmera.
##
## NOSSO (não lido): o Fresnel linear em 1 - N.V; a sombra (modelo+0x54) é 0
## (o carro sempre no sol; o remake não mede a sombra dos objetos no carro).

const SHADER := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, shadows_disabled, fog_disabled;

uniform vec3 luz_dir = vec3(0.0, -1.0, 0.0);   // pra onde a luz vai (mundo)
uniform vec3 cor = vec3(1.0);
uniform float potencia = 9.0;
uniform float forca = 0.9;
uniform float fres_min = 0.25;
uniform float fres_max = 1.0;
varying float brilho;

void vertex() {
	vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize(-p);
	vec3 l = normalize((VIEW_MATRIX * vec4(-luz_dir, 0.0)).xyz);
	float nv = abs(dot(n, v));
	if (dot(n, v) < 0.0) {
		n = -n;                   // o carro vem espelhado (nó espelho): a face pode vir invertida
	}
	vec3 r = reflect(-l, n);
	float s = pow(max(dot(r, v), 0.0), potencia);
	float fr = mix(fres_min, fres_max, 1.0 - nv);
	brilho = s * fr * forca;
}

void fragment() {
	ALBEDO = cor * brilho;
}
"""

var mat: ShaderMaterial
var fade := Vector2(20.0, 30.0)
var max_forca := 0.9


## liga nos materiais da pintura; null sem eles ou sem a seção no ambiente
static func montar(mats: Array, ambiente: String) -> RefCounted:
	if mats.is_empty():
		return null
	var b = new()
	var cfg := ler(ambiente)
	var sh := Shader.new()
	sh.code = SHADER
	b.mat = ShaderMaterial.new()
	b.mat.shader = sh
	b.mat.set_shader_parameter("luz_dir", cfg.dir)
	b.mat.set_shader_parameter("cor", cfg.cor)
	b.mat.set_shader_parameter("potencia", cfg.power)
	b.mat.set_shader_parameter("fres_min", cfg.fres[0])
	b.mat.set_shader_parameter("fres_max", cfg.fres[1])
	b.fade = cfg.fade
	b.max_forca = cfg.max
	for m in mats:
		m.next_pass = b.mat
	return b


## Lighting/Specular do Environment.xml (Dir do jogo -> remake)
static func ler(arq: String) -> Dictionary:
	var out := {"dir": Vector3(0.483, -0.78, 0.396), "cor": Color(1, 1, 1), "power": 9.0, "max": 0.9,
		"fres": Vector2(0.25, 1.0), "fade": Vector2(20.0, 30.0), "sombra": 0.2}
	var x := XMLParser.new()
	if x.open(arq) != OK:
		return out
	var dentro := false
	while x.read() == OK:
		var t := x.get_node_type()
		if t == XMLParser.NODE_ELEMENT:
			var n := x.get_node_name()
			if n == "Specular":
				dentro = true
				out.sombra = x.get_named_attribute_value_safe("InShadowMultiply").to_float()
			elif dentro and n == "Colour":
				out.cor = Color(x.get_named_attribute_value_safe("R").to_float(),
					x.get_named_attribute_value_safe("G").to_float(), x.get_named_attribute_value_safe("B").to_float())
			elif dentro and n == "Dir":
				var d := Vector3(x.get_named_attribute_value_safe("X").to_float(),
					x.get_named_attribute_value_safe("Y").to_float(), x.get_named_attribute_value_safe("Z").to_float())
				out.dir = Vector3(d.z, d.y, d.x).normalized()     # Terrain.dir_do_jogo
			elif dentro and n == "VehicleSpecular":
				out.power = x.get_named_attribute_value_safe("Power").to_float()
				out.max = x.get_named_attribute_value_safe("Max").to_float()
				out.fres = Vector2(x.get_named_attribute_value_safe("FresnelMin").to_float(),
					x.get_named_attribute_value_safe("FresnelMax").to_float())
				out.fade = Vector2(x.get_named_attribute_value_safe("MultipassFadeStart").to_float(),
					x.get_named_attribute_value_safe("MultipassFadeEnd").to_float())
		elif t == XMLParser.NODE_ELEMENT_END and x.get_node_name() == "Specular":
			break
	return out


## força do quadro: Max x (1 - sujeira) x o fade da distância da câmera
func atualizar(sujeira: float, dist_cam: float) -> void:
	var f := max_forca * (1.0 - clampf(sujeira, 0.0, 1.0))
	f *= 1.0 - clampf((dist_cam - fade.x) / maxf(fade.y - fade.x, 0.001), 0.0, 1.0)
	mat.set_shader_parameter("forca", f)
