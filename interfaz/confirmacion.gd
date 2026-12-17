extends CanvasLayer

## Cuadro de "¿Estás seguro?" con opciones SÍ / NO.
## Se usa desde el menú principal y desde el menú de pausa.
## ESC equivale a NO.

signal respondido(si: bool)

const FUENTE_MENU: FontFile = preload("res://assets/font/Silkscreen/Silkscreen-Regular.ttf")
const FUENTE_FLECHA: FontFile = preload("res://assets/font/DeadEndPixel.ttf")
const FUENTE_TEXTO: FontFile = preload("res://assets/font/ShareTechMono-Regular.ttf")
const ALTO_BASE: float = 648.0
const TAMANO_CAJA: Vector2 = Vector2(460.0, 230.0)
const TEXTO: Color = Color(0.92, 0.94, 0.95)
const TEXTO_TENUE: Color = Color(0.74, 0.77, 0.8)
const TEXTO_DETALLE: Color = Color(0.86, 0.88, 0.9)
const AMBAR: Color = Color(1.0, 0.68, 0.36)
const FONDO_CAJA: Color = Color(0.05, 0.06, 0.09, 0.6)

var _raiz: Control
var _oscuro: ColorRect
var _centro: Control
var _vidrio: ColorRect
const SHADER_VIDRIO: String = """
shader_type canvas_item;
uniform sampler2D pantalla : hint_screen_texture, filter_linear_mipmap;
void fragment() {
	vec3 c = vec3(0.0);
	float total = 0.0;
	for (int x = -3; x <= 3; x++) {
		for (int y = -3; y <= 3; y++) {
			float w = 1.0 / (1.0 + float(x * x + y * y));
			c += textureLod(pantalla, SCREEN_UV + vec2(float(x), float(y)) * SCREEN_PIXEL_SIZE * 3.0, 1.5).rgb * w;
			total += w;
		}
	}
	COLOR = vec4(c / total * 0.8, 1.0);
}
"""
var _caja: Panel
var _si: Button
var _no: Button
var _flechas: Dictionary = {}
var _respondido: bool = false
var _pregunta: String = "¿ESTÁS SEGURO?"
var _detalle: String = ""


## Uso: var c = preload("res://interfaz/confirmacion.gd").new()
##      c.configurar("¿ESTÁS SEGURO?", "Detalle"); add_child(c)
##      c.respondido.connect(...)
func configurar(pregunta: String, detalle: String = "") -> void:
	_pregunta = pregunta
	_detalle = detalle


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_construir()
	get_viewport().size_changed.connect(_reubicar)
	_reubicar()
	_oscuro.color.a = 0.0
	_caja.modulate.a = 0.0
	_caja.scale = Vector2(0.85, 0.85)
	var t: Tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(_oscuro, "color:a", 0.45, 0.18)
	t.tween_property(_caja, "modulate:a", 1.0, 0.18)
	t.tween_property(_vidrio, "modulate:a", 1.0, 0.18).from(0.0)
	t.tween_property(_caja, "scale", Vector2.ONE, 0.25)
	_no.grab_focus()


func _process(_delta: float) -> void:
	var pulso: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
	for boton: Button in _flechas:
		(_flechas[boton] as Label).visible = boton.has_focus() and pulso > 0.35


func _input(evento: InputEvent) -> void:
	if _respondido:
		return
	if evento is InputEventKey:
		var tecla: InputEventKey = evento as InputEventKey
		if tecla.pressed and not tecla.echo and tecla.physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_responder(false)


func _responder(si: bool) -> void:
	if _respondido:
		return
	_respondido = true
	_si.disabled = true
	_no.disabled = true
	var t: Tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(_oscuro, "color:a", 0.0, 0.12)
	t.tween_property(_caja, "modulate:a", 0.0, 0.12)
	t.tween_property(_vidrio, "modulate:a", 0.0, 0.12)
	t.chain().tween_callback(func() -> void:
		respondido.emit(si)
		queue_free()
	)


