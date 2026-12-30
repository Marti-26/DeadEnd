class_name HUD
extends CanvasLayer

@onready var etiqueta_bateria: Label = $Contenedor/EtiquetaBateria as Label
@onready var barra_bateria: TextureProgressBar = $Contenedor/BarraBateria as TextureProgressBar
@onready var texto_porcentaje_bateria: Label = $Contenedor/BarraBateria/PorcentajeBateria as Label
@onready var barra_estres: ProgressBar = $Contenedor/BarraEstres as ProgressBar
@onready var _vidas: Control = $Vidas
@onready var _aviso_metro: PanelContainer = $Contenedor/AvisoMetro
@onready var _tiempo_aviso_metro: Timer = $TiempoAvisoMetro
@onready var _banner_ubicacion: PanelContainer = get_node_or_null("BannerUbicacion") as PanelContainer
@onready var _texto_ubicacion: Label = get_node_or_null("BannerUbicacion/Margen/Columna/TextoZona") as Label

const UMBRAL_BATERIA_BAJA: float = 30.0

var _nodo_bateria: Node = null
var _nodo_jugador: Node = null
var _nodo_dash: Node = null
var _boton_celular: Button = null
var _icono_celular: Control = null
var _indicador_metro: Panel = null
var _celular: CelularMapa = null
var _nodo_interactuar: Interactuar = null
var _panel_interaccion: PanelContainer = null
var _label_interaccion: Label = null
var _barra_interaccion: ProgressBar = null
var _tiempo_efecto_carga: float = 0.0
var _tiempo_descarga: float = 0.0
var _aviso_bateria: PanelContainer = null
var _mensaje_aviso_bateria: Label = null
var _tiempo_aviso_bateria: Timer = null
var _aviso_bateria_mostrado: bool = false
#variable para que no aparezca el hud si no tiene el celular
var indicadores_bloqueados: bool = false
var _tween_banner: Tween = null
var _zona_actual_nombre: String = ""

func _enter_tree() -> void:
	add_to_group(Grupos.GRUPO_HUD)


func _ready() -> void:
	barra_bateria.min_value = 0.0
	barra_bateria.max_value = 100.0
	barra_bateria.value = 100.0
	barra_bateria.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	barra_estres.min_value = 0.0
	barra_estres.max_value = 100.0
	barra_estres.value = 0.0
	barra_estres.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	_vidas.draw.connect(_dibujar_vidas)
	Partida.intentos_cambiados.connect(_actualizar_vidas)
	_actualizar_vidas(Partida.obtener_intentos_restantes())
	_buscar_referencias()
	_actualizar_barras()
	_crear_celular()
	_crear_panel_interaccion()
	$Contenedor/AvisoMetro/Mensaje.text = "Terminales activadas\n" + CelularMapa.AVISO_METRO
	_estilo_aviso_metro()
	_crear_aviso_bateria()
	var guia: Node = (load("res://niveles/guia_zona_segura.gd") as Script).new() as Node
	guia.name = "GuiaZonaSegura"
	add_child(guia)
	Partida.viaje_zona_c_habilitado.connect(_mostrar_aviso_metro)
	_inicializar_banner_ubicacion()


func _actualizar_vidas(restantes: int) -> void:
	_vidas.accessibility_name = "Vidas: %d de %d" % [restantes, Partida.MAX_INTENTOS]
	_vidas.queue_redraw()


func _dibujar_vidas() -> void:
	var silueta := Curve2D.new()
	silueta.bake_interval = 1.0
	silueta.add_point(Vector2(16, 8), Vector2(4, -7), Vector2(-4, -7))
	silueta.add_point(Vector2(2, 12), Vector2(0, -10), Vector2(0, 7))
	silueta.add_point(Vector2(16, 29), Vector2(-7, -5), Vector2(7, -5))
	silueta.add_point(Vector2(30, 12), Vector2(0, 7), Vector2(0, -10))
	silueta.add_point(Vector2(16, 8), Vector2(4, -7))
	var borde: PackedVector2Array = silueta.get_baked_points()
	var relleno: PackedVector2Array = borde.slice(0, -1)
	var restantes: int = Partida.obtener_intentos_restantes()
	for indice: int in Partida.MAX_INTENTOS:
		var disponible: bool = indice < restantes
		_vidas.draw_set_transform(Vector2(60 + indice * 25, 6), 0.0, Vector2(0.68, 0.68))
		if disponible:
			_vidas.draw_colored_polygon(relleno, Color("d85d69"))
		_vidas.draw_polyline(borde, Color("ee8b93") if disponible else Color("647581"), 1.5, true)


