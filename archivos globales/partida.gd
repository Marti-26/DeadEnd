
extends Node

signal viaje_zona_c_habilitado
signal intentos_cambiados(restantes: int)

const ESCENA_INICIO: String = "res://niveles/zona_b.tscn"
const ESCENA_NUEVA_PARTIDA: String = "res://main.tscn"
const ESCENA_TUTORIAL: String = "res://niveles/tutorial.tscn"
const ESCENA_FINAL: String = "res://niveles/zona_c_final.tscn"
const ESCENA_ESTACION_2: String = "res://niveles/estacion_galeria.tscn"
const ESCENA_ESTACION_2_PISO: String = "res://niveles/galeria_segundo_piso.tscn"
const ESCENA_ESTACION_2_BANOS: String = "res://niveles/galeria_banos.tscn"
const PUNTO_ESTACION_2: String = "LlegadaAnden"
const MAX_INTENTOS: int = 3
const LIMITE_ESTRES: float = 70.0
const ESTRES_AL_VOLVER: float = 50.0
const TOTAL_TERMINALES: int = 2
## Puntos de activación que pide cada estación antes de dejar tomar el metro.
const TERMINALES_ESTACION_1: Array[int] = [1, 2]
const TERMINALES_ESTACION_2: Array[int] = [3, 4, 5]
const ARCHIVO_GUARDADO: String = "user://partida.save"

# Estado del personaje
var bateria: float = -1.0
var estres: float = 0.0
var recuperando: bool = false
var celular_recogido: bool = false
var encuentros_chico: int = 0
var chico_revelado: bool = false
var llegada: String = ""
var guardado: Dictionary = {}
var estacion_usada: bool = false
var estacion_2_usada: bool = false
var muertes: int = 0:
	set(valor):
		if muertes == valor:
			return
		muertes = valor
		intentos_cambiados.emit(obtener_intentos_restantes())
var _perdiendo: bool = false
var _apagon = null
var _velo: ColorRect = null
var _tween_velo: Tween = null
var _ruta_pendiente: String = ""
var _pausa_negro: float = 0.0

# Terminales necesarias para viajar a Zona C
var terminal_1_activada: bool = false
var terminal_2_activada: bool = false
# Estación 2 (Galería)
var terminal_3_activada: bool = false
var terminal_4_activada: bool = false
var terminal_5_activada: bool = false
var aviso_metro_leido: bool = false


func en_estacion_2() -> bool:
	var escena_actual: Node = get_tree().current_scene if get_tree() != null else null
	return escena_actual != null and escena_actual.scene_file_path in [ESCENA_ESTACION_2, ESCENA_ESTACION_2_PISO, ESCENA_ESTACION_2_BANOS]


## Terminales que cuentan en la escena actual (la Galería tiene las suyas).
func terminales_estacion_actual() -> Array[int]:
	return TERMINALES_ESTACION_2 if en_estacion_2() else TERMINALES_ESTACION_1


func terminal_activada(numero: int) -> bool:
	match numero:
		1: return terminal_1_activada
		2: return terminal_2_activada
		3: return terminal_3_activada
		4: return terminal_4_activada
		5: return terminal_5_activada
	return false


func total_terminales() -> int:
	return terminales_estacion_actual().size()


func contar_terminales_activadas() -> int:
	var cuenta: int = 0
	for numero: int in terminales_estacion_actual():
		cuenta += int(terminal_activada(numero))
	return cuenta


func estacion_1_completada() -> bool:
	return terminal_1_activada and terminal_2_activada


func estacion_2_completada() -> bool:
	return terminal_3_activada and terminal_4_activada and terminal_5_activada


func obtener_intentos_restantes() -> int:
	return MAX_INTENTOS - muertes


func terminales_completadas() -> bool:
	return contar_terminales_activadas() == total_terminales()


## A dónde lleva el metro cuando la estación actual ya está completa.
func siguiente_escena_metro() -> String:
	if en_estacion_2():
		return ESCENA_FINAL
	return ESCENA_ESTACION_2


func estacion_carga_usada(id_estacion: int) -> bool:
	return estacion_2_usada if id_estacion == 2 else estacion_usada


func marcar_estacion_carga(id_estacion: int) -> void:
	if id_estacion == 2:
		estacion_2_usada = true
	else:
		estacion_usada = true