func _construir() -> void:
	var fuente_menu: FontVariation = _fuente(FUENTE_MENU, 2.0)
	var fuente_flecha: FontVariation = _fuente(FUENTE_FLECHA, 0.0)
	var fuente_texto: FontVariation = FontVariation.new()
	fuente_texto.base_font = FUENTE_TEXTO

	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_raiz)

	_oscuro = ColorRect.new()
	_oscuro.color = Color(0.0, 0.0, 0.0, 0.6)
	_oscuro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_oscuro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(_oscuro)

	_caja = Panel.new()
	var estilo: StyleBoxFlat = StyleBoxFlat.new()
	estilo.bg_color = FONDO_CAJA
	estilo.border_color = Color(AMBAR, 0.8)
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(4)
	estilo.shadow_color = Color(AMBAR, 0.18)
	estilo.shadow_size = 12
	_caja.add_theme_stylebox_override("panel", estilo)
	_caja.size = TAMANO_CAJA
	_caja.pivot_offset = TAMANO_CAJA * 0.5
	_caja.position = -TAMANO_CAJA * 0.5
	_caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_centro = Control.new()
	_centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(_centro)
	# Desenfoque de lo que hay detrás de la caja (efecto vidrio).
	var vidrio: ColorRect = ColorRect.new()
	var sombreado: Shader = Shader.new()
	sombreado.code = SHADER_VIDRIO
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = sombreado
	vidrio.material = material
	vidrio.size = TAMANO_CAJA
	vidrio.position = -TAMANO_CAJA * 0.5
	vidrio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_centro.add_child(vidrio)
	_vidrio = vidrio
	_centro.add_child(_caja)

	var titulo: Label = _etiqueta(_pregunta, fuente_menu, 28, TEXTO)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.position = Vector2(0.0, 34.0)
	titulo.size = Vector2(TAMANO_CAJA.x, 40.0)
	_caja.add_child(titulo)

	if _detalle != "":
		var detalle: Label = _etiqueta(_detalle, fuente_texto, 19, TEXTO_DETALLE)
		detalle.add_theme_constant_override("shadow_outline_size", 0)
		detalle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		detalle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detalle.position = Vector2(30.0, 86.0)
		detalle.size = Vector2(TAMANO_CAJA.x - 60.0, 40.0)
		_caja.add_child(detalle)

	_si = _boton("SÍ", fuente_menu, fuente_flecha, Vector2(110.0, 150.0))
	_no = _boton("NO", fuente_menu, fuente_flecha, Vector2(290.0, 150.0))
	_si.pressed.connect(_responder.bind(true))
	_no.pressed.connect(_responder.bind(false))
	for b: Button in [_si, _no]:
		var otro: Button = _no if b == _si else _si
		b.focus_neighbor_left = b.get_path_to(otro)
		b.focus_neighbor_right = b.get_path_to(otro)
		b.focus_neighbor_top = b.get_path_to(b)
		b.focus_neighbor_bottom = b.get_path_to(b)
		b.focus_next = b.get_path_to(otro)
		b.focus_previous = b.get_path_to(otro)


func _boton(texto: String, fuente: Font, fuente_flecha: Font, posicion: Vector2) -> Button:
	var boton: Button = Button.new()
	boton.text = texto
	boton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	boton.add_theme_font_override("font", fuente)
	boton.add_theme_font_size_override("font_size", 30)
	boton.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.6))
	boton.add_theme_constant_override("shadow_offset_x", 2)
	boton.add_theme_constant_override("shadow_offset_y", 2)
	for estado: String in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		boton.add_theme_stylebox_override(estado, StyleBoxEmpty.new())
	boton.add_theme_color_override("font_color", TEXTO_TENUE)
	boton.add_theme_color_override("font_disabled_color", TEXTO_TENUE)
	for estado_color: String in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		boton.add_theme_color_override(estado_color, TEXTO.lerp(AMBAR, 0.25))
	boton.position = posicion
	boton.size = Vector2(80.0, 46.0)
	boton.mouse_entered.connect(boton.grab_focus)
	_caja.add_child(boton)
	var flecha: Label = _etiqueta("▸", fuente_flecha, 26, AMBAR)
	flecha.position = Vector2(-26.0, 5.0)
	flecha.visible = false
	boton.add_child(flecha)
	_flechas[boton] = flecha
	return boton


func _reubicar() -> void:
	var pantalla: Vector2 = get_viewport().get_visible_rect().size
	_centro.position = pantalla * 0.5
	_centro.scale = Vector2.ONE * clampf(pantalla.y / ALTO_BASE, 0.75, 3.0)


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
	l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.6))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 0)
	return l