func _process(delta: float) -> void:
	if not is_instance_valid(_nodo_bateria) or not is_instance_valid(_nodo_jugador) or not is_instance_valid(_nodo_interactuar):
		_buscar_referencias()
	_actualizar_barras(delta)
	_actualizar_boton_celular()
	_actualizar_interaccion(delta)


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed(&"alternar_mapa") and visible and _tiene_celular():
		if _celular.abierto:
			_celular.cerrar()
		elif _leer_bateria() > 0.0:
			_celular.abrir()
		get_viewport().set_input_as_handled()


func _crear_celular() -> void:
	_celular = CelularMapa.new()
	add_child(_celular)
	_boton_celular = Button.new()
	_boton_celular.flat = true
	_boton_celular.focus_mode = Control.FOCUS_NONE
	_boton_celular.custom_minimum_size = Vector2(95.0, 148.0)
	_boton_celular.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_boton_celular.tooltip_text = "Mapa (M)"
	_boton_celular.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_boton_celular.pressed.connect(func() -> void:
		if _celular.abierto:
			_celular.cerrar()
		elif _leer_bateria() > 0.0:
			_celular.abrir()
	)
	$Contenedor.add_child(_boton_celular)
	$Contenedor.move_child(_boton_celular, _aviso_metro.get_index())
	_icono_celular = Control.new()
	_icono_celular.set_anchors_preset(Control.PRESET_FULL_RECT)
	_icono_celular.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icono_celular.draw.connect(_dibujar_icono_celular)
	_boton_celular.add_child(_icono_celular)
	_boton_celular.mouse_entered.connect(_icono_celular.queue_redraw)
	_boton_celular.mouse_exited.connect(_icono_celular.queue_redraw)
	_celular.abierto_cambiado.connect(_al_alternar_celular)

	_indicador_metro = Panel.new()
	_indicador_metro.name = "IndicadorMetro"
	_indicador_metro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_indicador_metro.hide()
	_boton_celular.add_child(_indicador_metro)
	_indicador_metro.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_indicador_metro.offset_left = -22.0
	_indicador_metro.offset_right = -4.0
	_indicador_metro.offset_top = 4.0
	_indicador_metro.offset_bottom = 22.0
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.86, 0.12, 0.22)
	estilo.border_color = _celular.color_crema
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(9)
	_indicador_metro.add_theme_stylebox_override("panel", estilo)


func _mostrar_aviso_metro() -> void:
	if not visible or not _tiene_celular() or not Partida.terminales_completadas():
		return
	if _celular.abierto:
		Partida.aviso_metro_leido = true
		return
	_aviso_metro.show()
	_aviso_metro.reset_size()
	var pantalla: Vector2 = get_viewport().get_visible_rect().size
	var x: float = (pantalla.x - _aviso_metro.size.x) * 0.5
	_aviso_metro.position = Vector2(x, pantalla.y + 20.0)
	var entrada: Tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	entrada.tween_property(_aviso_metro, "position", Vector2(x, pantalla.y - _aviso_metro.size.y - 28.0), 0.45)
	_tiempo_aviso_metro.start()


func _al_alternar_celular(esta_abierto: bool) -> void:
	_icono_celular.queue_redraw()
	if esta_abierto:
		if Partida.terminales_completadas():
			Partida.aviso_metro_leido = true
		_aviso_metro.hide()
		_tiempo_aviso_metro.stop()


