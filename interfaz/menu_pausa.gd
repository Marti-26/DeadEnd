extends CanvasLayer

const FUENTE_MENU: FontFile = preload("res://assets/font/Silkscreen/Silkscreen-Regular.ttf")
const FUENTE_FLECHA: FontFile = preload("res://assets/font/DeadEndPixel.ttf")
const ESCENA_FONDO: String = "res://assets/menu_principal/deadend_menu.glb"
const SCRIPT_FONDO: String = "res://assets/menu_principal/fondo_menu.gd"
const MENU_PRINCIPAL: String = "res://assets/menu_principal/menu_principal.tscn"
const ESCENAS_SIN_PAUSA: Array[String] = [
	"res://assets/menu_principal/menu_principal.tscn",
	"res://niveles/escena_final.tscn",
]
const ALTO_BASE: float = 648.0
const X_MENU: float = 96.0
const Y_TITULO: float = 150.0
const Y_OPCIONES: float = 280.0
const SEPARACION: float = 62.0
const TEXTO: Color = Color(0.92, 0.94, 0.95)
const TEXTO_TENUE: Color = Color(0.58, 0.62, 0.64)
const AMBAR: Color = Color(1.0, 0.68, 0.36)
const ESCALA_VISTA: float = 0.5
const SHADER_FONDO: String = """
shader_type canvas_item;
uniform float desenfoque = 1.4;
uniform float aberracion = 0.014;
uniform float intensidad_subpixel = 0.7;
uniform float brillo = 0.85;

float gris(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

float muestra(sampler2D t, vec2 uv, vec2 px) {
	float s = gris(texture(t, uv).rgb) * 0.25;
	s += gris(texture(t, uv + vec2(px.x, 0.0)).rgb) * 0.125;
	s += gris(texture(t, uv - vec2(px.x, 0.0)).rgb) * 0.125;
	s += gris(texture(t, uv + vec2(0.0, px.y)).rgb) * 0.125;
	s += gris(texture(t, uv - vec2(0.0, px.y)).rgb) * 0.125;
	s += gris(texture(t, uv + px).rgb) * 0.0625;
	s += gris(texture(t, uv - px).rgb) * 0.0625;
	s += gris(texture(t, uv + vec2(px.x, -px.y)).rgb) * 0.0625;
	s += gris(texture(t, uv + vec2(-px.x, px.y)).rgb) * 0.0625;
	return s;
}

void fragment() {
	vec2 centro = UV - 0.5;
	float distancia = length(centro * vec2(1.0, 0.8));
	float borde = smoothstep(0.22, 0.62, distancia);
	vec2 px = TEXTURE_PIXEL_SIZE * desenfoque;
	vec2 desvio = centro * aberracion * borde;
	vec3 color = vec3(muestra(TEXTURE, UV + desvio, px), muestra(TEXTURE, UV, px), muestra(TEXTURE, UV - desvio, px));
	float columna = mod(floor(FRAGCOORD.x), 3.0);
	vec3 mascara = vec3(step(columna, 0.5), step(0.5, columna) * step(columna, 1.5), step(1.5, columna));
	color = mix(color, color * mascara * 2.6, borde * intensidad_subpixel);
	float lineas = 0.9 + 0.1 * step(1.0, mod(floor(FRAGCOORD.y), 3.0));
	color *= mix(1.0, lineas, borde);
	color *= brillo * mix(1.0, 0.45, smoothstep(0.35, 0.78, distancia));
	COLOR = vec4(color, 1.0);
}
"""

var _abierto: bool = false
var _cerrando: bool = false
var _raiz: Control = null
var _vista: SubViewport = null
var _pantalla: TextureRect = null
var _velo: TextureRect = null
var _contenido: Control = null
var _botones: Array[Button] = []
var _flechas: Array[Label] = []
var _subrayados: Array[ColorRect] = []
var _fuente_menu: FontVariation = null
var _fuente_flecha: FontVariation = null
var _raton_previo: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _tween: Tween = null


func _ready() -> void:
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _process(_delta: float) -> void:
	if not _abierto:
		return
	var pulso: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
	for i: int in _botones.size():
		_flechas[i].visible = _botones[i].has_focus() and pulso > 0.35


func _unhandled_input(evento: InputEvent) -> void:
	if not (evento is InputEventKey):
		return
	var tecla: InputEventKey = evento as InputEventKey
	if not tecla.pressed or tecla.echo or tecla.physical_keycode != KEY_ESCAPE:
		return
	if _abierto:
		get_viewport().set_input_as_handled()
		cerrar()
	elif _puede_pausar():
		get_viewport().set_input_as_handled()
		abrir()


