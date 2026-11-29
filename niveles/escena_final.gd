extends Node

const FUENTE: FontFile = preload("res://assets/font/ShareTechMono-Regular.ttf")
const SHADER_LADRILLO: Shader = preload("res://assets/final/ladrillo_final.gdshader")
const ESCENA_MENU: String = "res://assets/menu_principal/menu_principal.tscn"
const ANIMACION: String = "DeadEnd_Final"
const ALTO_BASE: float = 648.0
const TAMANO_TELEFONO: float = 1.17
const MARGEN_TELEFONO: float = 60.0

const CREMA: Color = Color(0.984, 0.945, 0.902)
const ROSA: Color = Color(0.969, 0.714, 0.784)
const ROSA_FUERTE: Color = Color(0.847, 0.263, 0.435)
const VINO: Color = Color(0.42, 0.08, 0.2)
const CUERPO: Color = Color(0.13, 0.05, 0.09)

const LUCES_OMNI: Dictionary = {
	"LuzInterior_0": [Color(0.72, 0.82, 1.0), 1.4, 6.0],
	"LuzInterior_1": [Color(0.72, 0.82, 1.0), 1.6, 7.0],
	"ResplandorAnden": [Color(0.55, 0.75, 1.0), 2.2, 8.0],
	"ReboteArbol": [Color(1.0, 0.78, 0.58), 0.6, 7.0],
}

@export var mensaje_mama: String = "¿Ya llegaste?"
@export var respuesta: String = "ya llegué"
@export var nombre_contacto: String = "Mamá"
@export var espera_inicial: float = 2.5
@export var velocidad_escritura: float = 0.13

@onready var fondo: Node3D = $Fondo
@onready var entorno: WorldEnvironment = $WorldEnvironment
@onready var sonido_mensaje: AudioStreamPlayer = $SonidoMensaje
@onready var sonido_tecla: AudioStreamPlayer = $SonidoTecla
@onready var gatita: TextureRect = $Interfaz/Gatita

var _escala: float = 1.0
var _escala_base: float = 1.0
var _velo: ColorRect
var _telefono: Control
var _mensajes: VBoxContainer
var _entrada: Label
var _final: Label
var _aviso: Label
var _puede_salir: bool = false


func _ready() -> void:
	_preparar_fondo()
	_preparar_interfaz()
	gatita.visible = gatita.texture != null
	_secuencia()


func _preparar_fondo() -> void:
	var ambiente: Environment = entorno.environment
	ambiente.tonemap_mode = Environment.TONE_MAPPER_AGX
	ambiente.tonemap_exposure = 0.85
	ambiente.adjustment_enabled = true
	ambiente.adjustment_contrast = 1.12
	ambiente.adjustment_saturation = 1.08
	var camara: Camera3D = fondo.find_child("FinalCam", true, false) as Camera3D
	if camara != null:
		camara.make_current()
	var anim: AnimationPlayer = fondo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim != null:
		var nombre: String = ANIMACION
		if not anim.has_animation(nombre):
			nombre = String(anim.get_animation_list()[0])
		anim.get_animation(nombre).loop_mode = Animation.LOOP_LINEAR
		anim.play(nombre)
	var sol: DirectionalLight3D = fondo.find_child("Sol", true, false) as DirectionalLight3D
	if sol == null:
		for nodo: Node in fondo.find_children("*", "DirectionalLight3D", true, false):
			sol = nodo as DirectionalLight3D
	if sol != null:
		sol.light_color = Color(1.0, 0.69, 0.44)
		sol.light_energy = 1.5
		sol.shadow_enabled = true
		sol.shadow_blur = 1.5
	for nodo: Node in fondo.find_children("*", "OmniLight3D", true, false):
		var omni: OmniLight3D = nodo as OmniLight3D
		omni.light_energy = 0.9
		omni.omni_range = 4.5
	for nombre: String in LUCES_OMNI:
		var punto: Node3D = fondo.find_child(nombre, true, false) as Node3D
		if punto == null:
			continue
		var datos: Array = LUCES_OMNI[nombre]
		var luz: OmniLight3D = OmniLight3D.new()
		luz.light_color = datos[0]
		luz.light_energy = datos[1]
		luz.omni_range = datos[2]
		punto.add_child(luz)
	for nodo: Node in fondo.find_children("*", "MeshInstance3D", true, false):
		_ajustar_malla(nodo as MeshInstance3D)