func _actualizar_boton_celular() -> void:
	if _boton_celular == null:
		return
	var tiene: bool = _tiene_celular()
	var metro_habilitado := Partida.terminales_completadas()
	var bat: float = _leer_bateria()
	var bateria_agotada: bool = tiene and bat <= 0.0
	var bateria_baja: bool = tiene and bat > 0.0 and bat <= UMBRAL_BATERIA_BAJA
	_boton_celular.visible = tiene
	var aviso_pendiente := tiene and metro_habilitado and not Partida.aviso_metro_leido
	_indicador_metro.visible = aviso_pendiente or bateria_baja
	if bateria_baja:
		var pulso: float = (sin(Time.get_ticks_msec() * 0.006) + 1.0) * 0.5
		_indicador_metro.modulate.a = lerpf(0.3, 1.0, pulso)
		if _icono_celular != null:
			_icono_celular.modulate = Color.WHITE.lerp(Color(1.3, 0.38, 0.38), pulso)
	elif bateria_agotada:
		_indicador_metro.modulate.a = 1.0
		if _icono_celular != null:
			_icono_celular.modulate = Color(0.55, 0.55, 0.55)
	else:
		_indicador_metro.modulate.a = 1.0
		if _icono_celular != null:
			_icono_celular.modulate = Color.WHITE
	if aviso_pendiente:
		_boton_celular.tooltip_text = CelularMapa.AVISO_METRO + " · Mapa (M)"
	elif bateria_agotada:
		_boton_celular.tooltip_text = "Batería agotada"
	elif bateria_baja:
		_boton_celular.tooltip_text = "Batería baja (%d%%) · Mapa (M)" % int(round(bat))
	else:
		_boton_celular.tooltip_text = "Mapa (M)"
	_boton_celular.mouse_default_cursor_shape = Control.CURSOR_ARROW if bateria_agotada else Control.CURSOR_POINTING_HAND
	if not tiene or not metro_habilitado:
		_aviso_metro.hide()
		_tiempo_aviso_metro.stop()
	if not tiene:
		if _aviso_bateria != null:
			_aviso_bateria.hide()
		if _tiempo_aviso_bateria != null:
			_tiempo_aviso_bateria.stop()
	if (not tiene or bateria_agotada) and _celular.abierto:
		_celular.cerrar()


func _tiene_celular() -> bool:
	if is_instance_valid(_nodo_jugador) and "tiene_celular" in _nodo_jugador:
		return bool(_nodo_jugador.get("tiene_celular"))
	return Partida != null and Partida.celular_recogido


func _dibujar_icono_celular() -> void:
	var factor_tamano: float = 3.0
	var encima: bool = _boton_celular.is_hovered() or _celular.abierto
	var escala: float = (1.08 if encima else 1.0) * factor_tamano
	var tam: Vector2 = Vector2(26.0, 44.0) * escala
	var origen: Vector2 = (_icono_celular.size - tam) * 0.5
	var cuerpo: StyleBoxFlat = StyleBoxFlat.new()
	cuerpo.bg_color = _celular.color_rosa
	cuerpo.border_color = _celular.color_rosa_fuerte
	cuerpo.set_border_width_all(int(round(2.0 * factor_tamano)))
	cuerpo.set_corner_radius_all(int(round(7.0 * factor_tamano)))
	cuerpo.anti_aliasing = true
	_icono_celular.draw_style_box(cuerpo, Rect2(origen, tam))
	var pantalla: StyleBoxFlat = StyleBoxFlat.new()
	pantalla.bg_color = _celular.color_crema if encima else _celular.color_crema.darkened(0.08)
	pantalla.set_corner_radius_all(int(round(4.0 * factor_tamano)))
	pantalla.anti_aliasing = true
	_icono_celular.draw_style_box(pantalla, Rect2(origen + Vector2(4.0, 5.0) * escala, tam - Vector2(8.0, 10.0) * escala))
	var centro: Vector2 = origen + tam * 0.5
	_icono_celular.draw_circle(centro + Vector2(0.0, -2.0) * escala, 4.0 * escala, _celular.color_rosa_fuerte)
	_icono_celular.draw_colored_polygon(PackedVector2Array([centro + Vector2(-3.5, 0.0) * escala, centro + Vector2(3.5, 0.0) * escala, centro + Vector2(0.0, 7.0) * escala]), _celular.color_rosa_fuerte)
	_icono_celular.draw_circle(centro + Vector2(0.0, -2.0) * escala, 1.6 * escala, _celular.color_crema)
	var hilo: Vector2 = origen + Vector2(0.0, 12.0) * escala
	_icono_celular.draw_line(hilo, hilo + Vector2(-6.0, 12.0) * factor_tamano, _celular.color_rosa_fuerte, 1.5 * factor_tamano, true)
	_icono_celular.draw_circle(hilo + Vector2(-6.0, 15.0) * factor_tamano, 3.5 * factor_tamano, Color(0.12, 0.08, 0.1))
	_icono_celular.draw_circle(hilo + Vector2(-7.2, 14.5) * factor_tamano, 0.9 * factor_tamano, _celular.color_marcador)
	_icono_celular.draw_circle(hilo + Vector2(-4.8, 14.5) * factor_tamano, 0.9 * factor_tamano, _celular.color_marcador)


