@tool
extends Node3D
## BAÑOS del segundo piso de la Galería (se entra desde la zona segura).
##
## · Pasillo largo que se aleja de la cámara: lavamanos con espejos a la izquierda y
##   cubículos a la derecha. Al fondo, en la pared, el punto de activación 5.
## · Cámara baja en perspectiva que sigue a la gata con retraso y se va inclinando:
##   cuanto más se mete, más lejos y torcida queda la cámara.
## · Las luces se apagan de a poco hacia el fondo y el ambiente se oscurece.
## · Los espejos son huecos en el muro: detrás hay una copia reflejada de todo el baño
##   (capa visual 2, iluminada solo por sus propias luces reflejadas) y la gata reflejada
##   (objetos/reflejo_espejo.gd). Sin texto en ninguna parte.

const LUZ_PARPADEANTE: Script = preload("res://objetos/luz_parpadeante.gd")
const CONO_LUZ: Shader = preload("res://zona_b/cono_luz.gdshader")
const REFLEJO: Script = preload("res://objetos/reflejo_espejo.gd")

const X_ESPEJO: float = -2.5      # cara del muro de los espejos (izquierda)
const X_DER: float = 2.5          # muro de los cubículos (derecha)
const Z_ENTRADA: float = 2.6
const Z_FIN: float = -18.0
const ALTO: float = 3.4
const LAVAMANOS_Z: Array[float] = [-1.6, -3.4, -5.2, -7.0, -8.8, -10.6]
const ESPEJO_TAM: Vector2 = Vector2(1.05, 1.6)   # ancho (a lo largo del muro), alto
const ESPEJO_Y: float = 1.1
const TABIQUES_Z: Array[float] = [-4.0, -5.7, -7.4, -9.1, -10.8, -12.5]
const X_PUERTAS: float = 1.0      # frente de los cubículos
const PUERTA_SALIDA_X: Vector2 = Vector2(-0.2, 1.4)
const LUCES_Z: Array[float] = [-0.5, -4.0, -7.5, -11.0, -14.5]
const LUCES_ENERGIA: Array[float] = [1.7, 1.3, 0.9, 0.5, 0.0]
const LUCES_FALLA: Array[float] = [0.04, 0.08, 0.45, 0.95, 0.0]
const VERDE: Color = Color(0.62, 0.92, 0.82)
const CAPA_REFLEJO: int = 2

const CODIGO_AZULEJO: String = """
shader_type spatial;
uniform vec4 color_a : source_color = vec4(0.5, 0.54, 0.46, 1.0);
uniform vec4 junta : source_color = vec4(0.25, 0.28, 0.24, 1.0);
uniform vec2 tamano = vec2(0.4, 0.2);
uniform float desfase = 0.5;
uniform float mugre = 0.35;
uniform float rugosidad = 0.6;
varying vec3 mundo;
varying vec3 normal_mundo;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float r2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), u.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), u.x), u.y);
}
void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_mundo = abs(normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz));
}
void fragment() {
	vec2 uv;
	if (normal_mundo.y > 0.6) { uv = mundo.xz; }
	else if (normal_mundo.x > normal_mundo.z) { uv = mundo.zy; }
	else { uv = mundo.xy; }
	uv = floor(uv / 0.04) * 0.04;
	float fila = floor(uv.y / tamano.y);
	vec2 q = vec2(uv.x / tamano.x + mod(fila, 2.0) * desfase, uv.y / tamano.y);
	vec2 id = floor(q);
	vec2 f = fract(q);
	float j = max(step(f.x, 0.05), step(f.y, 0.05 * tamano.x / tamano.y));
	vec3 c = color_a.rgb * (0.9 + 0.2 * h2(id));
	float sucio = r2(uv * 1.3) * 0.6 + r2(uv * 4.1) * 0.4;
	float abajo = (normal_mundo.y > 0.6) ? 0.0 : (1.0 - smoothstep(0.0, 1.2, mundo.y));
	c *= 1.0 - mugre * (sucio * 0.6 + abajo * 0.4);
	ALBEDO = mix(c, junta.rgb, j);
	ROUGHNESS = rugosidad - sucio * 0.2;
	SPECULAR = 0.5;
}
"""