func _puede_pausar() -> bool:
	var escena: Node = get_tree().current_scene
	if escena == null or get_tree().paused:
		return false
	if escena.scene_file_path in ESCENAS_SIN_PAUSA:
		return false
	if bool(Partida.get("_perdiendo")) or str(Partida.get("_ruta_pendiente")) != "":
		return false
	return get_tree().get_first_node_in_group(Grupos.JUGADOR) != null


func abrir() -> void:
	if _abierto:
		return
	if _raiz == null:
		_construir()
	_abierto = true
	_cerrando = false
	_reubicar()
	_vista.process_mode = Node.PROCESS_MODE_ALWAYS
	_vista.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_tree().paused = true
	_raton_previo = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	visible = true
	_raiz.modulate.a = 0.0
	_contenido.position.x = -24.0
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(_raiz, "modulate:a", 1.0, 0.25)
	_tween.tween_property(_contenido, "position:x", 0.0, 0.35)
	_botones[0].grab_focus()


func cerrar() -> void:
	if not _abierto or _cerrando:
		return
	_cerrando = true
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(_raiz, "modulate:a", 0.0, 0.18)
	_tween.tween_callback(_terminar_cierre)


func _terminar_cierre() -> void:
	_abierto = false
	_cerrando = false
	visible = false
	_vista.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vista.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().paused = false
	Input.mouse_mode = _raton_previo


func _al_continuar() -> void:
	cerrar()


func _al_menu() -> void:
	if _cerrando:
		return
	_terminar_cierre()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Partida.cambiar_escena(MENU_PRINCIPAL)


func _al_salir() -> void:
	get_tree().quit()


func _construir() -> void:
	_fuente_menu = _fuente(FUENTE_MENU, 2.0)
	_fuente_flecha = _fuente(FUENTE_FLECHA, 0.0)

	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_raiz)

	_vista = SubViewport.new()
	_vista.own_world_3d = true
	_vista.transparent_bg = false
	_vista.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vista.process_mode = Node.PROCESS_MODE_DISABLED
	_raiz.add_child(_vista)
	var entorno: WorldEnvironment = WorldEnvironment.new()
	var ajustes: Environment = Environment.new()
	ajustes.background_mode = Environment.BG_COLOR
	ajustes.background_color = Color(0.01, 0.02, 0.03)
	ajustes.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ajustes.ambient_light_color = Color(0.1, 0.11, 0.25)
	ajustes.ambient_light_energy = 0.35
	ajustes.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	ajustes.glow_enabled = true
	ajustes.glow_intensity = 0.6
	entorno.environment = ajustes
	_vista.add_child(entorno)
	if ResourceLoader.exists(ESCENA_FONDO):
		var fondo: Node = (load(ESCENA_FONDO) as PackedScene).instantiate()
		fondo.set_script(load(SCRIPT_FONDO))
		fondo.set("entorno", entorno)
		_vista.add_child(fondo)

	_pantalla = TextureRect.new()
	_pantalla.texture = _vista.get_texture()
	_pantalla.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pantalla.stretch_mode = TextureRect.STRETCH_SCALE
	_pantalla.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_pantalla.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pantalla.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sombreado: Shader = Shader.new()
	sombreado.code = SHADER_FONDO
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = sombreado
	_pantalla.material = material
	_raiz.add_child(_pantalla)

	var degradado: Gradient = Gradient.new()
	degradado.set_color(0, Color(0.0, 0.0, 0.0, 0.7))
	degradado.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	var textura: GradientTexture2D = GradientTexture2D.new()
	textura.gradient = degradado
	textura.fill_from = Vector2(0.0, 0.5)
	textura.fill_to = Vector2(1.0, 0.5)
	textura.width = 256
	textura.height = 4
	_velo = TextureRect.new()
	_velo.texture = textura
	_velo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_velo.stretch_mode = TextureRect.STRETCH_SCALE
	_velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(_velo)

	_contenido = Control.new()
	_contenido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(_contenido)

	var titulo: Label = _etiqueta("PAUSA", _fuente_menu, 64, TEXTO)
	titulo.position = Vector2(X_MENU, Y_TITULO)
	_contenido.add_child(titulo)

	var linea: ColorRect = ColorRect.new()
	linea.color = Color(AMBAR, 0.55)
	linea.position = Vector2(X_MENU + 4.0, Y_TITULO + 88.0)
	linea.size = Vector2(120.0, 1.0)
	linea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_contenido.add_child(linea)

	var opciones: Array[Array] = [
		["CONTINUAR", _al_continuar],
		["MENÚ PRINCIPAL", _al_menu],
		["SALIR DEL JUEGO", _al_salir],
	]
	for i: int in opciones.size():
		_crear_boton(str(opciones[i][0]), opciones[i][1] as Callable, Vector2(X_MENU + 30.0, Y_OPCIONES + SEPARACION * float(i)))
	for i: int in _botones.size():
		var arriba: Button = _botones[(i - 1 + _botones.size()) % _botones.size()]
		var abajo: Button = _botones[(i + 1) % _botones.size()]
		_botones[i].focus_neighbor_top = _botones[i].get_path_to(arriba)
		_botones[i].focus_neighbor_bottom = _botones[i].get_path_to(abajo)

	var ayuda: Label = _etiqueta("ESC  ·  VOLVER AL JUEGO", _fuente_menu, 14, TEXTO_TENUE)
	ayuda.add_theme_constant_override("shadow_outline_size", 0)
	ayuda.position = Vector2(X_MENU + 4.0, Y_OPCIONES + SEPARACION * 3.0 + 40.0)
	_contenido.add_child(ayuda)

	get_viewport().size_changed.connect(_reubicar)


