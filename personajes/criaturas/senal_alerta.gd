class_name SenalAlerta
extends Node3D

const FUENTE: String = "res://assets/font/Silkscreen/Silkscreen-Regular.ttf"
const AMBAR: Color = Color(1.0, 0.72, 0.2)
const ROJO: Color = Color(1.0, 0.12, 0.1)
const SHADER_ANILLO: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled, blend_mix;
uniform float progreso = 0.0;
uniform vec4 color : source_color = vec4(1.0, 0.72, 0.2, 1.0);
uniform float alfa = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p);
	float aro = smoothstep(0.46, 0.44, r) * smoothstep(0.38, 0.4, r);
	float halo = smoothstep(0.5, 0.42, r) * smoothstep(0.33, 0.41, r);
	float angulo = fract(atan(p.x, p.y) / 6.28318 + 0.5);
	float segmento = fract(angulo * 16.0);
	float corte = smoothstep(0.0, 0.08, segmento) * smoothstep(1.0, 0.92, segmento);
	float lleno = step(angulo, progreso);
	float pista = aro * corte * 0.18;
	float brillo = aro * corte * lleno;
	ALBEDO = color.rgb * (1.0 + brillo * 0.6);
	ALPHA = (max(pista, brillo) + halo * lleno * 0.25) * alfa;
}
"""
const SHADER_VINETA: String = """
shader_type canvas_item;
uniform float fuerza = 0.0;
void fragment() {
	vec2 p = UV - 0.5;
	float d = length(p * vec2(1.0, 0.8));
	float borde = smoothstep(0.32, 0.72, d);
	COLOR = vec4(0.75, 0.02, 0.04, borde * fuerza);
}
"""

var altura: float = 4.0
var _sprite: Node3D = null
var _anillo: MeshInstance3D = null
var _mat_anillo: ShaderMaterial = null
var _simbolo: Label3D = null
var _halo: Label3D = null
var _luz: OmniLight3D = null
var _modo: String = ""
var _sospecha: float = 0.0
var _tiempo: float = 0.0
var _pop: Tween = null


func configurar(sprite: Node3D, alto: float) -> void:
	_sprite = sprite
	altura = alto
	position = Vector3(0.0, altura, 0.0)


func _ready() -> void:
	var sombreador: Shader = Shader.new()
	sombreador.code = SHADER_ANILLO
	_mat_anillo = ShaderMaterial.new()
	_mat_anillo.shader = sombreador
	_mat_anillo.render_priority = 10
	_anillo = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.1, 1.1)
	_anillo.mesh = quad
	_anillo.material_override = _mat_anillo
	_anillo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_anillo)
	var fuente: Font = load(FUENTE) as Font
	_simbolo = Label3D.new()
	_simbolo.font = fuente
	_simbolo.font_size = 96
	_simbolo.pixel_size = 0.0085
	_simbolo.outline_size = 0
	_simbolo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_simbolo.no_depth_test = true
	_simbolo.shaded = false
	_simbolo.render_priority = 12
	_simbolo.visible = false
	add_child(_simbolo)
	_halo = Label3D.new()
	_halo.font = fuente
	_halo.font_size = 96
	_halo.pixel_size = 0.0085
	_halo.outline_size = 26
	_halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_halo.no_depth_test = true
	_halo.shaded = false
	_halo.render_priority = 11
	_halo.outline_render_priority = 10
	_simbolo.add_child(_halo)
	_luz = OmniLight3D.new()
	_luz.light_color = ROJO
	_luz.light_energy = 0.0
	_luz.omni_range = 3.5
	_luz.shadow_enabled = false
	add_child(_luz)
	_luz.position = Vector3(0.0, -altura * 0.5, 0.4)


func sospecha(valor: float) -> void:
	_sospecha = clampf(valor, 0.0, 1.0)


func modo(nuevo: String) -> void:
	if nuevo == _modo:
		return
	_modo = nuevo
	if _modo == "":
		_simbolo.visible = false
		return
	_simbolo.text = _modo
	_pintar_simbolo(ROJO if _modo == "!" else AMBAR)
	_simbolo.visible = true
	_saltar_simbolo(1.0 if _modo == "!" else 0.8)


func alertar() -> void:
	modo("!")
	_saltar_simbolo(1.0)
	if _sprite != null:
		var destello: Tween = create_tween()
		destello.tween_property(_sprite, "modulate", Color(2.2, 0.45, 0.45), 0.08)
		destello.tween_property(_sprite, "modulate", Color.WHITE, 0.45)
		var base: Vector3 = _sprite.scale
		var golpe: Tween = create_tween()
		golpe.tween_property(_sprite, "scale", Vector3(base.x * 1.12, base.y * 0.9, base.z), 0.07)
		golpe.tween_property(_sprite, "scale", base, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pulso_pantalla()


func _saltar_simbolo(intensidad: float) -> void:
	if _pop != null and _pop.is_valid():
		_pop.kill()
	_simbolo.scale = Vector3.ONE * 0.2
	_pop = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop.tween_property(_simbolo, "scale", Vector3.ONE * (1.0 + 0.45 * intensidad), 0.16)
	_pop.tween_property(_simbolo, "scale", Vector3.ONE, 0.2)


func _process(delta: float) -> void:
	_tiempo += delta
	var mostrar_anillo: bool = _sospecha > 0.01 and _modo != "!"
	var alfa_actual: float = float(_mat_anillo.get_shader_parameter("alfa")) if _mat_anillo.get_shader_parameter("alfa") != null else 0.0
	var alfa: float = move_toward(alfa_actual, 1.0 if mostrar_anillo else 0.0, delta * 6.0)
	_mat_anillo.set_shader_parameter("alfa", alfa)
	_mat_anillo.set_shader_parameter("progreso", _sospecha)
	_mat_anillo.set_shader_parameter("color", AMBAR.lerp(ROJO, _sospecha))
	_anillo.visible = alfa > 0.01
	if mostrar_anillo and _modo == "":
		_simbolo.text = "?"
		_pintar_simbolo(AMBAR.lerp(ROJO, _sospecha))
		_simbolo.visible = true
		_simbolo.scale = Vector3.ONE * (0.8 + 0.25 * _sospecha + 0.05 * sin(_tiempo * 12.0) * _sospecha)
	elif _modo == "" and _simbolo.visible and (_pop == null or not _pop.is_running()):
		_simbolo.visible = false
	if _modo == "!":
		_simbolo.position = Vector3(randf_range(-0.03, 0.03), randf_range(-0.03, 0.03), 0.0)
		_luz.light_energy = 0.9 + 0.5 * sin(_tiempo * 10.0)
	else:
		_simbolo.position = Vector3.ZERO
		_luz.light_energy = move_toward(_luz.light_energy, 0.4 * _sospecha, delta * 3.0)


func _pulso_pantalla() -> void:
	var raiz: Node = get_tree().root
	var capa: CanvasLayer = raiz.get_node_or_null("VinetaAlerta") as CanvasLayer
	if capa == null:
		capa = CanvasLayer.new()
		capa.name = "VinetaAlerta"
		capa.layer = 7
		raiz.add_child(capa)
		var rect: ColorRect = ColorRect.new()
		rect.name = "Rect"
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sombreador: Shader = Shader.new()
		sombreador.code = SHADER_VINETA
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = sombreador
		rect.material = mat
		capa.add_child(rect)
	var rect_vineta: ColorRect = capa.get_node("Rect") as ColorRect
	var material: ShaderMaterial = rect_vineta.material as ShaderMaterial
	var pulso: Tween = capa.create_tween()
	pulso.tween_method(func(v: float) -> void: material.set_shader_parameter("fuerza", v), 0.0, 0.55, 0.12)
	pulso.tween_method(func(v: float) -> void: material.set_shader_parameter("fuerza", v), 0.55, 0.0, 0.7)


func _pintar_simbolo(color: Color) -> void:
	_simbolo.modulate = color
	_halo.text = _simbolo.text
	_halo.modulate = Color(color.r, color.g, color.b, 0.15)
	_halo.outline_modulate = Color(color.r, color.g, color.b, 0.22)