var _sala: Node3D
var _choques: StaticBody3D
var _mats: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Juego
var _gata: Node3D = null
var _camara: Camera3D = null
var _control: Camera3D = null
var _mundo: WorldEnvironment = null
var _entorno: Environment = null
var _base_ambiente: float = 0.0
var _base_niebla: float = 0.0
var _base_niebla_color: Color = Color.BLACK
var _oscuridad: float = 0.0
var _tiempo: float = 0.0
var _mirada: Vector3 = Vector3.ZERO


func _ready() -> void:
	_construir()
	if Engine.is_editor_hint():
		return
	_reflejar_sala()
	_gata = get_node_or_null("Personaje") as Node3D
	_camara = get_node_or_null("Camara") as Camera3D
	_control = get_node_or_null("CamaraControl") as Camera3D
	_mundo = get_node_or_null("WorldEnvironment") as WorldEnvironment
	var terminal: Node = get_node_or_null("Punto activación 5")
	if terminal != null:
		terminal.set("pared_soporte", _choques)
	var reflejo: Node3D = REFLEJO.new() as Node3D
	reflejo.name = "ReflejoGata"
	reflejo.set("eje", "x")
	reflejo.set("plano", X_ESPEJO)
	reflejo.set("desde", Z_ENTRADA - 1.0)
	reflejo.set("hasta", LAVAMANOS_Z[LAVAMANOS_Z.size() - 1] - 1.0)
	add_child(reflejo)
	if _camara != null and _gata != null:
		_camara.make_current()
		_mirada = _gata.global_position + Vector3(0, 0.9, -2.0)
		_mover_camara(1.0, true)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _gata == null:
		return
	_tiempo += delta
	var t: float = clampf((Z_ENTRADA - 1.5 - _gata.global_position.z) / (Z_ENTRADA - 1.5 - (Z_FIN + 2.0)), 0.0, 1.0)
	_oscurecer(t, delta)
	_mover_camara(delta, false)


func _oscurecer(t: float, delta: float) -> void:
	if _mundo == null:
		return
	# El autoload Ambiente reemplaza el Environment por una copia: tomar la base de ese.
	if _mundo.environment != _entorno and _mundo.environment != null:
		_entorno = _mundo.environment
		_base_ambiente = _entorno.ambient_light_energy
		_base_niebla = _entorno.fog_density
		_base_niebla_color = _entorno.fog_light_color
	if _entorno == null:
		return
	var meta: float = t * t * (3.0 - 2.0 * t)
	_oscuridad = move_toward(_oscuridad, meta, delta * 0.5)
	_entorno.ambient_light_energy = _base_ambiente * (1.0 - 0.9 * _oscuridad)
	_entorno.fog_density = _base_niebla + 0.05 * _oscuridad
	_entorno.fog_light_color = _base_niebla_color.lerp(Color(0.0, 0.015, 0.015), _oscuridad * 0.85)


## Cámara baja, casi a ras del piso, detrás de la gata. Hacia el fondo se queda más atrás,
## baja un poco y se tuerce: el pasillo se ve más largo y la gata más sola.
func _mover_camara(delta: float, saltar: bool) -> void:
	if _camara == null:
		return
	var g: Vector3 = _gata.global_position
	var t: float = clampf((Z_ENTRADA - 1.5 - g.z) / (Z_ENTRADA - 1.5 - (Z_FIN + 2.0)), 0.0, 1.0)
	var distancia: float = lerpf(3.6, 6.0, t)
	# Altura de la cadera: lo bastante baja para inquietar y lo bastante alta para que el
	# reflejo de la gata entre en los espejos.
	var meta: Vector3 = Vector3(lerpf(0.7, 0.45, t), lerpf(1.15, 0.95, t), minf(g.z + distancia, Z_ENTRADA - 0.35))
	meta.z = maxf(meta.z, Z_FIN + 6.0)
	var mirar: Vector3 = g + Vector3(0.0, lerpf(0.95, 1.15, t), 0.0)
	var k: float = 1.0 if saltar else 1.0 - exp(-lerpf(3.0, 1.4, t) * delta)
	_camara.global_position = _camara.global_position.lerp(meta, k) if not saltar else meta
	_mirada = _mirada.lerp(mirar, 1.0 if saltar else 1.0 - exp(-2.5 * delta))
	_camara.look_at(_mirada, Vector3.UP)
	# Inclinación (dutch angle) y un vaivén leve, como cámara en mano.
	var vaiven: float = sin(_tiempo * 0.7) * 0.6 + sin(_tiempo * 1.9) * 0.25
	_camara.rotate_object_local(Vector3.FORWARD, deg_to_rad(lerpf(1.0, 7.0, t) + vaiven * (0.4 + t)))
	_camara.fov = lerpf(58.0, 50.0, t)
	if _control != null:
		_camara.h_offset = _control.h_offset
		_camara.v_offset = _control.v_offset