func activar_terminal(numero: int) -> void:
	if numero < 1 or numero > 5:
		push_warning("Número de terminal inválido: " + str(numero))
		return
	if terminal_activada(numero):
		return
	match numero:
		1: terminal_1_activada = true
		2: terminal_2_activada = true
		3: terminal_3_activada = true
		4: terminal_4_activada = true
		5: terminal_5_activada = true
	print("Punto de activación %d activado" % numero)

	var escena_actual: Node = get_tree().current_scene
	if escena_actual != null and escena_actual.scene_file_path != ESCENA_TUTORIAL:
		if guardado.is_empty():
			var en_galeria: bool = en_estacion_2()
			guardado = {
				"escena": ESCENA_ESTACION_2 if en_galeria else ESCENA_INICIO,
				"punto": PUNTO_ESTACION_2 if en_galeria else "",
				"celular_recogido": celular_recogido
			}
		_escribir_guardado()

	if terminales_completadas():
		aviso_metro_leido = false
		print("AMBAS TERMINALES ACTIVADAS")
		print("El metro ya puede llevarte a Zona C")
		viaje_zona_c_habilitado.emit()

func guardar_estado_personaje(p: Personaje) -> void:
	if p == null or _perdiendo:
		return

	bateria = p.bateria
	estres = p.estres
	celular_recogido = p.tiene_celular

	print(
		"Partida: estado de personaje guardado · batería ",
		snappedf(bateria, 0.1),
		" % · estrés ",
		snappedf(estres, 0.1),
		" · celular: ",
		celular_recogido
	)


func cargar_estado_personaje(p: Personaje) -> void:
	if p == null:
		return

	if bateria >= 0.0:
		p.bateria = bateria
	else:
		bateria = p.bateria

	p.estres = estres
	p.tiene_celular = celular_recogido

	print(
		"Partida: estado de personaje cargado · batería ",
		snappedf(p.bateria, 0.1),
		" % · estrés ",
		snappedf(p.estres, 0.1),
		" · celular: ",
		p.tiene_celular
	)


## pausa: segundos que la pantalla se queda en negro antes de cargar (0 = corte normal).
func cambiar_escena(ruta: String, punto: String = "", pausa: float = 0.0) -> void:
	llegada = punto
	_pausa_negro = maxf(pausa, 0.0)

	print(
		"Cambio de escena -> ",
		ruta,
		" · batería ",
		snappedf(bateria, 0.1),
		" % · estrés ",
		snappedf(estres, 0.1)
	)

	_ruta_pendiente = ruta
	_transicion()


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color.BLACK)
	var capa: CanvasLayer = CanvasLayer.new()
	capa.layer = 100
	add_child(capa)
	_velo = ColorRect.new()
	_velo.color = Color(0.0, 0.0, 0.0, 0.0)
	_velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_velo)
	add_child((load("res://interfaz/menu_pausa.gd") as GDScript).new())


func _transicion() -> void:
	if _tween_velo != null and _tween_velo.is_valid():
		_tween_velo.kill()
	_tween_velo = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween_velo.tween_property(_velo, "color:a", 1.0, 0.12 * (1.0 - _velo.color.a))
	await _tween_velo.finished
	if _ruta_pendiente == "":
		return
	if _pausa_negro > 0.0:
		var espera: float = _pausa_negro
		_pausa_negro = 0.0
		await get_tree().create_timer(espera, true).timeout
		if _ruta_pendiente == "":
			return
	var ruta: String = _ruta_pendiente
	_ruta_pendiente = ""
	get_tree().change_scene_to_file(ruta)
	for i: int in 3:
		await get_tree().process_frame
	if _ruta_pendiente != "":
		return
	_tween_velo = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween_velo.tween_property(_velo, "color:a", 0.0, 0.35)


func guardar(punto: String) -> void:
	guardado = {
		"escena": get_tree().current_scene.scene_file_path,
		"punto": punto,
		"bateria": bateria,
		"estres": estres,
		"celular_recogido": celular_recogido,
		"estacion_usada": estacion_usada,
		"estacion_2_usada": estacion_2_usada
	}
	_escribir_guardado()

	print(
		"Partida guardada · batería ",
		snappedf(bateria, 0.1),
		" % · estrés ",
		snappedf(estres, 0.1)
	)