func _buscar_referencias() -> void:
	_nodo_jugador = get_tree().get_first_node_in_group(Grupos.JUGADOR)
	_nodo_bateria = get_tree().get_first_node_in_group(Grupos.BATERIA)
	if is_instance_valid(_nodo_jugador):
		_nodo_dash = _nodo_jugador.get_node_or_null("Dash")
		_nodo_interactuar = _nodo_jugador.get_node_or_null("Interactuar") as Interactuar
	else:
		_nodo_dash = null
		_nodo_interactuar = null


func _actualizar_barras(delta: float = 0.0) -> void:
	if indicadores_bloqueados:
		return
	var tiene: bool = _tiene_celular()
	if etiqueta_bateria != null:
		etiqueta_bateria.visible = tiene
	if barra_bateria != null:
		barra_bateria.visible = tiene
	if tiene:
		var bat: float = _leer_bateria()
		barra_bateria.value = bat
		if texto_porcentaje_bateria != null:
			texto_porcentaje_bateria.text = "%d%%" % int(round(bat))
		_actualizar_indicador_descarga(bat, delta)
	barra_estres.value = _leer_estres()


func _actualizar_indicador_descarga(bat: float, delta: float) -> void:
	if etiqueta_bateria == null:
		return

	_tiempo_descarga += delta

	var esta_cargando: bool = is_instance_valid(_nodo_interactuar) and _nodo_interactuar.actual is EstacionCarga and _nodo_interactuar.progreso > 0.01

	if esta_cargando:
		etiqueta_bateria.text = "BATERÍA CELULAR (CARGANDO)"
		etiqueta_bateria.modulate = Color(1.0, 0.95, 0.5)
		return

	if bat <= 0.0:
		etiqueta_bateria.text = "BATERÍA CELULAR (AGOTADA)"
		etiqueta_bateria.modulate = Color(0.6, 0.6, 0.6)
		if barra_bateria != null:
			barra_bateria.modulate = Color(0.5, 0.5, 0.5)
		return

	# Detectar causas de consumo
	var linterna_on: bool = is_instance_valid(_nodo_jugador) and bool(_nodo_jugador.get("linterna_encendida"))
	var audifonos_on: bool = is_instance_valid(_nodo_jugador) and bool(_nodo_jugador.get("audifonos_activos"))
	var mapa_on: bool = _celular != null and _celular.abierto

	var causas: Array[String] = []
	if linterna_on:
		causas.append("LINTERNA")
	if audifonos_on:
		causas.append("AUDÍFONOS")
	if mapa_on:
		causas.append("MAPA")

	var flechas: String = (" " + "▼".repeat(causas.size())) if causas.size() > 0 else ""
	var sufijo: String = (" [" + " + ".join(causas) + "]") if causas.size() > 0 else ""

	# Notificación del celular cuando la batería cruza el umbral bajo (30%)
	if bat <= UMBRAL_BATERIA_BAJA and bat > 0.0 and not _aviso_bateria_mostrado:
		_aviso_bateria_mostrado = true
		_mostrar_aviso_bateria(bat)
	elif bat > UMBRAL_BATERIA_BAJA + 5.0:
		_aviso_bateria_mostrado = false
		if _aviso_bateria != null and _aviso_bateria.visible:
			_aviso_bateria.hide()

	# Si la batería está baja (<= 30%), alertar al jugador (sincronizado con el ícono del celular)
	if bat <= UMBRAL_BATERIA_BAJA:
		var pulso_alerta: float = (sin(Time.get_ticks_msec() * 0.006) + 1.0) * 0.5
		var color_rojo: Color = Color(1.0, 0.85, 0.85).lerp(Color(1.35, 0.3, 0.3), pulso_alerta)
		etiqueta_bateria.text = "BATERÍA CELULAR%s (BAJA)%s" % [flechas, sufijo]
		etiqueta_bateria.modulate = color_rojo
		if barra_bateria != null:
			barra_bateria.modulate = Color.WHITE.lerp(Color(1.35, 0.35, 0.35), pulso_alerta)
	elif bat <= 50.0:
		etiqueta_bateria.text = "BATERÍA CELULAR%s%s" % [flechas, sufijo]
		etiqueta_bateria.modulate = Color(1.15, 0.95, 0.5)
		if barra_bateria != null:
			barra_bateria.modulate = Color(1.15, 0.95, 0.5)
	else:
		etiqueta_bateria.text = "BATERÍA CELULAR%s%s" % [flechas, sufijo]
		etiqueta_bateria.modulate = Color.WHITE
		if barra_bateria != null:
			barra_bateria.modulate = Color.WHITE