# ════════════════════════════════════════════════════════════════
#  DECORADO
# ════════════════════════════════════════════════════════════════

func _construir() -> void:
	for nombre: String in ["Sala", "MuroEspejos", "SalaReflejada"]:
		var viejo: Node = get_node_or_null(nombre)
		if viejo != null:
			remove_child(viejo)
			viejo.free()
	_mats.clear()
	_rng.seed = 909
	_choques = StaticBody3D.new()
	_choques.name = "Choques"
	# Todo lo que va reflejado en los espejos cuelga de "Sala".
	_sala = Node3D.new()
	_sala.name = "Sala"
	add_child(_sala)
	_sala.add_child(_choques)
	var muro: ShaderMaterial = _azulejo("muro", Color(0.5, 0.54, 0.46), Color(0.26, 0.29, 0.25), Vector2(0.4, 0.2), 0.35)
	var piso: ShaderMaterial = _azulejo("piso", Color(0.32, 0.38, 0.37), Color(0.13, 0.16, 0.16), Vector2(0.45, 0.45), 0.4)
	var techo: StandardMaterial3D = _mat("techo", Color(0.16, 0.18, 0.17))
	var largo: float = Z_ENTRADA - Z_FIN
	var zc: float = (Z_ENTRADA + Z_FIN) / 2.0
	var ancho: float = X_DER - X_ESPEJO
	var xc: float = (X_ESPEJO + X_DER) / 2.0
	# Piso y techo en tramos (límite de luces por objeto).
	var z: float = Z_FIN
	while z < Z_ENTRADA - 0.01:
		var l: float = minf(4.0, Z_ENTRADA - z)
		_bloque(Vector3(ancho, 0.4, l), Vector3(xc, -0.2, z + l / 2.0), piso)
		_caja(Vector3(ancho, 0.1, l), Vector3(xc, ALTO + 0.05, z + l / 2.0), techo)
		z += l
	# Muro derecho, fondo y entrada (con su puerta).
	_bloque(Vector3(0.3, ALTO, largo), Vector3(X_DER + 0.15, ALTO / 2.0, zc), muro)
	_bloque(Vector3(ancho, ALTO, 0.3), Vector3(xc, ALTO / 2.0, Z_FIN - 0.15), muro)
	_bloque(Vector3(PUERTA_SALIDA_X.x - X_ESPEJO, ALTO, 0.3), Vector3((X_ESPEJO + PUERTA_SALIDA_X.x) / 2.0, ALTO / 2.0, Z_ENTRADA + 0.15), muro)
	_bloque(Vector3(X_DER - PUERTA_SALIDA_X.y, ALTO, 0.3), Vector3((PUERTA_SALIDA_X.y + X_DER) / 2.0, ALTO / 2.0, Z_ENTRADA + 0.15), muro)
	_bloque(Vector3(PUERTA_SALIDA_X.y - PUERTA_SALIDA_X.x, ALTO - 2.3, 0.3), Vector3((PUERTA_SALIDA_X.x + PUERTA_SALIDA_X.y) / 2.0, 2.3 + (ALTO - 2.3) / 2.0, Z_ENTRADA + 0.15), muro)
	# Detrás de la puerta: un umbral corto y oscuridad.
	_bloque(Vector3(PUERTA_SALIDA_X.y - PUERTA_SALIDA_X.x, 0.4, 1.0), Vector3((PUERTA_SALIDA_X.x + PUERTA_SALIDA_X.y) / 2.0, -0.2, Z_ENTRADA + 0.5), piso)
	_bloque(Vector3(PUERTA_SALIDA_X.y - PUERTA_SALIDA_X.x + 0.6, 2.4, 0.1), Vector3((PUERTA_SALIDA_X.x + PUERTA_SALIDA_X.y) / 2.0, 1.2, Z_ENTRADA + 1.05), _mat("negro", Color.BLACK))
	# Lavamanos, jaboneras, secador, papelera.
	for lz: float in LAVAMANOS_Z:
		_lavamanos(lz)
	for i: int in LAVAMANOS_Z.size() - 1:
		_caja(Vector3(0.12, 0.26, 0.16), Vector3(X_ESPEJO + 0.07, 1.55, (LAVAMANOS_Z[i] + LAVAMANOS_Z[i + 1]) / 2.0), _mat("jabonera", Color(0.12, 0.12, 0.13), Color.BLACK, 0.0, 0.3, 0.5))
	_caja(Vector3(0.22, 0.3, 0.36), Vector3(X_DER - 0.12, 1.3, -1.0), _mat("secador", Color(0.7, 0.72, 0.72), Color.BLACK, 0.0, 0.7, 0.3))
	_caja(Vector3(0.18, 0.5, 0.36), Vector3(X_DER - 0.1, 1.5, 0.6), _mat("toallas", Color(0.72, 0.75, 0.73), Color.BLACK, 0.0, 0.3, 0.5))
	var papelera: MeshInstance3D = _cilindro(0.22, 0.62, Vector3(X_DER - 0.35, 0.31, -2.0), _mat("papelera", Color(0.45, 0.48, 0.48), Color.BLACK, 0.0, 0.6, 0.4))
	_forma(Vector3(0.45, 0.62, 0.45), papelera.position)
	# Papeles en el piso, bajo los lavamanos.
	for i: int in 7:
		var papel: MeshInstance3D = _caja(Vector3(0.14, 0.01, 0.1), Vector3(X_ESPEJO + 0.35 + _rng.randf() * 0.6, 0.006, _rng.randf_range(-11.0, 0.5)), _mat("papel", Color(0.75, 0.78, 0.75)))
		papel.rotation.y = _rng.randf() * TAU
	_cubiculos()
	_fondo()
	_luces()
	_charcos()
	# Muro de los espejos: va aparte (no se refleja a sí mismo).
	_muro_espejos(muro)


