class_name ReflejoEspejo
extends Node3D
## Reflejo de la gata en los espejos.
##
## Los espejos son huecos en un muro delgado; detrás hay una copia reflejada de la sala.
## Este nodo pone una copia de la gata en la posición simétrica respecto al plano del
## espejo, así que a través del hueco se ve justo donde estaría su reflejo (vale para
## cualquier cámara, también en perspectiva).
##
## La copia NO es fiel: a medida que la gata avanza se deforma (shaders/reflejo_distorsionado):
## se estira, ondula, se corta en franjas, aparece doble y los ojos se le encienden.
## Además se va retrasando y a veces se queda quieta mirándote.

## Eje normal del espejo: "x" (espejo en una pared lateral) o "z" (pared del fondo).
@export_enum("x", "z") var eje: String = "x"
@export var plano: float = -2.5
## Tramo (en el otro eje horizontal) con espejos; "hasta" es el fondo.
@export var desde: float = 2.0
@export var hasta: float = -12.0
@export var tinte: Color = Color(0.66, 0.82, 0.8)
@export var rapidez_inicio: float = 30.0   # seguimiento al entrar (sin retraso)
@export var rapidez_final: float = 3.0     # al fondo: se queda atrás
## Curva de deformación: 0 al entrar, 1 al fondo de los espejos.
@export var distorsion_inicio: float = 0.0
@export var distorsion_final: float = 1.0

const SHADER: Shader = preload("res://shaders/reflejo_distorsionado.gdshader")

var _jugador: Node3D = null
var _sprite: AnimatedSprite3D = null
var _copia: MeshInstance3D = null
var _quad: QuadMesh = null
var _mat: ShaderMaterial = null
var _anim: StringName = &""
var _cuadro: int = 0
var _congelado: float = 0.0
var _espera_susto: float = 5.0
var _tiempo: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	top_level = true
	_rng.randomize()
	_buscar.call_deferred()


func _buscar() -> void:
	_jugador = get_tree().get_first_node_in_group(Grupos.JUGADOR) as Node3D
	if _jugador == null:
		return
	_sprite = _jugador.get_node_or_null("Sprite") as AnimatedSprite3D
	if _sprite == null:
		return
	_quad = QuadMesh.new()
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_copia = MeshInstance3D.new()
	_copia.name = "CopiaReflejo"
	_copia.mesh = _quad
	_copia.material_override = _mat
	_copia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_copia.visible = false
	add_child(_copia)


func _a_lo_largo(p: Vector3) -> float:
	return p.z if eje == "x" else p.x


## 0 al comienzo de los espejos, 1 al fondo.
func profundidad() -> float:
	if _jugador == null:
		return 0.0
	return clampf((desde - _a_lo_largo(_jugador.global_position)) / maxf(absf(desde - hasta), 0.1), 0.0, 1.0)


func _process(delta: float) -> void:
	if _copia == null or not is_instance_valid(_sprite):
		return
	_tiempo += delta
	var p: Vector3 = _sprite.global_position
	var d: float = (p.x if eje == "x" else p.z) - plano
	_copia.visible = d > 0.0 and _sprite.is_visible_in_tree()
	if not _copia.visible:
		_congelado = 0.0
		return
	var t: float = profundidad()
	var meta: Vector3 = Vector3(2.0 * plano - p.x, p.y, p.z) if eje == "x" else Vector3(p.x, p.y, 2.0 * plano - p.z)
	var deformacion: float = lerpf(distorsion_inicio, distorsion_final, t * t * (3.0 - 2.0 * t))
	# Susto: pasada la mitad, a veces deja de imitarla y se queda mirando.
	if t > 0.5:
		_espera_susto -= delta
		if _espera_susto <= 0.0 and _congelado <= 0.0:
			_congelado = _rng.randf_range(1.0, 1.8)
			_espera_susto = _rng.randf_range(4.0, 8.0)
	if _congelado > 0.0:
		_congelado -= delta
		_poner_cuadro(&"idle_frente", int(_tiempo * 2.0) % 2, false)
		deformacion = minf(deformacion + 0.25, 1.0)
	else:
		var rapidez: float = lerpf(rapidez_inicio, rapidez_final, t * t)
		if _copia.global_position.distance_to(meta) > 3.0:
			_copia.global_position = meta
		else:
			_copia.global_position = _copia.global_position.lerp(meta, 1.0 - exp(-rapidez * delta))
		_poner_cuadro(_anim_reflejada(_sprite.animation), _sprite.frame, _sprite.flip_h)
	# Mirar siempre a la cámara (como el sprite real, girando solo en Y).
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		var hacia: Vector3 = cam.global_position - _copia.global_position
		hacia.y = 0.0
		if hacia.length_squared() > 0.0001:
			_copia.global_basis = Basis.looking_at(-hacia.normalized()).scaled(Vector3(1.0 - 0.12 * deformacion, 1.0 + 0.3 * deformacion, 1.0))
	_mat.set_shader_parameter("distorsion", deformacion)
	_mat.set_shader_parameter("tiempo", _tiempo)
	_mat.set_shader_parameter("tinte", tinte.darkened(0.1 + 0.35 * t))


func _poner_cuadro(anim: StringName, cuadro: int, voltear: bool) -> void:
	var marcos: SpriteFrames = _sprite.sprite_frames
	if not marcos.has_animation(anim):
		anim = _sprite.animation
	cuadro = clampi(cuadro, 0, marcos.get_frame_count(anim) - 1)
	if anim != _anim or cuadro != _cuadro:
		_anim = anim
		_cuadro = cuadro
		var tex: Texture2D = marcos.get_frame_texture(anim, cuadro)
		if tex != null:
			_mat.set_shader_parameter("cuadro", tex)
			_quad.size = Vector2(tex.get_width(), tex.get_height()) * _sprite.pixel_size * _sprite.scale.x
			_quad.center_offset = Vector3(_sprite.offset.x, _sprite.offset.y, 0.0) * _sprite.pixel_size
	_mat.set_shader_parameter("voltear", 1.0 if voltear else 0.0)


## Espejo lateral (eje x): izquierda <-> derecha. Espejo de fondo (eje z): frente <-> espalda.
func _anim_reflejada(nombre: StringName) -> StringName:
	var texto: String = String(nombre)
	var pares: Array = [["_derecha", "_izquierda"], ["_izquierda", "_derecha"]] if eje == "x" else [["_frente", "_espalda"], ["_espalda", "_frente"]]
	var cambiado: String = texto
	for par: Array in pares:
		if texto.ends_with(par[0]):
			cambiado = texto.trim_suffix(par[0]) + par[1]
			break
	if _sprite.sprite_frames.has_animation(cambiado):
		return StringName(cambiado)
	return nombre