func _leer_bateria() -> float:
	if Partida != null and Partida.bateria >= 0.0:
		return clampf(Partida.bateria, 0.0, 100.0)
	if is_instance_valid(_nodo_jugador) and "bateria" in _nodo_jugador:
		return clampf(float(_nodo_jugador.get("bateria")), 0.0, 100.0)
	if is_instance_valid(_nodo_bateria) and "bateria" in _nodo_bateria:
		return clampf(float(_nodo_bateria.get("bateria")), 0.0, 100.0)
	return 100.0


func _leer_estres() -> float:
	if Partida != null:
		return clampf(Partida.estres, 0.0, 100.0)
	if is_instance_valid(_nodo_jugador) and "estres" in _nodo_jugador:
		return clampf(float(_nodo_jugador.get("estres")), 0.0, 100.0)
	if is_instance_valid(_nodo_bateria) and "estres" in _nodo_bateria:
		return clampf(float(_nodo_bateria.get("estres")), 0.0, 100.0)
	if is_instance_valid(_nodo_dash) and "estres" in _nodo_dash:
		return clampf(float(_nodo_dash.get("estres")), 0.0, 100.0)
	return 0.0


func _crear_panel_interaccion() -> void:
	_panel_interaccion = PanelContainer.new()
	_panel_interaccion.name = "PanelInteraccion"
	_panel_interaccion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_interaccion.set_anchors_preset(Control.PRESET_CENTER)
	_panel_interaccion.offset_left = -160.0
	_panel_interaccion.offset_right = 160.0
	_panel_interaccion.offset_top = 80.0
	_panel_interaccion.offset_bottom = 145.0

	var estilo: StyleBoxFlat = StyleBoxFlat.new()
	estilo.bg_color = Color(0.04, 0.06, 0.08, 0.88)
	estilo.border_color = Color(0.3, 0.85, 0.75, 1.0)
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(8)
	estilo.content_margin_left = 12.0
	estilo.content_margin_right = 12.0
	estilo.content_margin_top = 8.0
	estilo.content_margin_bottom = 8.0
	_panel_interaccion.add_theme_stylebox_override("panel", estilo)
	if $Contenedor.theme != null:
		_panel_interaccion.theme = $Contenedor.theme

	var columna: VBoxContainer = VBoxContainer.new()
	columna.add_theme_constant_override("separation", 6)
	_panel_interaccion.add_child(columna)

	_label_interaccion = Label.new()
	_label_interaccion.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_interaccion.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	_label_interaccion.add_theme_font_size_override("font_size", 16)
	columna.add_child(_label_interaccion)

	_barra_interaccion = ProgressBar.new()
	_barra_interaccion.min_value = 0.0
	_barra_interaccion.max_value = 100.0
	_barra_interaccion.show_percentage = false
	_barra_interaccion.custom_minimum_size = Vector2(280.0, 12.0)

	var fondo_barra: StyleBoxFlat = StyleBoxFlat.new()
	fondo_barra.bg_color = Color(0.12, 0.15, 0.18, 0.9)
	fondo_barra.set_corner_radius_all(5)

	var relleno_barra: StyleBoxFlat = StyleBoxFlat.new()
	relleno_barra.bg_color = Color(0.45, 0.85, 0.69, 1.0)
	relleno_barra.set_corner_radius_all(5)

	_barra_interaccion.add_theme_stylebox_override("background", fondo_barra)
	_barra_interaccion.add_theme_stylebox_override("fill", relleno_barra)
	columna.add_child(_barra_interaccion)

	_panel_interaccion.visible = false
	add_child(_panel_interaccion)