func _ajustar_malla(malla: MeshInstance3D) -> void:
	if String(malla.name).begins_with("Sombra_Edificio"):
		malla.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		return
	if malla.mesh == null:
		return
	for i: int in malla.mesh.get_surface_count():
		var material: Material = malla.get_active_material(i)
		if material == null:
			continue
		var nombre: String = material.resource_name
		var nuevo: Material = _material_reemplazo(nombre, material)
		if nuevo != null:
			malla.set_surface_override_material(i, nuevo)


func _material_reemplazo(nombre: String, original: Material) -> Material:
	if nombre.begins_with("DE_LadrilloLateral"):
		return _ladrillo(2, Color(0.22, 0.34, 0.33), Color(0.08, 0.13, 0.13), Vector2(0.5, 0.22), 0.5, 0.07, 0.12, 0.045, 0.04)
	if nombre.begins_with("DE_LadrilloFondo"):
		return _ladrillo(0, Color(0.22, 0.34, 0.33), Color(0.08, 0.13, 0.13), Vector2(0.5, 0.22), 0.5, 0.07, 0.12, 0.045, 0.04)
	if nombre.begins_with("DE_BaldosaPiso"):
		return _ladrillo(1, Color(0.2, 0.28, 0.29), Color(0.09, 0.13, 0.14), Vector2(1.0, 1.0), 0.0, 0.035, 0.06, 0.05, 0.0)
	if (nombre.begins_with("E_HojasArbol") or nombre.begins_with("E_Corteza")) and original is BaseMaterial3D:
		var hojas: BaseMaterial3D = (original as BaseMaterial3D).duplicate() as BaseMaterial3D
		hojas.vertex_color_use_as_albedo = true
		hojas.albedo_color = Color.WHITE
		if nombre.begins_with("E_HojasArbol"):
			hojas.cull_mode = BaseMaterial3D.CULL_DISABLED
			hojas.backlight_enabled = true
			hojas.backlight = Color(0.45, 0.55, 0.18)
		return hojas
	return null


func _ladrillo(plano: int, color: Color, junta_color: Color, tamano: Vector2, desfase: float, junta: float, variacion: float, pixel: float, manchas: float) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = SHADER_LADRILLO
	material.set_shader_parameter("plano", plano)
	material.set_shader_parameter("color_ladrillo", color)
	material.set_shader_parameter("color_junta", junta_color)
	material.set_shader_parameter("tamano", tamano)
	material.set_shader_parameter("desfase", desfase)
	material.set_shader_parameter("junta", junta)
	material.set_shader_parameter("variacion", variacion)
	material.set_shader_parameter("pixel", pixel)
	material.set_shader_parameter("manchas", manchas)
	return material


