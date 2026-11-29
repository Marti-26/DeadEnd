class_name HojasViento
extends Node3D

const MAXIMO: int = 80
const GRAVEDAD: float = 2.2
const VELOCIDAD_MINIMA: float = 9.0
const MEDIO_LARGO_TREN: float = 12.0
const MEDIO_ANCHO_TREN: float = 1.5
const RADIO_VISTA: float = 15.0
const COLORES: Array[Color] = [
	Color(0.62, 0.42, 0.16),
	Color(0.48, 0.3, 0.12),
	Color(0.7, 0.55, 0.22),
	Color(0.42, 0.45, 0.2),
	Color(0.55, 0.22, 0.1),
]
const SHADER_HOJA: String = """
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
uniform vec4 color : source_color = vec4(0.6, 0.4, 0.15, 1.0);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float ancho = 0.9 * pow(max(1.0 - p.x * p.x, 0.0), 0.75);
	float forma = step(abs(p.y), ancho);
	float tallo = step(0.78, p.x) * step(abs(p.y), 0.05);
	float vena = 1.0 - smoothstep(0.0, 0.07, abs(p.y));
	float borde = smoothstep(0.0, 0.25, ancho - abs(p.y));
	ALBEDO = color.rgb * (0.78 + 0.22 * borde) * (1.0 - 0.3 * vena);
	ALPHA = max(forma, tallo);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.92;
}
"""

var _metro: Node3D = null
var _hojas: Array[Dictionary] = []
var _materiales: Array[ShaderMaterial] = []
var _malla: QuadMesh = null
var _x_antes: float = NAN
var _acumulado: float = 0.0
var _tiempo: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_metro = get_parent() as Node3D
	top_level = true
	global_transform = Transform3D.IDENTITY
	_rng.randomize()
	var sombreado: Shader = Shader.new()
	sombreado.code = SHADER_HOJA
	for c: Color in COLORES:
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = sombreado
		mat.set_shader_parameter("color", c)
		_materiales.append(mat)
	_malla = QuadMesh.new()
	_malla.size = Vector2(0.17, 0.11)


func _process(delta: float) -> void:
	if delta <= 0.0 or _metro == null:
		return
	_tiempo += delta
	var tren: Node3D = _metro.get("tren") as Node3D
	if tren == null:
		return
	var x: float = tren.global_position.x
	var v: float = 0.0
	if not is_nan(_x_antes) and absf(x - _x_antes) < 5.0:
		v = (x - _x_antes) / delta
	_x_antes = x
	var rapidez: float = absf(v)
	if rapidez >= VELOCIDAD_MINIMA:
		_acumulado += delta * clampf(rapidez * 1.5, 0.0, 42.0)
		while _acumulado >= 1.0:
			_acumulado -= 1.0
			_soltar(x, v)
	_mover(delta, x, v)


func _centro_vista() -> float:
	var camara: Camera3D = get_viewport().get_camera_3d()
	return camara.global_position.x if camara != null else _metro.global_position.x


func _limite_z() -> float:
	return _metro.global_position.z - MEDIO_ANCHO_TREN - 0.12


func _suelo() -> float:
	return _metro.global_position.y + 0.012


