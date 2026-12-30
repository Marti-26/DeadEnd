class_name EstacionCarga
extends StaticBody3D

@export var carga: float = 100.0
@export var tiempo_carga: float = 0.8
@export var punto_guardado: String = "PuntoGuardado"
@export var pantalla: MeshInstance3D
@export var aviso: Label3D
## 1 = estación de la Línea 1 (segundo piso), 2 = Galería. Cada una se agota por separado.
@export var id_estacion: int = 1

var _mat: StandardMaterial3D
var usada: bool = false

const VERDE: Color = Color(0.45, 1.0, 0.75)
const AMBAR: Color = Color(1.0, 0.72, 0.35)
const MAGENTA: Color = Color(0.9, 0.35, 0.6)
const ROSA_PILOTO: Color = Color(1.0, 0.42, 0.7)

var _luz: OmniLight3D = null
var _energia_luz: float = 1.2
var _mat_neon: StandardMaterial3D = null
var _mat_barra: StandardMaterial3D = null
var _barra: MeshInstance3D = null
var _texto_carga: Label3D = null
var _pilotos: Array[StandardMaterial3D] = []
var _interactuar: Node = null
var _destello: float = 0.0
var _tiempo: float = 0.0
var _progreso_visual: float = 0.0
var _chispas: CPUParticles3D = null
@onready var sonido_recarga: AudioStreamPlayer3D = $SonidoRecarga


func _ready() -> void:
	add_to_group(Grupos.INTERACTIVOS)
	if pantalla != null:
		_mat = pantalla.get_active_material(0).duplicate() as StandardMaterial3D
		pantalla.material_override = _mat
	if aviso != null:
		aviso.visible = false
	if Partida != null and Partida.estacion_carga_usada(id_estacion):
		usada = true
	_decorar()
	_pintar()

#metodos para informar si se puede interactuar con la estacion de carga
func puede_usar(jugador: Personaje) -> bool:
	if jugador == null or not jugador.tiene_celular:
		return false
	if usada or (Partida != null and Partida.estacion_carga_usada(id_estacion)):
		return false
	if jugador.bateria >= carga:
		return false
	return true

func esta_agotada() -> bool:
	return usada or (Partida != null and Partida.estacion_carga_usada(id_estacion))


func rechazar_uso() -> void:
	var pj: Personaje = get_tree().get_first_node_in_group(Grupos.JUGADOR) as Personaje
	if pj != null and not pj.tiene_celular:
		_mostrar("SIN CELULAR")
		Dialogo.obtener(get_tree()).mostrar(
			"ESTACIÓN DE CARGA",
			"Necesitas el celular para recargar la batería.",
			3.5, false, null, &"default", false
		)
		return

	if usada or (Partida != null and Partida.estacion_carga_usada(id_estacion)):
		_mostrar("AGOTADA")
		Dialogo.obtener(get_tree()).mostrar(
			"ESTACIÓN DE CARGA",
			"Esta estación ya no tiene energía disponible.",
			3.5, false, null, &"default", false
		)
		return

	if pj != null and pj.bateria >= carga:
		_mostrar("BATERÍA LLENA")
		Dialogo.obtener(get_tree()).mostrar(
			"ESTACIÓN DE CARGA",
			"La batería del celular ya está al 100%.",
			3.5, false, null, &"default", false
		)
		return

func usar() -> void:
	var pj: Personaje = get_tree().get_first_node_in_group(Grupos.JUGADOR) as Personaje
	if pj != null:
		if not pj.tiene_celular or usada or pj.bateria >= carga:
			return
		pj.bateria = carga
		Partida.bateria = carga
		usada = true
		if Partida != null:
			Partida.marcar_estacion_carga(id_estacion)
			Partida.guardar_estado_personaje(pj)
		# Sonido al recargar la batería
		sonido_recarga.stop()
		sonido_recarga.play()
		print("estación de carga: batería al ", carga, " %")
		_celebrar()
	Partida.guardar(punto_guardado)
	_pintar()
	_mostrar("GUARDADO")



func _pintar() -> void:
	if _mat == null:
		return
	var rotulo: Label3D = get_node_or_null("Rotulo") as Label3D
	if usada or (Partida != null and Partida.estacion_carga_usada(id_estacion)):
		_mat.emission = Color(0.9, 0.35, 0.6)
		_mat.emission_energy_multiplier = 0.8
		if rotulo != null:
			rotulo.modulate = Color(0.9, 0.35, 0.6)
	else:
		_mat.emission = Color(0.45, 1.0, 0.75)
		_mat.emission_energy_multiplier = 2.0
		if rotulo != null:
			rotulo.modulate = Color(0.6, 1.6, 1.15)