func _muro_espejos(muro: Material) -> void:
	var nodo: Node3D = Node3D.new()
	nodo.name = "MuroEspejos"
	add_child(nodo)
	var e: float = 0.08
	var x: float = X_ESPEJO - e / 2.0
	var largo: float = Z_ENTRADA - Z_FIN
	var zc: float = (Z_ENTRADA + Z_FIN) / 2.0
	var arriba: float = ESPEJO_Y + ESPEJO_TAM.y
	_caja_en(nodo, Vector3(e, ESPEJO_Y, largo), Vector3(x, ESPEJO_Y / 2.0, zc), muro)
	_caja_en(nodo, Vector3(e, ALTO - arriba, largo), Vector3(x, arriba + (ALTO - arriba) / 2.0, zc), muro)
	var bordes: Array[float] = [Z_ENTRADA]
	for lz: float in LAVAMANOS_Z:
		bordes.append(lz + ESPEJO_TAM.x / 2.0)
		bordes.append(lz - ESPEJO_TAM.x / 2.0)
	bordes.append(Z_FIN)
	var i: int = 0
	while i < bordes.size() - 1:
		var a: float = bordes[i]
		var c: float = bordes[i + 1]
		if a - c > 0.01:
			_caja_en(nodo, Vector3(e, ESPEJO_TAM.y, a - c), Vector3(x, ESPEJO_Y + ESPEJO_TAM.y / 2.0, (a + c) / 2.0), muro)
		i += 2
	_forma(Vector3(0.4, ALTO, largo), Vector3(X_ESPEJO - 0.2, ALTO / 2.0, zc))
	# Marcos y vidrio.
	var marco: StandardMaterial3D = _mat("marco", Color(0.18, 0.2, 0.2), Color.BLACK, 0.0, 0.7, 0.35)
	var vidrio_sh: Shader = Shader.new()
	vidrio_sh.code = """
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never;
uniform vec4 tinte : source_color = vec4(0.55, 0.72, 0.7, 0.1);
uniform float semilla = 0.0;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float r2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), u.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), u.x), u.y);
}
void fragment() {
	vec2 q = UV * vec2(7.0, 10.0) + semilla;
	float mancha = r2(q) * 0.6 + r2(q * 2.7) * 0.4;
	float borde = 1.0 - smoothstep(0.0, 0.14, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)));
	ALBEDO = tinte.rgb * (0.6 + 0.4 * mancha);
	ALPHA = clamp(tinte.a + mancha * mancha * 0.25 + borde * 0.45, 0.0, 0.85);
	ROUGHNESS = 0.06 + mancha * 0.35;
	METALLIC = 0.7;
	SPECULAR = 0.9;
}
"""
	for lz: float in LAVAMANOS_Z:
		var cy: float = ESPEJO_Y + ESPEJO_TAM.y / 2.0
		var w: float = ESPEJO_TAM.x
		var h: float = ESPEJO_TAM.y
		_caja_en(nodo, Vector3(0.04, 0.06, w + 0.1), Vector3(X_ESPEJO + 0.015, ESPEJO_Y + h + 0.02, lz), marco)
		_caja_en(nodo, Vector3(0.04, 0.06, w + 0.1), Vector3(X_ESPEJO + 0.015, ESPEJO_Y - 0.02, lz), marco)
		_caja_en(nodo, Vector3(0.04, h + 0.1, 0.06), Vector3(X_ESPEJO + 0.015, cy, lz - w / 2.0 - 0.02), marco)
		_caja_en(nodo, Vector3(0.04, h + 0.1, 0.06), Vector3(X_ESPEJO + 0.015, cy, lz + w / 2.0 + 0.02), marco)
		var vidrio: MeshInstance3D = MeshInstance3D.new()
		var quad: QuadMesh = QuadMesh.new()
		quad.size = ESPEJO_TAM
		vidrio.mesh = quad
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = vidrio_sh
		mat.set_shader_parameter("semilla", lz * 3.17)
		vidrio.material_override = mat
		vidrio.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vidrio.rotation.y = PI / 2.0
		vidrio.position = Vector3(X_ESPEJO + 0.01, cy, lz)
		nodo.add_child(vidrio)