func _preparar_interfaz() -> void:
	_escala_base = get_viewport().get_visible_rect().size.y / ALTO_BASE
	_escala = _escala_base * TAMANO_TELEFONO
	var capa: CanvasLayer = $Interfaz
	_telefono = Control.new()
	_telefono.size = Vector2(250.0, 470.0) * _escala
	_telefono.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_telefono)
	_telefono.anchor_left = 1.0
	_telefono.anchor_right = 1.0
	_telefono.anchor_top = 1.0
	_telefono.anchor_bottom = 1.0
	_telefono.offset_left = -_telefono.size.x - MARGEN_TELEFONO * _escala_base
	_telefono.offset_right = -MARGEN_TELEFONO * _escala_base
	_colocar_telefono(false)

	var cuerpo: Panel = Panel.new()
	cuerpo.add_theme_stylebox_override("panel", _caja(CUERPO, 30.0, ROSA_FUERTE, 3))
	cuerpo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_telefono.add_child(cuerpo)

	var pantalla: Panel = Panel.new()
	pantalla.add_theme_stylebox_override("panel", _caja(CREMA, 20.0))
	pantalla.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m: float = 12.0 * _escala
	pantalla.offset_left = m
	pantalla.offset_top = m
	pantalla.offset_right = -m
	pantalla.offset_bottom = -m
	pantalla.clip_contents = true
	cuerpo.add_child(pantalla)

	var cabecera: Panel = Panel.new()
	var estilo_cabecera: StyleBoxFlat = _caja(ROSA_FUERTE, 20.0)
	estilo_cabecera.corner_radius_bottom_left = 0
	estilo_cabecera.corner_radius_bottom_right = 0
	cabecera.add_theme_stylebox_override("panel", estilo_cabecera)
	cabecera.position = Vector2.ZERO
	cabecera.size = Vector2(_telefono.size.x - m * 2.0, 58.0 * _escala)
	pantalla.add_child(cabecera)

	var avatar: Panel = Panel.new()
	avatar.add_theme_stylebox_override("panel", _caja(ROSA, 18.0))
	avatar.size = Vector2(36.0, 36.0) * _escala
	avatar.position = Vector2(12.0, 11.0) * _escala
	cabecera.add_child(avatar)
	var inicial: Label = _etiqueta(nombre_contacto.substr(0, 1), 18, VINO)
	inicial.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inicial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inicial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	avatar.add_child(inicial)

	var contacto: Label = _etiqueta(nombre_contacto, 18, CREMA)
	contacto.position = Vector2(58.0, 9.0) * _escala
	cabecera.add_child(contacto)
	var estado: Label = _etiqueta("en línea", 12, ROSA)
	estado.position = Vector2(58.0, 31.0) * _escala
	cabecera.add_child(estado)

	_mensajes = VBoxContainer.new()
	_mensajes.add_theme_constant_override("separation", int(8.0 * _escala))
	_mensajes.position = Vector2(10.0, 70.0) * _escala
	_mensajes.size = Vector2(cabecera.size.x - 20.0 * _escala, 0.0)
	pantalla.add_child(_mensajes)

	var barra: Panel = Panel.new()
	barra.add_theme_stylebox_override("panel", _caja(Color.WHITE, 16.0, ROSA, 2))
	barra.size = Vector2(cabecera.size.x - 64.0 * _escala, 34.0 * _escala)
	barra.position = Vector2(10.0 * _escala, _telefono.size.y - m * 2.0 - 46.0 * _escala)
	pantalla.add_child(barra)
	_entrada = _etiqueta("", 15, VINO)
	_entrada.position = Vector2(12.0, 6.0) * _escala
	barra.add_child(_entrada)

	var enviar: Panel = Panel.new()
	enviar.add_theme_stylebox_override("panel", _caja(ROSA_FUERTE, 17.0))
	enviar.size = Vector2(34.0, 34.0) * _escala
	enviar.position = Vector2(barra.position.x + barra.size.x + 8.0 * _escala, barra.position.y)
	pantalla.add_child(enviar)
	var flecha: Label = _etiqueta(">", 18, CREMA)
	flecha.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flecha.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flecha.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	enviar.add_child(flecha)

	_final = _etiqueta("FIN\nDEAD END", 44, CREMA)
	_final.add_theme_font_size_override("font_size", int(44.0 * _escala_base))
	_final.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_final.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_final.modulate.a = 0.0

	_velo = ColorRect.new()
	_velo.color = Color(1.0, 0.91, 0.74, 1.0)
	_velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_velo)
	_velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_velo.add_child(_final)
	_final.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_aviso = _etiqueta("presiona cualquier tecla", 16, ROSA)
	_aviso.add_theme_font_size_override("font_size", int(16.0 * _escala_base))
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.modulate.a = 0.0
	_velo.add_child(_aviso)
	_aviso.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_aviso.offset_top = -70.0 * _escala_base
	_aviso.offset_bottom = -40.0 * _escala_base
	_aviso.offset_left = -200.0 * _escala_base
	_aviso.offset_right = 200.0 * _escala_base


func _offsets_telefono(visible_en_pantalla: bool) -> Vector2:
	var alto: float = _telefono.size.y
	if visible_en_pantalla:
		var abajo: float = -24.0 * _escala_base
		return Vector2(abajo - alto, abajo)
	return Vector2(20.0, 20.0 + alto)


func _colocar_telefono(visible_en_pantalla: bool) -> void:
	var o: Vector2 = _offsets_telefono(visible_en_pantalla)
	_telefono.offset_top = o.x
	_telefono.offset_bottom = o.y


func _mover_telefono(visible_en_pantalla: bool, duracion: float, transicion: Tween.TransitionType, suavizado: Tween.EaseType) -> Tween:
	var o: Vector2 = _offsets_telefono(visible_en_pantalla)
	var movimiento: Tween = create_tween().set_trans(transicion).set_ease(suavizado)
	movimiento.tween_property(_telefono, "offset_top", o.x, duracion)
	movimiento.parallel().tween_property(_telefono, "offset_bottom", o.y, duracion)
	return movimiento