func _actualizar_interaccion(delta: float) -> void:
	if _panel_interaccion == null:
		return

	if not is_instance_valid(_nodo_interactuar):
		_panel_interaccion.visible = false
		return

	var progreso: float = _nodo_interactuar.progreso
	var cargando: bool = progreso > 0.01 and _nodo_interactuar.actual != null

	if cargando:
		var porcentaje: int = int(round(clampf(progreso, 0.0, 1.0) * 100.0))
		var obj: Node = _nodo_interactuar.actual
		if obj is EstacionCarga:
			_label_interaccion.text = "Cargando celular... %d%%" % porcentaje
			# Pulso dorado/verde en la barra de batería del HUD
			_tiempo_efecto_carga += delta * 8.0
			var pulso: float = (sin(_tiempo_efecto_carga) + 1.0) * 0.5
			if barra_bateria != null:
				barra_bateria.modulate = Color.WHITE.lerp(Color(1.6, 1.4, 0.4), pulso)
		else:
			_label_interaccion.text = "Interactuando... %d%%" % porcentaje

		_barra_interaccion.value = float(porcentaje)
		_barra_interaccion.visible = true
		_panel_interaccion.visible = true
		return

	# Revisar si está cerca de algún objeto interactivo
	var obj_cercano: Node = _nodo_interactuar.cercano
	if obj_cercano != null and is_instance_valid(obj_cercano):
		if obj_cercano is EstacionCarga:
			if _tiene_celular():
				var estacion_agotada: bool = bool(obj_cercano.call("esta_agotada")) if obj_cercano.has_method("esta_agotada") else (Partida != null and Partida.estacion_usada)
				if estacion_agotada:
					_label_interaccion.text = "Sin energía para cargar"
					_barra_interaccion.visible = false
					_panel_interaccion.visible = true
					return
				elif _leer_bateria() >= 100.0:
					_label_interaccion.text = "Batería al 100%"
					_barra_interaccion.visible = false
					_panel_interaccion.visible = true
					return
				else:
					_label_interaccion.text = "[Mantén E] Para cargar el celular"
					_barra_interaccion.visible = false
					_panel_interaccion.visible = true
					return
		elif "activada" in obj_cercano and not bool(obj_cercano.get("activada")):
			_label_interaccion.text = "[Mantén E] Para activar la terminal"
			_barra_interaccion.visible = false
			_panel_interaccion.visible = true
			return

	_panel_interaccion.visible = false