func _lavamanos(z: float) -> void:
	var porcelana: StandardMaterial3D = _mat("porcelana", Color(0.82, 0.86, 0.84), Color.BLACK, 0.0, 0.0, 0.25)
	var metal: StandardMaterial3D = _mat("metal", Color(0.45, 0.47, 0.47), Color.BLACK, 0.0, 0.9, 0.3)
	var oscuro: StandardMaterial3D = _mat("desague", Color(0.2, 0.24, 0.24))
	var x: float = X_ESPEJO + 0.3
	_caja(Vector3(0.52, 0.2, 0.8), Vector3(x, 0.84, z), porcelana)
	_caja(Vector3(0.34, 0.02, 0.6), Vector3(x + 0.02, 0.945, z), oscuro)
	_caja(Vector3(0.1, 0.12, 0.82), Vector3(X_ESPEJO + 0.06, 0.98, z), porcelana)
	_caja(Vector3(0.12, 0.05, 0.05), Vector3(X_ESPEJO + 0.14, 1.06, z), metal)
	_cilindro(0.03, 0.62, Vector3(X_ESPEJO + 0.14, 0.42, z), metal)
	var sifon: MeshInstance3D = _cilindro(0.035, 0.3, Vector3(X_ESPEJO + 0.26, 0.3, z), metal)
	sifon.rotation.z = PI / 2.0
	_forma(Vector3(0.55, 0.95, 0.82), Vector3(x, 0.47, z))