func _escribir_guardado() -> void:
	if not guardado.is_empty():
		guardado["muertes"] = muertes
		guardado["terminal_1_activada"] = terminal_1_activada
		guardado["terminal_2_activada"] = terminal_2_activada
		guardado["terminal_3_activada"] = terminal_3_activada
		guardado["terminal_4_activada"] = terminal_4_activada
		guardado["terminal_5_activada"] = terminal_5_activada
		guardado["chico_revelado"] = chico_revelado
	var archivo: FileAccess = FileAccess.open(ARCHIVO_GUARDADO, FileAccess.WRITE)
	if archivo == null:
		push_warning("No se pudo escribir el guardado: " + ARCHIVO_GUARDADO)
		return
	archivo.store_string(JSON.stringify(guardado))


func hay_partida_guardada() -> bool:
	return not _leer_guardado().is_empty()


func _leer_guardado() -> Dictionary:
	if not FileAccess.file_exists(ARCHIVO_GUARDADO):
		return {}
	var datos: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVO_GUARDADO))
	if datos is Dictionary and (datos as Dictionary).has("escena"):
		return datos as Dictionary
	return {}


func nueva_partida() -> void:
	guardado = {}
	muertes = 0
	bateria = -1.0
	estres = 0.0
	recuperando = false
	celular_recogido = false
	encuentros_chico = 0
	chico_revelado = false
	llegada = ""
	estacion_usada = false
	estacion_2_usada = false
	terminal_1_activada = false
	terminal_2_activada = false
	terminal_3_activada = false
	terminal_4_activada = false
	terminal_5_activada = false
	aviso_metro_leido = false
	for clave: StringName in [&"tutorial_previo", &"paso_tutorial", &"logros_tutorial", &"posicion_vagon_final"]:
		if has_meta(clave):
			remove_meta(clave)


func cargar_partida() -> bool:
	var datos: Dictionary = _leer_guardado()
	if datos.is_empty():
		return false
	nueva_partida()
	guardado = datos
	muertes = clampi(int(datos.get("muertes", 0)), 0, MAX_INTENTOS - 1)
	bateria = float(datos.get("bateria", -1.0))
	estres = float(datos.get("estres", 0.0))
	celular_recogido = bool(datos.get("celular_recogido", false))
	terminal_1_activada = bool(datos.get("terminal_1_activada", false))
	terminal_2_activada = bool(datos.get("terminal_2_activada", false))
	estacion_usada = bool(datos.get("estacion_usada", false))
	estacion_2_usada = bool(datos.get("estacion_2_usada", false))
	terminal_3_activada = bool(datos.get("terminal_3_activada", false))
	terminal_4_activada = bool(datos.get("terminal_4_activada", false))
	terminal_5_activada = bool(datos.get("terminal_5_activada", false))
	chico_revelado = bool(datos.get("chico_revelado", false))
	cambiar_escena(str(datos.get("escena", ESCENA_INICIO)), str(datos.get("punto", "")))
	return true