func _caja(color: Color, radio: float, borde: Color = Color.TRANSPARENT, grosor: int = 0) -> StyleBoxFlat:
	var caja: StyleBoxFlat = StyleBoxFlat.new()
	caja.bg_color = color
	caja.set_corner_radius_all(int(radio * _escala))
	if grosor > 0:
		caja.border_color = borde
		caja.set_border_width_all(grosor)
	caja.anti_aliasing = true
	return caja


func _etiqueta(texto: String, tamano: int, color: Color) -> Label:
	var etiqueta: Label = Label.new()
	etiqueta.text = texto
	etiqueta.add_theme_font_override("font", FUENTE)
	etiqueta.add_theme_font_size_override("font_size", int(tamano * _escala))
	etiqueta.add_theme_color_override("font_color", color)
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return etiqueta


func _burbuja(texto: String, propia: bool) -> Label:
	var fila: HBoxContainer = HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_END if propia else BoxContainer.ALIGNMENT_BEGIN
	_mensajes.add_child(fila)
	var globo: PanelContainer = PanelContainer.new()
	var estilo: StyleBoxFlat = _caja(ROSA_FUERTE if propia else Color.WHITE, 14.0)
	estilo.content_margin_left = 12.0 * _escala
	estilo.content_margin_right = 12.0 * _escala
	estilo.content_margin_top = 7.0 * _escala
	estilo.content_margin_bottom = 7.0 * _escala
	if propia:
		estilo.corner_radius_bottom_right = int(3.0 * _escala)
	else:
		estilo.corner_radius_bottom_left = int(3.0 * _escala)
		estilo.border_color = ROSA
		estilo.set_border_width_all(2)
	globo.add_theme_stylebox_override("panel", estilo)
	fila.add_child(globo)
	var etiqueta: Label = _etiqueta(texto, 16, CREMA if propia else VINO)
	globo.add_child(etiqueta)
	globo.modulate.a = 0.0
	globo.scale = Vector2(0.85, 0.85)
	globo.pivot_offset = Vector2(0.0, 20.0 * _escala)
	var aparicion: Tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	aparicion.tween_property(globo, "modulate:a", 1.0, 0.2)
	aparicion.parallel().tween_property(globo, "scale", Vector2.ONE, 0.25)
	return etiqueta


func _esperar(segundos: float) -> void:
	await get_tree().create_timer(segundos).timeout


func _secuencia() -> void:
	var entrada: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	entrada.tween_property(_velo, "color:a", 0.0, 1.6)
	await _esperar(espera_inicial)

	var subir: Tween = _mover_telefono(true, 0.7, Tween.TRANS_BACK, Tween.EASE_OUT)
	await subir.finished
	await _esperar(0.6)

	var escribiendo: Label = _burbuja(".", false)
	for i: int in 6:
		escribiendo.text = ".".repeat(i % 3 + 1)
		await _esperar(0.25)
	escribiendo.text = mensaje_mama
	sonido_mensaje.play()
	await _esperar(1.6)

	for i: int in respuesta.length():
		_entrada.text = respuesta.substr(0, i + 1)
		sonido_tecla.pitch_scale = randf_range(0.9, 1.15)
		sonido_tecla.play()
		await _esperar(velocidad_escritura)
	await _esperar(0.5)
	_entrada.text = ""
	sonido_tecla.pitch_scale = 0.8
	sonido_tecla.play()
	_burbuja(respuesta, true)
	await _esperar(0.9)
	var leido: Label = _etiqueta("leído", 11, ROSA_FUERTE)
	leido.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mensajes.add_child(leido)
	await _esperar(2.6)

	_mover_telefono(false, 0.8, Tween.TRANS_SINE, Tween.EASE_IN)
	await _esperar(3.0)

	_velo.color = Color(0.02, 0.03, 0.05, 0.0)
	var cierre: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cierre.tween_property(_velo, "color:a", 1.0, 2.0)
	cierre.tween_property(_final, "modulate:a", 1.0, 1.2)
	await cierre.finished
	await _esperar(2.0)
	var aviso: Tween = create_tween()
	aviso.tween_property(_aviso, "modulate:a", 1.0, 0.8)
	_puede_salir = true


func _unhandled_input(evento: InputEvent) -> void:
	if not _puede_salir:
		return
	if (evento is InputEventKey or evento is InputEventMouseButton or evento is InputEventJoypadButton) and evento.is_pressed():
		_puede_salir = false
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file(ESCENA_MENU)