func _cubiculos() -> void:
	var tabique: StandardMaterial3D = _mat("tabique", Color(0.5, 0.55, 0.52), Color.BLACK, 0.0, 0.3, 0.5)
	var puerta_mat: StandardMaterial3D = _mat("puerta", Color(0.44, 0.5, 0.48), Color.BLACK, 0.0, 0.3, 0.5)
	var metal: StandardMaterial3D = _mat("metal", Color(0.45, 0.47, 0.47), Color.BLACK, 0.0, 0.9, 0.3)
	var fondo: float = X_DER - X_PUERTAS
	for tz: float in TABIQUES_Z:
		_caja(Vector3(fondo, 1.85, 0.05), Vector3((X_PUERTAS + X_DER) / 2.0, 0.15 + 0.925, tz), tabique)
		_forma(Vector3(fondo, 1.9, 0.08), Vector3((X_PUERTAS + X_DER) / 2.0, 1.05, tz))
		_caja(Vector3(0.07, 2.05, 0.07), Vector3(X_PUERTAS, 1.025, tz), metal)
	var z0: float = TABIQUES_Z[0]
	var z1: float = TABIQUES_Z[TABIQUES_Z.size() - 1]
	_caja(Vector3(0.07, 0.06, z0 - z1), Vector3(X_PUERTAS, 2.05, (z0 + z1) / 2.0), metal)
	# Estado de cada puerta: cerrada, entreabierta, cerrada, abierta, muy abierta.
	var giros: Array[float] = [0.0, 0.35, 0.0, 1.2, 1.7]
	for i: int in TABIQUES_Z.size() - 1:
		var a: float = TABIQUES_Z[i]
		var b: float = TABIQUES_Z[i + 1]
		var cz: float = (a + b) / 2.0
		var ancho: float = a - b - 0.1
		_inodoro(cz)
		var bisagra: Node3D = Node3D.new()
		bisagra.position = Vector3(X_PUERTAS, 0.0, a - 0.05)
		_sala.add_child(bisagra)
		var hoja: MeshInstance3D = MeshInstance3D.new()
		var caja: BoxMesh = BoxMesh.new()
		caja.size = Vector3(0.04, 1.65, ancho)
		hoja.mesh = caja
		hoja.material_override = puerta_mat
		hoja.position = Vector3(0.0, 1.05, -ancho / 2.0)
		bisagra.add_child(hoja)
		bisagra.rotation.y = -giros[i]
		if giros[i] < 0.1:
			_forma(Vector3(0.06, 1.65, ancho), Vector3(X_PUERTAS, 1.05, cz))


func _inodoro(z: float) -> void:
	var porcelana: StandardMaterial3D = _mat("porcelana", Color(0.82, 0.86, 0.84), Color.BLACK, 0.0, 0.0, 0.25)
	_caja(Vector3(0.18, 0.42, 0.42), Vector3(X_DER - 0.12, 0.55, z), porcelana)
	_cilindro(0.2, 0.4, Vector3(X_DER - 0.48, 0.2, z), porcelana)
	_cilindro(0.22, 0.04, Vector3(X_DER - 0.48, 0.42, z), _mat("tapa", Color(0.25, 0.28, 0.28)))
	_forma(Vector3(0.7, 0.45, 0.45), Vector3(X_DER - 0.38, 0.22, z))


func _fondo() -> void:
	# Rincón final: balde, trapero y una caja de cartón. La pared del fondo es la del punto 5.
	_cilindro(0.24, 0.36, Vector3(-1.7, 0.18, Z_FIN + 0.6), _mat("balde", Color(0.7, 0.55, 0.1)))
	var palo: MeshInstance3D = _cilindro(0.02, 1.4, Vector3(-1.85, 0.75, Z_FIN + 0.45), _mat("palo", Color(0.4, 0.3, 0.2)))
	palo.rotation.x = 0.3
	_forma(Vector3(0.5, 0.4, 0.5), Vector3(-1.7, 0.2, Z_FIN + 0.6))
	_bloque(Vector3(0.6, 0.45, 0.5), Vector3(1.9, 0.225, Z_FIN + 0.5), _mat("carton", Color(0.36, 0.27, 0.17)))
	var aviso: StandardMaterial3D = _mat("aviso", Color(1.0, 0.82, 0.1), Color(0.3, 0.22, 0.0), 0.2)
	for s: float in [-1.0, 1.0]:
		var hoja: MeshInstance3D = _caja(Vector3(0.42, 0.62, 0.02), Vector3(0.9, 0.3, -9.0 + s * 0.1), aviso)
		hoja.rotation.x = s * -0.28
	_forma(Vector3(0.45, 0.65, 0.35), Vector3(0.9, 0.32, -9.0))