func _mostrar(texto: String) -> void:
	if aviso == null:
		return
	var rotulo: Label3D = get_node_or_null("Rotulo") as Label3D
	if rotulo != null:
		rotulo.visible = false
	aviso.text = texto
	aviso.visible = true
	await get_tree().create_timer(2.0).timeout
	aviso.visible = false
	if rotulo != null:
		rotulo.visible = true


func _decorar() -> void:
	_luz = get_node_or_null("Luz") as OmniLight3D
	if _luz != null:
		_energia_luz = _luz.light_energy
	var oscuro: StandardMaterial3D = StandardMaterial3D.new()
	oscuro.albedo_color = Color(0.07, 0.09, 0.1)
	oscuro.metallic = 0.5
	oscuro.roughness = 0.4
	_mat_neon = StandardMaterial3D.new()
	_mat_neon.albedo_color = VERDE
	_mat_neon.emission_enabled = true
	_mat_neon.emission = VERDE
	_mat_neon.emission_energy_multiplier = 1.6
	_mat_barra = StandardMaterial3D.new()
	_mat_barra.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_barra.albedo_color = AMBAR
	var fondo_barra: StandardMaterial3D = StandardMaterial3D.new()
	fondo_barra.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fondo_barra.albedo_color = Color(0.03, 0.06, 0.06)
	_pieza(Vector3(1.5, 0.08, 0.7), Vector3(0.0, 0.04, 0.0), oscuro)
	_pieza(Vector3(1.48, 0.07, 0.66), Vector3(0.0, 1.735, 0.0), oscuro)
	_pieza(Vector3(1.1, 0.45, 0.02), Vector3(0.0, 1.45, 0.3), oscuro)
	for lado: float in [-1.0, 1.0]:
		_pieza(Vector3(0.025, 1.45, 0.02), Vector3(0.665 * lado, 0.86, 0.305), _mat_neon)
	_pieza(Vector3(0.24, 0.1, 0.06), Vector3(0.45, 1.13, 0.33), oscuro)
	_pieza(Vector3(0.13, 0.016, 0.01), Vector3(0.45, 1.13, 0.364), _mat_neon)
	_pieza(Vector3(0.82, 0.06, 0.004), Vector3(0.0, 1.37, 0.328), fondo_barra)
	_barra = _pieza(Vector3(0.8, 0.045, 0.004), Vector3(0.0, 1.37, 0.331), _mat_barra)
	_barra.scale.x = 0.001
	_texto_carga = Label3D.new()
	_texto_carga.font_size = 36
	_texto_carga.pixel_size = 0.004
	_texto_carga.position = Vector3(0.0, 1.5, 0.332)
	_texto_carga.outline_size = 0
	_texto_carga.text = ""
	if aviso != null and aviso.font != null:
		_texto_carga.font = aviso.font
	add_child(_texto_carga)
	for hijo: Node in get_children():
		if hijo is MeshInstance3D and str(hijo.name).begins_with("Piloto"):
			var piloto: MeshInstance3D = hijo as MeshInstance3D
			var original: Material = piloto.get_surface_override_material(0)
			var copia: StandardMaterial3D = (original.duplicate() if original is StandardMaterial3D else StandardMaterial3D.new()) as StandardMaterial3D
			copia.emission_enabled = true
			piloto.set_surface_override_material(0, copia)
			_pilotos.append(copia)
	_chispas = CPUParticles3D.new()
	var mat_chispa: StandardMaterial3D = StandardMaterial3D.new()
	mat_chispa.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_chispa.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat_chispa.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_chispa.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat_chispa.vertex_color_use_as_albedo = true
	var punto: QuadMesh = QuadMesh.new()
	punto.size = Vector2(0.04, 0.04)
	punto.material = mat_chispa
	_chispas.mesh = punto
	_chispas.emitting = false
	_chispas.one_shot = true
	_chispas.amount = 28
	_chispas.lifetime = 0.9
	_chispas.explosiveness = 0.9
	_chispas.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_chispas.emission_box_extents = Vector3(0.5, 0.15, 0.02)
	_chispas.direction = Vector3(0.0, 0.4, 1.0)
	_chispas.spread = 50.0
	_chispas.initial_velocity_min = 0.6
	_chispas.initial_velocity_max = 1.4
	_chispas.gravity = Vector3(0.0, -2.0, 0.0)
	var rampa: Gradient = Gradient.new()
	rampa.set_color(0, Color(0.8, 1.0, 0.9, 1.0))
	rampa.set_color(1, Color(0.45, 1.0, 0.75, 0.0))
	_chispas.color_ramp = rampa
	_chispas.position = Vector3(0.0, 1.45, 0.36)
	add_child(_chispas)