func _soltar(x_tren: float, v: float) -> void:
	var cx: float = _centro_vista()
	var desde: float = maxf(x_tren - MEDIO_LARGO_TREN - 3.0, cx - RADIO_VISTA)
	var hasta: float = minf(x_tren + MEDIO_LARGO_TREN + 3.0, cx + RADIO_VISTA)
	if desde >= hasta:
		return
	var hoja: Dictionary
	if _hojas.size() >= MAXIMO:
		hoja = _hojas.pop_front()
	else:
		var nodo: MeshInstance3D = MeshInstance3D.new()
		nodo.mesh = _malla
		nodo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(nodo)
		hoja = {"nodo": nodo}
	var malla: MeshInstance3D = hoja["nodo"]
	malla.material_override = _materiales[_rng.randi() % _materiales.size()]
	var tam: float = _rng.randf_range(0.75, 1.25)
	hoja["tam"] = tam
	malla.scale = Vector3.ONE * tam
	malla.visible = true
	var z: float = _limite_z() - _rng.randf_range(0.05, 2.4)
	var y: float = _suelo() + (_rng.randf_range(0.0, 0.15) if _rng.randf() < 0.7 else _rng.randf_range(0.3, 1.4))
	malla.global_position = Vector3(_rng.randf_range(desde, hasta), y, z)
	malla.basis = Basis.from_euler(Vector3(_rng.randf_range(-PI, PI), _rng.randf_range(-PI, PI), _rng.randf_range(-PI, PI))).scaled(Vector3.ONE * tam)
	hoja["vel"] = Vector3(v * _rng.randf_range(0.25, 0.6), _rng.randf_range(1.2, 3.2), _rng.randf_range(-0.9, 0.4))
	hoja["eje"] = Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)).normalized()
	hoja["giro"] = _rng.randf_range(4.0, 11.0)
	hoja["fase"] = _rng.randf_range(0.0, TAU)
	hoja["vida"] = 0.0
	hoja["duracion"] = _rng.randf_range(5.0, 8.5)
	hoja["suelo"] = false
	_hojas.append(hoja)


func _mover(delta: float, x_tren: float, v: float) -> void:
	var rapidez: float = absf(v)
	var cx: float = _centro_vista()
	var limite: float = _limite_z()
	var suelo: float = _suelo()
	var quitar: Array[Dictionary] = []
	for hoja: Dictionary in _hojas:
		var malla: MeshInstance3D = hoja["nodo"]
		hoja["vida"] = float(hoja["vida"]) + delta
		var pos: Vector3 = malla.global_position
		var vel: Vector3 = hoja["vel"]
		var cerca: bool = rapidez > 4.0 and absf(pos.x - x_tren) < MEDIO_LARGO_TREN + 4.0
		if bool(hoja["suelo"]):
			if cerca and rapidez >= VELOCIDAD_MINIMA and _rng.randf() < delta * 3.0:
				hoja["suelo"] = false
				vel = Vector3(v * _rng.randf_range(0.2, 0.5), _rng.randf_range(1.0, 2.4), _rng.randf_range(-0.6, 0.2))
		else:
			if cerca:
				vel.x = lerpf(vel.x, v * 0.55, 1.0 - exp(-1.4 * delta))
				vel.y += 1.1 * delta
			vel.y -= GRAVEDAD * delta
			vel *= exp(-0.85 * delta)
			var aleteo: float = sin(_tiempo * 5.5 + float(hoja["fase"]))
			pos += vel * delta + Vector3(aleteo * 0.5, absf(aleteo) * 0.25, cos(_tiempo * 4.0 + float(hoja["fase"])) * 0.3) * delta
			if pos.z > limite:
				pos.z = limite
				vel.z = -absf(vel.z) * 0.4
			malla.global_position = pos
			malla.rotate(hoja["eje"], float(hoja["giro"]) * delta)
			if pos.y <= suelo and vel.y < 0.0:
				pos.y = suelo
				malla.global_position = pos
				hoja["suelo"] = true
				malla.basis = Basis(Vector3.UP, _rng.randf_range(-PI, PI)) * Basis(Vector3.RIGHT, -PI * 0.5)
				malla.scale = Vector3.ONE * float(hoja["tam"])
		hoja["vel"] = vel
		var restante: float = float(hoja["duracion"]) - float(hoja["vida"])
		if restante < 0.6:
			malla.scale = Vector3.ONE * float(hoja["tam"]) * maxf(restante / 0.6, 0.0)
		if restante <= 0.0 or absf(pos.x - cx) > 40.0:
			quitar.append(hoja)
	for hoja: Dictionary in quitar:
		_hojas.erase(hoja)
		(hoja["nodo"] as Node).queue_free()