func _charcos() -> void:
	var agua: StandardMaterial3D = _mat("agua", Color(0.2, 0.27, 0.27), Color(0.03, 0.06, 0.06), 0.4, 0.2, 0.12)
	for datos: Array in [[Vector3(-0.6, 0.0, -6.2), Vector2(1.6, 2.4)], [Vector3(0.2, 0.0, -13.0), Vector2(1.4, 1.8)], [Vector3(-1.2, 0.0, -16.2), Vector2(1.2, 1.4)]]:
		var c: Vector3 = datos[0]
		var t: Vector2 = datos[1]
		var m: MeshInstance3D = MeshInstance3D.new()
		var cil: CylinderMesh = CylinderMesh.new()
		cil.top_radius = 0.5
		cil.bottom_radius = 0.5
		cil.height = 0.01
		cil.radial_segments = 20
		m.mesh = cil
		m.material_override = agua
		m.scale = Vector3(t.x, 1.0, t.y)
		m.position = c + Vector3(0, 0.006, 0)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sala.add_child(m)


func _luces() -> void:
	# Paneles en el techo, cada uno más débil; el penúltimo falla y el último está muerto.
	for i: int in LUCES_Z.size():
		var z: float = LUCES_Z[i]
		var energia: float = LUCES_ENERGIA[i]
		var muerta: bool = energia <= 0.0
		_caja(Vector3(0.7, 0.06, 1.4), Vector3(0.0, ALTO - 0.03, z), _mat("marco_panel", Color(0.12, 0.13, 0.13)))
		var panel_mat: StandardMaterial3D = StandardMaterial3D.new()
		panel_mat.albedo_color = VERDE if not muerta else Color(0.25, 0.27, 0.26)
		if not muerta:
			panel_mat.emission_enabled = true
			panel_mat.emission = VERDE
			panel_mat.emission_energy_multiplier = 3.2 * clampf(energia / 1.7, 0.3, 1.0)
		var panel: MeshInstance3D = _caja(Vector3(0.55, 0.02, 1.25), Vector3(0.0, ALTO - 0.065, z), panel_mat)
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if muerta:
			continue
		var luz: OmniLight3D = OmniLight3D.new()
		luz.name = "LuzBano%d" % i
		luz.light_color = VERDE
		luz.light_energy = energia
		luz.light_specular = 0.4
		luz.omni_range = 7.0
		luz.omni_attenuation = 1.5
		luz.shadow_enabled = i == 1
		luz.position = Vector3(0.0, ALTO - 0.35, z)
		luz.set_script(LUZ_PARPADEANTE)
		luz.set("energia_base", energia)
		luz.set("amplitud", LUCES_FALLA[i])
		luz.set("velocidad", 2.0 + LUCES_FALLA[i] * 4.0)
		luz.set("semilla", 70 + i)
		luz.set("tubo", panel)
		luz.set("emision_max", 3.2 * clampf(energia / 1.7, 0.3, 1.0))
		_sala.add_child(luz)
	var roja: OmniLight3D = OmniLight3D.new()
	roja.name = "LuzEmergencia"
	roja.light_color = Color(1.0, 0.12, 0.1)
	roja.light_energy = 0.45
	roja.light_specular = 0.0
	roja.omni_range = 4.0
	roja.omni_attenuation = 1.8
	roja.position = Vector3(0.0, 3.0, Z_FIN + 0.5)
	_sala.add_child(roja)
	_esfera(0.06, Vector3(0.0, 3.1, Z_FIN + 0.05), _mat("piloto_rojo", Color(1, 0.15, 0.1), Color(1, 0.15, 0.1), 3.0))