func _estilo_aviso_metro() -> void:
	var fuente: Font = load("res://assets/font/ShareTechMono-Regular.ttf") as Font
	var mensaje: Label = _aviso_metro.get_node("Mensaje") as Label
	$Contenedor.remove_child(_aviso_metro)
	add_child(_aviso_metro)
	_aviso_metro.top_level = false
	_aviso_metro.custom_minimum_size = Vector2(620.0, 0.0)
	var estilo: StyleBoxFlat = StyleBoxFlat.new()
	estilo.bg_color = Color(0.984, 0.945, 0.902, 0.96)
	estilo.border_color = Color(0.847, 0.263, 0.435)
	estilo.set_border_width_all(3)
	estilo.set_corner_radius_all(14)
	estilo.content_margin_left = 16.0
	estilo.content_margin_right = 16.0
	estilo.content_margin_top = 10.0
	estilo.content_margin_bottom = 12.0
	estilo.shadow_color = Color(0.25, 0.02, 0.1, 0.35)
	estilo.shadow_size = 10
	estilo.shadow_offset = Vector2(4.0, 6.0)
	_aviso_metro.add_theme_stylebox_override("panel", estilo)
	_aviso_metro.remove_child(mensaje)
	var columna: VBoxContainer = VBoxContainer.new()
	columna.add_theme_constant_override("separation", 4)
	columna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aviso_metro.add_child(columna)
	var titulo: Label = Label.new()
	titulo.text = "MENSAJE NUEVO · ???"
	titulo.add_theme_font_size_override("font_size", 18)
	titulo.add_theme_color_override("font_color", Color(0.847, 0.263, 0.435))
	columna.add_child(titulo)
	columna.add_child(mensaje)
	mensaje.text = "Activaste todos los puntos de activación.\n" + CelularMapa.AVISO_METRO + "."
	mensaje.add_theme_font_size_override("font_size", 23)
	mensaje.add_theme_color_override("font_color", Color(0.42, 0.08, 0.2))
	mensaje.custom_minimum_size = Vector2(580.0, 0.0)
	if fuente != null:
		titulo.add_theme_font_override("font", fuente)
		mensaje.add_theme_font_override("font", fuente)
	_tiempo_aviso_metro.wait_time = 10.0
	_aviso_metro.hide()


func _crear_aviso_bateria() -> void:
	var fuente: Font = load("res://assets/font/ShareTechMono-Regular.ttf") as Font
	_aviso_bateria = PanelContainer.new()
	_aviso_bateria.name = "AvisoBateriaBaja"
	_aviso_bateria.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aviso_bateria.custom_minimum_size = Vector2(620.0, 0.0)

	var estilo: StyleBoxFlat = StyleBoxFlat.new()
	estilo.bg_color = Color(1.0, 0.92, 0.90, 0.96)
	estilo.border_color = Color(0.86, 0.14, 0.22)
	estilo.set_border_width_all(3)
	estilo.set_corner_radius_all(14)
	estilo.content_margin_left = 16.0
	estilo.content_margin_right = 16.0
	estilo.content_margin_top = 10.0
	estilo.content_margin_bottom = 12.0
	estilo.shadow_color = Color(0.35, 0.02, 0.06, 0.38)
	estilo.shadow_size = 10
	estilo.shadow_offset = Vector2(4.0, 6.0)
	_aviso_bateria.add_theme_stylebox_override("panel", estilo)

	var columna: VBoxContainer = VBoxContainer.new()
	columna.add_theme_constant_override("separation", 4)
	columna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aviso_bateria.add_child(columna)

	var titulo: Label = Label.new()
	titulo.text = "ALERTA · BATERÍA BAJA"
	titulo.add_theme_font_size_override("font_size", 18)
	titulo.add_theme_color_override("font_color", Color(0.86, 0.14, 0.22))
	columna.add_child(titulo)

	_mensaje_aviso_bateria = Label.new()
	_mensaje_aviso_bateria.text = "Te queda poca batería (30%). Busca una estación de carga o apaga lo que no necesites."
	_mensaje_aviso_bateria.add_theme_font_size_override("font_size", 21)
	_mensaje_aviso_bateria.add_theme_color_override("font_color", Color(0.42, 0.08, 0.2))
	_mensaje_aviso_bateria.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mensaje_aviso_bateria.custom_minimum_size = Vector2(580.0, 0.0)
	columna.add_child(_mensaje_aviso_bateria)

	if fuente != null:
		titulo.add_theme_font_override("font", fuente)
		_mensaje_aviso_bateria.add_theme_font_override("font", fuente)

	add_child(_aviso_bateria)
	_aviso_bateria.hide()

	_tiempo_aviso_bateria = Timer.new()
	_tiempo_aviso_bateria.name = "TiempoAvisoBateria"
	_tiempo_aviso_bateria.wait_time = 6.0
	_tiempo_aviso_bateria.one_shot = true
	_tiempo_aviso_bateria.timeout.connect(_aviso_bateria.hide)
	add_child(_tiempo_aviso_bateria)