func perder(motivo: String = "estres") -> void:
	var escena_actual: Node = get_tree().current_scene
	if _perdiendo or _ruta_pendiente != "" or escena_actual == null:
		return
	var ruta_actual: String = escena_actual.scene_file_path
	if ruta_actual == ESCENA_FINAL:
		return

	_perdiendo = true
	recuperando = false
	muertes += 1
	var intentos_restantes: int = obtener_intentos_restantes()
	if intentos_restantes == 0:
		guardado = {}
		if FileAccess.file_exists(ARCHIVO_GUARDADO):
			_escribir_guardado()
	elif not guardado.is_empty():
		_escribir_guardado()

	if _apagon == null:
		_apagon = preload("res://archivos globales/apagon.gd").new()
		add_child(_apagon)
	if motivo == "chico":
		await _apagon.cortar()
	else:
		await _apagon.apagar()

	# Mostrar mensaje explícito de causa de muerte con estilo de enemigo (rojo)
	var titulo_muerte: String = "HAS MUERTO"
	var texto_muerte: String = "No lograste sobrevivir en el metro."
	if motivo == "estres":
		titulo_muerte = "COLAPSO NERVIOSO"
		texto_muerte = "Moriste por llegar al 100% del estrés. El pánico te consumió."
	elif motivo == "criatura":
		titulo_muerte = "ATRAPADO"
		texto_muerte = "Moriste porque la criatura te atrapó en la oscuridad."
	elif motivo == "chico":
		titulo_muerte = "NO DEBISTE CONFIAR"
		texto_muerte = ""
	if intentos_restantes == 0:
		texto_muerte += ("\n" if texto_muerte != "" else "") + "Muerte definitiva. Se perdió el progreso. La partida vuelve al inicio."
	else:
		texto_muerte += ("\n" if texto_muerte != "" else "") + "Intentos restantes: %d de %d" % [intentos_restantes, MAX_INTENTOS]
	await _mostrar_muerte(titulo_muerte, texto_muerte, 3.5)

	if intentos_restantes == 0:
		nueva_partida()
		cambiar_escena(ESCENA_NUEVA_PARTIDA)
	elif ruta_actual == ESCENA_TUTORIAL:
		estres = 0.0
		cambiar_escena(ESCENA_TUTORIAL)
	elif guardado.is_empty():
		print("Perdió: vuelve al inicio")

		bateria = -1.0
		estres = 0.0
		celular_recogido = false
		terminal_1_activada = false
		terminal_2_activada = false
		terminal_3_activada = false
		terminal_4_activada = false
		terminal_5_activada = false

		cambiar_escena(ESCENA_INICIO)

	else:
		bateria = float(guardado.get("bateria", -1.0))
		estres = float(guardado.get("estres", 0.0))
		celular_recogido = bool(guardado.get("celular_recogido", false))

		terminal_1_activada = bool(
			guardado.get("terminal_1_activada", false)
		)

		terminal_2_activada = bool(
			guardado.get("terminal_2_activada", false)
		)
		terminal_3_activada = bool(guardado.get("terminal_3_activada", false))
		terminal_4_activada = bool(guardado.get("terminal_4_activada", false))
		terminal_5_activada = bool(guardado.get("terminal_5_activada", false))

		if estres > LIMITE_ESTRES:
			estres = ESTRES_AL_VOLVER

		print("Perdió: vuelve al último guardado")

		var escena_guardada: String = str(
			guardado.get("escena", ESCENA_INICIO)
		)

		var punto_guardado: String = str(
			guardado.get("punto", "")
		)

		cambiar_escena(escena_guardada, punto_guardado)

	var bus_juego: int = AudioServer.get_bus_index("Juego")
	if bus_juego >= 0:
		AudioServer.set_bus_mute(bus_juego, false)
	await _apagon.encender()
	_perdiendo = false


func _unhandled_input(event: InputEvent) -> void:
	if _perdiendo or get_tree().current_scene == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event: InputEventKey = event as InputEventKey

		if key_event.physical_keycode == KEY_F9:
			cambiar_escena(
				get_tree().current_scene.scene_file_path
			)

		elif key_event.physical_keycode == KEY_F10:
			perder()


func _mostrar_muerte(titulo: String, texto: String, duracion: float) -> void:
	var fuente: Font = load("res://assets/font/ShareTechMono-Regular.ttf") as Font
	var capa: CanvasLayer = CanvasLayer.new()
	capa.layer = 70
	add_child(capa)
	var caja: VBoxContainer = VBoxContainer.new()
	caja.set_anchors_preset(Control.PRESET_FULL_RECT)
	caja.alignment = BoxContainer.ALIGNMENT_CENTER
	caja.add_theme_constant_override("separation", 18)
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja.modulate.a = 0.0
	capa.add_child(caja)
	var etiqueta_titulo: Label = _texto_muerte(titulo, fuente, 64, Color(1.0, 0.16, 0.2), Color(0.45, 0.0, 0.04, 0.9), 12)
	caja.add_child(etiqueta_titulo)
	var etiqueta_texto: Label = _texto_muerte(texto, fuente, 28, Color(1.0, 0.86, 0.86), Color(0.12, 0.0, 0.02, 0.9), 8)
	etiqueta_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta_texto.custom_minimum_size = Vector2(minf(900.0, get_viewport().get_visible_rect().size.x - 80.0), 0.0)
	etiqueta_texto.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	caja.add_child(etiqueta_texto)
	var entrada: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	entrada.tween_property(caja, "modulate:a", 1.0, 0.4)
	await get_tree().create_timer(duracion, true).timeout
	var salida: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	salida.tween_property(caja, "modulate:a", 0.0, 0.35)
	await salida.finished
	capa.queue_free()


func _texto_muerte(contenido: String, fuente: Font, tamano: int, color: Color, borde: Color, grosor: int) -> Label:
	var etiqueta: Label = Label.new()
	etiqueta.text = contenido
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if fuente != null:
		etiqueta.add_theme_font_override("font", fuente)
	etiqueta.add_theme_font_size_override("font_size", tamano)
	etiqueta.add_theme_color_override("font_color", color)
	etiqueta.add_theme_color_override("font_outline_color", borde)
	etiqueta.add_theme_constant_override("outline_size", grosor)
	return etiqueta