## Copia espejada de "Sala" detrás del muro de los espejos (solo imagen, sin choques).
func _reflejar_sala() -> void:
	var copia: Node3D = _sala.duplicate(Node.DUPLICATE_SCRIPTS) as Node3D
	copia.name = "SalaReflejada"
	add_child(copia)
	copia.transform = Transform3D(Basis.from_scale(Vector3(-1.0, 1.0, 1.0)), Vector3(2.0 * X_ESPEJO, 0.0, 0.0))
	var quitar: Array[Node] = []
	for n: Node in copia.find_children("*", "", true, false):
		if n is CollisionObject3D or n is CollisionShape3D:
			quitar.append(n)
		elif n is Light3D:
			var luz: Light3D = n as Light3D
			luz.light_cull_mask = 1 << (CAPA_REFLEJO - 1)
			luz.shadow_enabled = false
			# La luz que parpadea debe controlar los paneles de la copia, no los originales.
			if luz.get_script() != null:
				var original: Node = _sala.get_node_or_null(copia.get_path_to(luz))
				if original != null:
					for prop: String in ["tubo", "cono"]:
						var obj: Node = original.get(prop) as Node
						luz.set(prop, copia.get_node_or_null(_sala.get_path_to(obj)) if obj != null else null)
		elif n is VisualInstance3D:
			(n as VisualInstance3D).layers = 1 << (CAPA_REFLEJO - 1)
	for n: Node in quitar:
		if is_instance_valid(n) and n.get_parent() != null:
			n.get_parent().remove_child(n)
			n.free()
	# Las luces de verdad no iluminan la copia (cada lado tiene las suyas).
	for n: Node in _sala.find_children("*", "Light3D", true, false):
		(n as Light3D).light_cull_mask = 1


# ════════════════════════════════════════════════════════════════
#  Ayudantes
# ════════════════════════════════════════════════════════════════

func _azulejo(clave: String, c: Color, j: Color, tam: Vector2, mugre: float) -> ShaderMaterial:
	if _mats.has(clave):
		return _mats[clave]
	var sh: Shader = Shader.new()
	sh.code = CODIGO_AZULEJO
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("color_a", c)
	m.set_shader_parameter("junta", j)
	m.set_shader_parameter("tamano", tam)
	m.set_shader_parameter("mugre", mugre)
	_mats[clave] = m
	return m


func _mat(clave: String, color: Color, emision: Color = Color.BLACK, energia: float = 0.0, metal: float = 0.0, rugosidad: float = 0.7) -> StandardMaterial3D:
	if _mats.has(clave):
		return _mats[clave]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rugosidad
	if energia > 0.0:
		m.emission_enabled = true
		m.emission = emision
		m.emission_energy_multiplier = energia
	_mats[clave] = m
	return m


func _caja(tam: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	return _caja_en(_sala, tam, pos, mat)


func _caja_en(padre: Node3D, tam: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var b: BoxMesh = BoxMesh.new()
	b.size = tam
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	padre.add_child(mi)
	return mi


func _bloque(tam: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = _caja(tam, pos, mat)
	_forma(tam, pos)
	return mi


func _forma(tam: Vector3, pos: Vector3) -> CollisionShape3D:
	var c: CollisionShape3D = CollisionShape3D.new()
	var b: BoxShape3D = BoxShape3D.new()
	b.size = tam
	c.shape = b
	c.position = pos
	_choques.add_child(c)
	return c


func _cilindro(radio: float, alto: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = radio
	c.bottom_radius = radio
	c.height = alto
	c.radial_segments = 16
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	_sala.add_child(mi)
	return mi


func _esfera(radio: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var e: SphereMesh = SphereMesh.new()
	e.radius = radio
	e.height = radio * 2.0
	e.radial_segments = 12
	e.rings = 6
	mi.mesh = e
	mi.material_override = mat
	mi.position = pos
	_sala.add_child(mi)
	return mi