func _crear_boton(texto: String, accion: Callable, posicion: Vector2) -> void:
	var boton: Button = Button.new()
	boton.text = texto
	boton.alignment = HORIZONTAL_ALIGNMENT_LEFT
	boton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	boton.add_theme_font_override("font", _fuente_menu)
	boton.add_theme_font_size_override("font_size", 30)
	for estado: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		boton.add_theme_stylebox_override(estado, StyleBoxEmpty.new())
	boton.add_theme_color_override("font_color", TEXTO_TENUE)
	for estado_color: String in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		boton.add_theme_color_override(estado_color, TEXTO.lerp(AMBAR, 0.25))
	boton.position = posicion
	boton.size = Vector2(420.0, 46.0)
	boton.pressed.connect(accion)
	boton.mouse_entered.connect(boton.grab_focus)
	_contenido.add_child(boton)

	var flecha: Label = _etiqueta("▸", _fuente_flecha, 28, AMBAR)
	flecha.position = Vector2(-30.0, 4.0)
	flecha.visible = false
	boton.add_child(flecha)

	var subrayado: ColorRect = ColorRect.new()
	subrayado.color = AMBAR
	subrayado.position = Vector2(2.0, 42.0)
	subrayado.size = Vector2(boton.get_minimum_size().x - 4.0, 1.0)
	subrayado.scale.x = 0.0
	subrayado.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boton.add_child(subrayado)

	boton.focus_entered.connect(_al_enfocar.bind(subrayado, true))
	boton.focus_exited.connect(_al_enfocar.bind(subrayado, false))
	_botones.append(boton)
	_flechas.append(flecha)
	_subrayados.append(subrayado)


func _al_enfocar(subrayado: ColorRect, enfocado: bool) -> void:
	var t: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(subrayado, "scale:x", 1.0 if enfocado else 0.0, 0.3 if enfocado else 0.2)


func _reubicar() -> void:
	if _raiz == null:
		return
	var pantalla: Vector2 = get_viewport().get_visible_rect().size
	_vista.size = Vector2i(maxi(int(pantalla.x * ESCALA_VISTA), 64), maxi(int(pantalla.y * ESCALA_VISTA), 36))
	_contenido.scale = Vector2.ONE * clampf(pantalla.y / ALTO_BASE, 0.75, 3.0)
	_velo.position = Vector2.ZERO
	_velo.size = Vector2(pantalla.x * 0.6, pantalla.y)


func _fuente(original: FontFile, espacio: float) -> FontVariation:
	var nitida: FontFile = original.duplicate() as FontFile
	nitida.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	nitida.hinting = TextServer.HINTING_NONE
	nitida.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	var variacion: FontVariation = FontVariation.new()
	variacion.base_font = nitida
	variacion.spacing_glyph = int(espacio)
	return variacion


func _etiqueta(texto: String, fuente: Font, tamano: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.text = texto
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", fuente)
	l.add_theme_font_size_override("font_size", tamano)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_color_override("font_shadow_color", Color(1.0, 1.0, 1.0, 0.18))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_constant_override("shadow_outline_size", 10)
	return l