func _mostrar_aviso_bateria(bat: float) -> void:
	if not visible or not _tiene_celular() or _aviso_bateria == null:
		return
	if _mensaje_aviso_bateria != null:
		_mensaje_aviso_bateria.text = "Te queda poca batería (%d%%). Busca una estación de carga o apaga lo que no necesites." % int(round(bat))
	_aviso_bateria.show()
	_aviso_bateria.reset_size()
	var pantalla: Vector2 = get_viewport().get_visible_rect().size
	var x: float = (pantalla.x - _aviso_bateria.size.x) * 0.5
	var margen_inferior: float = 28.0
	if _aviso_metro != null and _aviso_metro.visible:
		margen_inferior += _aviso_metro.size.y + 14.0
	_aviso_bateria.position = Vector2(x, pantalla.y + 20.0)
	var entrada: Tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	entrada.tween_property(_aviso_bateria, "position", Vector2(x, pantalla.y - _aviso_bateria.size.y - margen_inferior), 0.45)
	if _tiempo_aviso_bateria != null:
		_tiempo_aviso_bateria.start()


func _inicializar_banner_ubicacion() -> void:
	if _banner_ubicacion == null:
		return
	_estilo_banner_ubicacion()
	_banner_ubicacion.modulate.a = 0.0
	_determinar_y_mostrar_ubicacion(true)


func _estilo_banner_ubicacion() -> void:
	if _banner_ubicacion == null:
		return
	var estilo: StyleBoxFlat = StyleBoxFlat.new()
	estilo.bg_color = Color(0.04, 0.07, 0.1, 0.88)
	estilo.border_width_left = 3
	estilo.border_width_top = 1
	estilo.border_width_right = 1
	estilo.border_width_bottom = 1
	estilo.border_color = Color(0.25, 0.85, 1.0, 0.75)
	estilo.set_corner_radius_all(6)
	estilo.shadow_color = Color(0.0, 0.5, 0.8, 0.25)
	estilo.shadow_size = 12
	estilo.shadow_offset = Vector2(0, 3)
	_banner_ubicacion.add_theme_stylebox_override("panel", estilo)


func _determinar_y_mostrar_ubicacion(forzar: bool = false) -> void:
	var escena: Node = get_tree().current_scene
	if escena == null:
		return
	var ruta: String = escena.scene_file_path.to_lower()
	var texto: String = "ESTACIÓN METRO"

	if "tutorial" in ruta:
		texto = "ESTACIÓN TERMINAL —LÍNEA 0"
	elif "zona_b" in ruta:
		texto = "ESTACIÓN TERMINAL — LÍNEA 1"
	elif "galeria_banos" in ruta:
		return
	elif "galeria_segundo_piso" in ruta:
		texto = "GALERÍA - SEGUNDO PISO (ZONA SEGURA)"
	elif "estacion_galeria" in ruta:
		texto = "ESTACIÓN GALERÍA — LÍNEA 1"
	elif "segundo_piso" in ruta:
		texto = "LÍNEA 1 - SEGUNDO PISO (ZONA SEGURA)"
	elif "zona_c" in ruta:
		texto = "TERMINAL SUR — (SALIDA)"

	if forzar or texto != _zona_actual_nombre:
		_zona_actual_nombre = texto
		mostrar_banner_ubicacion(texto)


func mostrar_banner_ubicacion(texto: String = "") -> void:
	if _banner_ubicacion == null:
		return
	if texto != "" and _texto_ubicacion != null:
		_texto_ubicacion.text = texto
	
	if _tween_banner != null and _tween_banner.is_valid():
		_tween_banner.kill()

	_banner_ubicacion.visible = true
	_tween_banner = create_tween()
	# Aparecer suavemente
	_tween_banner.tween_property(_banner_ubicacion, "modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# Mantenerse visible 4 segundos
	_tween_banner.tween_interval(4.0)
	# Desvanecerse suavemente
	_tween_banner.tween_property(_banner_ubicacion, "modulate:a", 0.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween_banner.tween_callback(func() -> void: _banner_ubicacion.visible = false)