func _pieza(tam: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var malla: MeshInstance3D = MeshInstance3D.new()
	var caja: BoxMesh = BoxMesh.new()
	caja.size = tam
	malla.mesh = caja
	malla.material_override = material
	malla.position = pos
	malla.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(malla)
	return malla


func _celebrar() -> void:
	_destello = 1.0
	_progreso_visual = 1.0
	if _chispas != null:
		_chispas.restart()
		_chispas.emitting = true


func _progreso_actual() -> float:
	if _interactuar == null or not is_instance_valid(_interactuar):
		_interactuar = get_tree().get_first_node_in_group(Grupos.BATERIA)
		if _interactuar == null:
			return 0.0
	if _interactuar.get("actual") != self:
		return 0.0
	return clampf(float(_interactuar.get("progreso")), 0.0, 1.0)


func _process(delta: float) -> void:
	if _mat_neon == null:
		return
	_tiempo += delta
	var agotada: bool = usada or (Partida != null and Partida.estacion_carga_usada(id_estacion))
	var progreso: float = 0.0 if agotada else _progreso_actual()
	var cargando: bool = progreso > 0.001
	if cargando:
		_progreso_visual = progreso
	elif _destello <= 0.0:
		_progreso_visual = move_toward(_progreso_visual, 0.0, delta * 2.5)
	_destello = maxf(_destello - delta * 1.2, 0.0)
	var base: Color = MAGENTA if agotada else VERDE
	var color: Color = base
	var intensidad: float = 1.0
	if cargando:
		var parpadeo: float = 0.5 + 0.5 * sin(_tiempo * lerpf(6.0, 18.0, progreso))
		color = AMBAR.lerp(VERDE, progreso)
		intensidad = lerpf(1.0, 2.2, progreso) * lerpf(0.75, 1.0, parpadeo)
	elif agotada:
		intensidad = 0.45 + 0.1 * sin(_tiempo * 1.3)
	else:
		intensidad = 0.85 + 0.15 * sin(_tiempo * 2.0)
	if _destello > 0.0:
		color = color.lerp(Color(0.85, 1.0, 0.95), _destello)
		intensidad += _destello * 4.0
	_mat_neon.albedo_color = color
	_mat_neon.emission = color
	_mat_neon.emission_energy_multiplier = 1.6 * intensidad
	if _luz != null:
		_luz.light_color = color
		_luz.light_energy = _energia_luz * intensidad
	if _barra != null:
		_barra.visible = _progreso_visual > 0.001
		_barra.scale.x = maxf(_progreso_visual, 0.001)
		_barra.position.x = -0.4 + 0.4 * _barra.scale.x
		_mat_barra.albedo_color = AMBAR.lerp(VERDE, _progreso_visual)
	if _texto_carga != null:
		if cargando:
			_texto_carga.text = "CARGANDO %d%%" % int(progreso * 100.0)
			_texto_carga.modulate = AMBAR.lerp(VERDE, progreso)
		elif _destello > 0.0:
			_texto_carga.text = "100%  ·  GUARDADO"
			_texto_carga.modulate = VERDE
		elif agotada:
			_texto_carga.text = "SIN ENERGÍA"
			_texto_carga.modulate = MAGENTA
		else:
			_texto_carga.text = "MANTÉN E"
			_texto_carga.modulate = Color(VERDE, 0.6 + 0.4 * sin(_tiempo * 2.5))
	for i: int in _pilotos.size():
		var encendido: bool = _progreso_visual >= float(i + 1) / float(_pilotos.size() + 1)
		var tono: Color = ROSA_PILOTO
		var energia: float = 3.0
		if agotada and _destello <= 0.0:
			tono = MAGENTA
			energia = 0.8
		elif encendido:
			tono = VERDE
			energia = 3.5
		_pilotos[i].albedo_color = tono
		_pilotos[i].emission = tono
		_pilotos[i].emission_energy_multiplier = energia
