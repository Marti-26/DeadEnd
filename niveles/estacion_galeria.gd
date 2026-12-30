@tool
extends Node3D
## ESTACIÓN GALERÍA — segunda estación de la Línea 1 (entre la Terminal y la Terminal Sur).
##
## A diferencia de la primera estación (un andén plano con escalera a otro piso), la Galería
## es un andén de DOS NIVELES dentro del mismo espacio:
##   · Andén bajo (y = 0): donde para el metro. Patrulla una criatura que ve.
##   · Galería alta (y = 0.6): pasillo con columnas pegado al muro del fondo. Ahí viven
##     las criaturas que escuchan. Se sube/baja por tres rampas.
##   · Pasillo de mantenimiento (izquierda): callejón oscuro con un punto de activación.
##   · Escalera azul (derecha): sube al segundo piso, la zona segura con la estación de
##     carga/guardado (escena galeria_segundo_piso.tscn), igual que en la primera estación.
##
## Todo el decorado se construye por código (como zona_segura.gd y metro.gd) dentro del
## nodo "Decorado"; los nodos de juego (gata, metro, criaturas, terminales, carga...)
## están en la escena para poder moverlos desde el editor.

const LADRILLO: Shader = preload("res://zona_b/ladrillo.gdshader")
const CONO_LUZ: Shader = preload("res://zona_b/cono_luz.gdshader")
const FUENTE: FontFile = preload("res://assets/font/ShareTechMono-Regular.ttf")
const POSTER_PARED: Script = preload("res://objetos/poster_pared.gd")
const LUZ_PARPADEANTE: Script = preload("res://objetos/luz_parpadeante.gd")
const CHARCO: Script = preload("res://objetos/charco.gd")
const EXPENDEDORAS: Array[PackedScene] = [
	preload("res://assets/expendedoras/expendedora_pociones.tscn"),
	preload("res://assets/expendedoras/expendedora_soda.tscn"),
	preload("res://assets/expendedoras/expendedora_expreso.tscn"),
]

# ── Medidas (mundo) ──────────────────────────────────────────────
const X_IZQ: float = -30.0            # fin del andén por la izquierda
const X_SALA: float = 31.0            # fin de la galería alta por la derecha
const X_FIN: float = 35.2             # fin del andén bajo (muro de la escalera)
const ESCALERA_X: float = 33.2        # centro de la escalera a la zona segura
const ESCALERA_ANCHO: float = 2.9
const ESCALERA_Z0: float = 1.0        # pie de la escalera (andén bajo)
const ESCALERA_Z1: float = -4.6       # comienzo del descanso
const ESCALERA_FONDO: float = -7.6    # muro del fondo del descanso
const ESCALERA_ALTO: float = 3.6
const ESCENA_ZONA_SEGURA: String = "res://niveles/galeria_segundo_piso.tscn"
const X_PASILLO: float = -40.0        # fondo del pasillo de mantenimiento
const Z_FONDO: float = -6.0           # cara del muro del fondo
const Z_GALERIA: float = -2.0         # borde de la galería alta
const Y_GALERIA: float = 0.6
const Z_BORDE: float = 5.85           # borde del andén (vía)
const ALTO_MURO: float = 6.4
const RAMPAS: Array[Vector2] = [Vector2(-12.0, 2.4), Vector2(0.0, 4.0), Vector2(27.5, 2.4)]  # x, ancho
const LARGO_RAMPA: float = 2.4
const COLUMNAS_X: Array[float] = [-26.0, -18.0, -6.0, 6.0, 18.0, 23.0]

# ── Paleta: ámbar polvoriento + acentos fríos (la Línea 1 era verde azulado) ──
const AMBAR: Color = Color(1.0, 0.8, 0.56)
const AMBAR_SUAVE: Color = Color(1.0, 0.88, 0.7)
const SODIO: Color = Color(1.0, 0.56, 0.24)
const TUBO_FRIO: Color = Color(0.82, 0.92, 0.86)
const CIAN: Color = Color(0.4, 0.95, 1.0)
const MAGENTA: Color = Color(1.0, 0.3, 0.62)
const MENTA: Color = Color(0.55, 1.0, 0.85)
const AZUL: Color = Color(0.45, 0.62, 1.0)
const AZUL_NEON: Color = Color(0.55, 0.85, 1.0)
const ROJO: Color = Color(1.0, 0.14, 0.1)
const CREMA: Color = Color(0.95, 0.9, 0.8)
const NOCHE: Color = Color(0.03, 0.025, 0.03)
const METAL: Color = Color(0.22, 0.2, 0.19)
const LATON: Color = Color(0.62, 0.48, 0.26)

var _p: Node3D
var _choques: StaticBody3D
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _mats: Dictionary = {}


func _ready() -> void:
	_construir()
	if Engine.is_editor_hint():
		return
	_iniciar_juego.call_deferred()


# ════════════════════════════════════════════════════════════════
#  JUEGO: llegada en metro, guardado automático, aviso inicial
# ════════════════════════════════════════════════════════════════

func _iniciar_juego() -> void:
	var metro: Metro = get_node_or_null("Metro") as Metro
	var gata: Personaje = get_node_or_null("Personaje") as Personaje
	if metro == null or gata == null:
		return
	if Partida.has_meta("posicion_vagon_final"):
		_llegar_en_metro(metro, gata)
	else:
		# Se cargó la partida o se reapareció: el metro sigue su ciclo normal.
		metro.primera_llegada = 6.0


func _llegar_en_metro(metro: Metro, gata: Personaje) -> void:
	var lugar: Vector3 = Partida.get_meta("posicion_vagon_final", Vector3(0.0, 0.3, 0.0))
	Partida.remove_meta("posicion_vagon_final")
	lugar.x = clampf(lugar.x, -Metro.LARGO / 2.0 + 0.6, Metro.LARGO / 2.0 - 0.6)
	lugar.z = clampf(lugar.z, -Metro.ANCHO / 2.0 + 0.2, Metro.ANCHO / 2.0 - 0.2)
	metro.distancia = 26.0
	metro.tiempo_frenado = 4.0
	metro.tren.position.x = metro.x_parada + metro.distancia
	metro._x_antes = metro.tren.position.x
	gata.global_position = metro.tren.to_global(lugar)
	gata.velocity = Vector3.ZERO
	metro._capas_plataforma = gata.platform_floor_layers
	gata.platform_floor_layers = 0
	gata.set_physics_process(false)
	metro.viajando = true
	metro.viaje_final_pendiente = false
	metro.cambiando_zona_c = false
	metro._entrar_vista()
	metro.llego.connect(_al_llegar_metro.bind(metro, gata), CONNECT_ONE_SHOT)
	metro._cambiar(Metro.Estado.LLEGANDO)
	_quitar_velo_metro()


func _al_llegar_metro(metro: Metro, gata: Personaje) -> void:
	gata.set_physics_process(true)
	metro.tiempo_detenido = 20.0
	metro.distancia = 70.0
	metro.tiempo_frenado = 6.0
	# Punto de control: si muere aquí, vuelve a la Galería y no a la primera estación.
	Partida.guardar_estado_personaje(gata)
	Partida.guardar(Partida.PUNTO_ESTACION_2)


func _quitar_velo_metro() -> void:
	var capa: CanvasLayer = get_tree().root.get_node_or_null("TransicionMetroFinal") as CanvasLayer
	if capa == null:
		return
	var negro: ColorRect = capa.get_node_or_null("Fondo") as ColorRect
	if negro == null:
		capa.queue_free()
		return
	var t: Tween = create_tween()
	t.tween_interval(0.3)
	t.tween_property(negro, "color:a", 0.0, 1.4)
	t.tween_callback(capa.queue_free)


# ════════════════════════════════════════════════════════════════
#  DECORADO
# ════════════════════════════════════════════════════════════════

func _construir() -> void:
	var viejo: Node = get_node_or_null("Decorado")
	if viejo != null:
		remove_child(viejo)
		viejo.free()
	_rng.seed = 2207
	_mats.clear()
	_p = Node3D.new()
	_p.name = "Decorado"
	add_child(_p)
	_choques = StaticBody3D.new()
	_choques.name = "Choques"
	_p.add_child(_choques)
	var muro: StaticBody3D = get_node_or_null("MuroFondo") as StaticBody3D
	if muro != null:
		for h: Node in muro.get_children():
			if h.owner == null:
				muro.remove_child(h)
				h.free()
	var columnas: StaticBody3D = get_node_or_null("Columnas") as StaticBody3D
	if columnas != null:
		for h: Node in columnas.get_children():
			if h.owner == null:
				columnas.remove_child(h)
				h.free()

	_pisos()
	_muro_fondo(muro)
	_galeria()
	_rampas()
	_columnas(columnas)
	_pasillo_mantenimiento()
	_extremo_izquierdo()
	_borde_y_via()
	_barreras()
	_tuneles()
	_luces_anden()
	_luces_galeria()
	_kiosco(Vector3(-22.0, Y_GALERIA, Z_FONDO))
	_taquillas(Vector3(11.0, Y_GALERIA, Z_FONDO))
	_mapa_linea(Vector3(4.6, Y_GALERIA + 1.6, Z_FONDO + 0.05))
	_reloj(Vector3(-3.2, Y_GALERIA + 3.6, Z_FONDO + 0.05))
	_expendedoras()
	_posters()
	_charcos()
	_escalera_zona_segura()


# ── Pisos ───────────────────────────────────────────────────────

func _pisos() -> void:
	var baldosa: ShaderMaterial = _ladrillo(Color(0.27, 0.26, 0.24), Color(0.08, 0.075, 0.07), Vector2(1.0, 1.0), true, 0.14)
	var terracota: ShaderMaterial = _ladrillo(Color(0.33, 0.22, 0.17), Color(0.1, 0.065, 0.05), Vector2(0.5, 0.5), true, 0.1)
	# Andén bajo en tramos de 6 m (límite de luces por objeto en Compatibility).
	var x: float = X_IZQ
	while x < X_FIN - 0.01:
		var ancho: float = minf(6.0, X_FIN - x)
		_bloque(Vector3(ancho, 1.0, Z_BORDE + 0.3 - Z_GALERIA), Vector3(x + ancho / 2.0, -0.5, (Z_BORDE + 0.3 + Z_GALERIA) / 2.0), baldosa)
		x += ancho
	# Galería alta (incluye el pasillo de mantenimiento).
	x = X_PASILLO
	while x < X_SALA - 0.01:
		var ancho_g: float = minf(6.0, X_SALA - x)
		_bloque(Vector3(ancho_g, 1.0, Z_GALERIA - Z_FONDO), Vector3(x + ancho_g / 2.0, Y_GALERIA - 0.5, (Z_GALERIA + Z_FONDO) / 2.0), terracota)
		x += ancho_g
	# Cara frontal de la galería (escalón de 0.6 m), con huecos en las rampas.
	var cara: StandardMaterial3D = _mat("cara", Color(0.16, 0.13, 0.11))
	var franja: StandardMaterial3D = _mat("franja_ambar", AMBAR, AMBAR, 1.4)
	for tramo: Vector2 in _tramos_sin_rampas(X_IZQ, X_SALA):
		var l: float = tramo.y - tramo.x
		_caja(Vector3(l, 0.02, 0.06), Vector3((tramo.x + tramo.y) / 2.0, Y_GALERIA + 0.005, Z_GALERIA + 0.06), franja)
		_caja(Vector3(l, Y_GALERIA, 0.05), Vector3((tramo.x + tramo.y) / 2.0, Y_GALERIA / 2.0, Z_GALERIA + 0.03), cara)


func _tramos_sin_rampas(desde: float, hasta: float) -> Array[Vector2]:
	var r: Array[Vector2] = []
	var x: float = desde
	for rampa: Vector2 in RAMPAS:
		var a: float = rampa.x - rampa.y / 2.0
		var b: float = rampa.x + rampa.y / 2.0
		if a > x:
			r.append(Vector2(x, a))
		x = b
	if hasta > x:
		r.append(Vector2(x, hasta))
	return r


# ── Muro del fondo: zócalo de azulejo ocre + ladrillo oscuro arriba ──

func _muro_fondo(muro: StaticBody3D) -> void:
	var azulejo: ShaderMaterial = _ladrillo(Color(0.55, 0.43, 0.27), Color(0.2, 0.15, 0.1), Vector2(0.3, 0.15), false, 0.08)
	var ladrillo: ShaderMaterial = _ladrillo(Color(0.2, 0.165, 0.145), Color(0.07, 0.055, 0.05), Vector2(0.5, 0.22), false, 0.1)
	var desde: float = X_PASILLO
	var hasta: float = X_SALA
	var z: float = Z_FONDO - 0.2
	var alto_zocalo: float = 2.3
	var x: float = desde
	while x < hasta - 0.01:
		var ancho: float = minf(7.0, hasta - x)
		var cx: float = x + ancho / 2.0
		_caja(Vector3(ancho, alto_zocalo, 0.4), Vector3(cx, Y_GALERIA + alto_zocalo / 2.0, z), azulejo)
		_caja(Vector3(ancho, ALTO_MURO - alto_zocalo, 0.4), Vector3(cx, Y_GALERIA + alto_zocalo + (ALTO_MURO - alto_zocalo) / 2.0, z), ladrillo)
		x += ancho
	# Moldura de latón entre azulejo y ladrillo + cornisa alta.
	var laton: StandardMaterial3D = _mat("laton", LATON, Color.BLACK, 0.0, 0.7, 0.35)
	_caja(Vector3(hasta - desde, 0.08, 0.1), Vector3((desde + hasta) / 2.0, Y_GALERIA + alto_zocalo, Z_FONDO + 0.04), laton)
	_caja(Vector3(hasta - desde, 0.25, 0.3), Vector3((desde + hasta) / 2.0, Y_GALERIA + 0.12, Z_FONDO + 0.05), _mat("zocalo", Color(0.1, 0.08, 0.07)))
	# Colisión del muro: va en el StaticBody "MuroFondo" de la escena (los puntos de
	# activación lo usan para saber si la linterna les llega).
	var forma: CollisionShape3D = CollisionShape3D.new()
	var caja: BoxShape3D = BoxShape3D.new()
	caja.size = Vector3(hasta - desde, ALTO_MURO, 0.4)
	forma.shape = caja
	forma.position = Vector3((desde + hasta) / 2.0, Y_GALERIA + ALTO_MURO / 2.0, z)
	if muro != null:
		muro.add_child(forma)
	else:
		_choques.add_child(forma)
	# Arcos ciegos sobre la galería: le dan nombre a la estación.
	var arco_mat: StandardMaterial3D = _mat("arco", Color(0.13, 0.09, 0.075))
	var ax: float = -27.0
	while ax <= 27.0:
		_arco_ciego(Vector3(ax, Y_GALERIA + alto_zocalo + 0.35, Z_FONDO + 0.03), arco_mat)
		ax += 6.0


func _arco_ciego(base: Vector3, m: Material) -> void:
	var piezas: int = 7
	for i: int in piezas:
		var a: float = PI * float(i) / float(piezas - 1)
		var pos: Vector3 = base + Vector3(cos(a) * 1.9, 1.6 + sin(a) * 1.2, 0.0)
		var ladrillo: MeshInstance3D = _caja(Vector3(0.62, 0.22, 0.06), pos, m)
		ladrillo.rotation.z = a - PI / 2.0
	for s: float in [-1.0, 1.0]:
		_caja(Vector3(0.22, 1.6, 0.06), base + Vector3(s * 1.9, 0.8, 0.0), m)


# ── Galería alta: barandas con huecos para las rampas ──

func _galeria() -> void:
	var metal: StandardMaterial3D = _mat("baranda", Color(0.3, 0.26, 0.22), Color.BLACK, 0.0, 0.6, 0.4)
	var led: StandardMaterial3D = _mat("led_cian", CIAN, CIAN, 1.2)
	for tramo: Vector2 in _tramos_sin_rampas(X_IZQ, X_SALA):
		var l: float = tramo.y - tramo.x
		var cx: float = (tramo.x + tramo.y) / 2.0
		var z: float = Z_GALERIA + 0.12
		_caja(Vector3(l, 0.05, 0.06), Vector3(cx, Y_GALERIA + 0.95, z), metal)
		_caja(Vector3(l, 0.03, 0.04), Vector3(cx, Y_GALERIA + 0.5, z), metal)
		# Luz de emergencia en el piso de la galería (detalle frío).
		_caja(Vector3(l - 0.2, 0.015, 0.03), Vector3(cx, Y_GALERIA + 0.01, z - 0.12), led)
		var px: float = tramo.x + 0.05
		while px <= tramo.y:
			_caja(Vector3(0.05, 0.95, 0.05), Vector3(px, Y_GALERIA + 0.475, z), metal)
			px += 1.25
		_forma(Vector3(l, 1.2, 0.12), Vector3(cx, Y_GALERIA + 0.6, z))


func _rampas() -> void:
	var piso: StandardMaterial3D = _mat("rampa", Color(0.2, 0.17, 0.15), Color.BLACK, 0.0, 0.0, 0.9)
	var borde: StandardMaterial3D = _mat("borde_rampa", AMBAR, AMBAR, 1.0)
	var metal: StandardMaterial3D = _mat("baranda", Color(0.3, 0.26, 0.22), Color.BLACK, 0.0, 0.6, 0.4)
	var pendiente: float = atan2(Y_GALERIA, LARGO_RAMPA)
	for rampa: Vector2 in RAMPAS:
		var x: float = rampa.x
		var w: float = rampa.y
		# Escalones visibles (4) y una rampa invisible para caminar sin trabarse.
		var pasos: int = 4
		for i: int in pasos:
			var alto: float = Y_GALERIA * float(pasos - i) / float(pasos)
			var z0: float = Z_GALERIA + LARGO_RAMPA * float(i) / float(pasos)
			var prof: float = LARGO_RAMPA / float(pasos)
			_caja(Vector3(w, alto, prof), Vector3(x, alto / 2.0, z0 + prof / 2.0), piso)
			_caja(Vector3(w, 0.015, 0.05), Vector3(x, alto + 0.008, z0 + 0.03), borde)
		var largo: float = sqrt(LARGO_RAMPA * LARGO_RAMPA + Y_GALERIA * Y_GALERIA)
		var forma: CollisionShape3D = _forma(Vector3(w, 0.2, largo + 0.2), Vector3(x, Y_GALERIA / 2.0 - 0.1, Z_GALERIA + LARGO_RAMPA / 2.0))
		forma.rotation.x = pendiente
		# Pasamanos laterales.
		for s: float in [-1.0, 1.0]:
			var pas: MeshInstance3D = _caja(Vector3(0.05, 0.05, largo), Vector3(x + s * (w / 2.0 - 0.05), Y_GALERIA / 2.0 + 0.9, Z_GALERIA + LARGO_RAMPA / 2.0), metal)
			pas.rotation.x = pendiente
			_caja(Vector3(0.05, 0.9, 0.05), Vector3(x + s * (w / 2.0 - 0.05), 0.45, Z_GALERIA + LARGO_RAMPA - 0.05), metal)


func _columnas(cuerpo: StaticBody3D) -> void:
	var piedra: ShaderMaterial = _ladrillo(Color(0.36, 0.32, 0.27), Color(0.13, 0.11, 0.09), Vector2(0.35, 0.3), false, 0.05)
	var laton: StandardMaterial3D = _mat("laton", LATON, Color.BLACK, 0.0, 0.7, 0.35)
	var alto: float = ALTO_MURO + 0.2
	for x: float in COLUMNAS_X:
		var pos: Vector3 = Vector3(x, 0.0, Z_GALERIA - 0.1)
		_caja(Vector3(0.7, alto, 0.7), pos + Vector3(0, alto / 2.0, 0), piedra)
		_caja(Vector3(0.86, 0.22, 0.86), pos + Vector3(0, 0.11, 0), laton)
		_caja(Vector3(0.9, 0.3, 0.9), pos + Vector3(0, alto - 0.6, 0), laton)
		var forma: CollisionShape3D = CollisionShape3D.new()
		var caja: BoxShape3D = BoxShape3D.new()
		caja.size = Vector3(0.7, alto, 0.7)
		forma.shape = caja
		forma.position = pos + Vector3(0, alto / 2.0, 0)
		if cuerpo != null:
			cuerpo.add_child(forma)
		else:
			_choques.add_child(forma)
	# Viga que une las columnas (la "galería" de arcos).
	var viga: StandardMaterial3D = _mat("viga", Color(0.12, 0.09, 0.075))
	_caja(Vector3(X_SALA - X_IZQ, 0.35, 0.5), Vector3((X_IZQ + X_SALA) / 2.0, alto - 0.2, Z_GALERIA - 0.1), viga)


# ── Pasillo de mantenimiento (izquierda, a nivel de galería) ──

func _pasillo_mantenimiento() -> void:
	var oscuro: StandardMaterial3D = _mat("pasillo_cara", Color(0.08, 0.07, 0.065))
	var amarillo: StandardMaterial3D = _mat("rayas_amarillo", Color(0.95, 0.72, 0.1), Color(0.6, 0.4, 0.0), 0.3)
	var negro: StandardMaterial3D = _mat("negro", NOCHE)
	var metal: StandardMaterial3D = _mat("baranda", Color(0.3, 0.26, 0.22), Color.BLACK, 0.0, 0.6, 0.4)
	# Frente del pasillo: muro bajo a media altura (no hay andén debajo).
	_caja(Vector3(X_IZQ - X_PASILLO, 2.6, 0.3), Vector3((X_PASILLO + X_IZQ) / 2.0, Y_GALERIA - 1.3, Z_GALERIA + 0.15), oscuro)
	_bloque(Vector3(X_IZQ - X_PASILLO, 1.1, 0.2), Vector3((X_PASILLO + X_IZQ) / 2.0, Y_GALERIA + 0.55, Z_GALERIA + 0.1), oscuro)
	# Fondo del pasillo.
	_bloque(Vector3(0.4, ALTO_MURO, Z_GALERIA - Z_FONDO + 0.4), Vector3(X_PASILLO - 0.2, Y_GALERIA + ALTO_MURO / 2.0, (Z_FONDO + Z_GALERIA) / 2.0), _ladrillo(Color(0.17, 0.13, 0.11), Color(0.06, 0.05, 0.04), Vector2(0.5, 0.22), false, 0.15))
	# Rayas de precaución en la entrada.
	for i: int in 8:
		_caja(Vector3(0.14, 0.012, Z_GALERIA - Z_FONDO - 0.3), Vector3(X_IZQ - 0.2 - i * 0.18, Y_GALERIA + 0.006, (Z_FONDO + Z_GALERIA) / 2.0), amarillo if i % 2 == 0 else negro)
	# Tuberías por el muro.
	for k: int in 3:
		var y: float = Y_GALERIA + 3.0 + k * 0.32
		var tubo: MeshInstance3D = _cilindro(0.09 - k * 0.015, X_IZQ - X_PASILLO + 12.0, Vector3((X_PASILLO + X_IZQ) / 2.0 + 6.0, y, Z_FONDO + 0.18 + k * 0.05), metal)
		tubo.rotation.z = PI / 2.0
	# Tablero eléctrico abierto, cajas y un cono.
	_bloque(Vector3(1.1, 1.6, 0.35), Vector3(-33.0, Y_GALERIA + 0.8, Z_FONDO + 0.2), _mat("tablero", Color(0.25, 0.3, 0.27), Color.BLACK, 0.0, 0.4, 0.5))
	_caja(Vector3(0.9, 1.3, 0.02), Vector3(-33.0, Y_GALERIA + 0.85, Z_FONDO + 0.39), _mat("tablero_int", Color(0.05, 0.06, 0.05)))
	for i: int in 4:
		_esfera(0.035, Vector3(-33.3 + i * 0.2, Y_GALERIA + 1.3, Z_FONDO + 0.41), _mat("piloto_rojo", ROJO, ROJO, 3.0) if i % 3 == 0 else _mat("piloto_verde", MENTA, MENTA, 2.0))
	var madera: StandardMaterial3D = _mat("caja_madera", Color(0.32, 0.22, 0.13))
	_bloque(Vector3(0.9, 0.7, 0.8), Vector3(-35.6, Y_GALERIA + 0.35, -2.8), madera)
	_bloque(Vector3(0.7, 0.55, 0.7), Vector3(-35.5, Y_GALERIA + 0.98, -2.85), madera)
	# Letrero.


func _extremo_izquierdo() -> void:
	# El andén bajo termina en un muro; detrás solo hay oscuridad.
	var muro: ShaderMaterial = _ladrillo(Color(0.2, 0.14, 0.11), Color(0.07, 0.05, 0.04), Vector2(0.5, 0.22), false, 0.12)
	_bloque(Vector3(0.5, ALTO_MURO, Z_BORDE - Z_GALERIA + 0.3), Vector3(X_IZQ - 0.25, ALTO_MURO / 2.0, (Z_GALERIA + Z_BORDE) / 2.0 + 0.1), muro)


# ── Borde, vía y barrera con huecos frente a las puertas del metro ──

func _borde_y_via() -> void:
	var tactil: StandardMaterial3D = _mat("tactil", Color(0.95, 0.75, 0.2), Color(0.5, 0.35, 0.05), 0.25)
	_caja(Vector3(X_FIN - X_IZQ, 0.012, 0.45), Vector3((X_IZQ + X_FIN) / 2.0, 0.006, Z_BORDE - 0.5), tactil)
	var borde: StandardMaterial3D = _mat("borde", Color(0.32, 0.29, 0.26))
	_caja(Vector3(X_FIN + 46.0, 0.12, 0.3), Vector3((X_FIN - 46.0) / 2.0, -0.06, Z_BORDE + 0.15), borde)
	# Balasto, durmientes y rieles.
	var balasto: StandardMaterial3D = _mat("balasto", Color(0.09, 0.075, 0.065))
	_caja(Vector3(100.0, 0.4, 7.6), Vector3(0.0, -1.0, 9.7), balasto)
	var pared_via: StandardMaterial3D = _mat("pared_via", Color(0.07, 0.055, 0.05))
	_caja(Vector3(100.0, 1.0, 0.4), Vector3(0.0, -0.6, 5.95 + 0.25), pared_via)
	var durmiente: StandardMaterial3D = _mat("durmiente", Color(0.18, 0.13, 0.1))
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var caja: BoxMesh = BoxMesh.new()
	caja.size = Vector3(0.25, 0.12, 2.4)
	mm.mesh = caja
	var cantidad: int = 140
	mm.instance_count = cantidad
	for i: int in cantidad:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(-48.0 + i * 0.7, -0.78, 7.7)))
	var durm: MultiMeshInstance3D = MultiMeshInstance3D.new()
	durm.multimesh = mm
	durm.material_override = durmiente
	durm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_p.add_child(durm)
	var riel: StandardMaterial3D = _mat("riel", Color(0.5, 0.45, 0.42), Color.BLACK, 0.0, 0.9, 0.3)
	for z: float in [7.0, 8.4]:
		_caja(Vector3(100.0, 0.08, 0.08), Vector3(0.0, -0.69, z), riel)


func _barreras() -> void:
	# Mamparas bajas de vidrio ámbar con pasamanos; huecos donde abren las puertas.
	var vidrio: StandardMaterial3D = _vidrio("vidrio_barrera", Color(1.0, 0.7, 0.35, 0.2))
	var laton: StandardMaterial3D = _mat("laton", LATON, Color.BLACK, 0.0, 0.7, 0.35)
	var piloto: StandardMaterial3D = _mat("piloto_ambar", SODIO, SODIO, 3.0)
	var tramos: Array[Vector2] = [Vector2(X_IZQ, -8.4), Vector2(-6.6, -0.9), Vector2(0.9, 6.6), Vector2(8.4, X_FIN)]
	var z: float = Z_BORDE
	for t: Vector2 in tramos:
		var l: float = t.y - t.x
		var cx: float = (t.x + t.y) / 2.0
		_caja(Vector3(l, 0.85, 0.04), Vector3(cx, 0.45, z), vidrio)
		_caja(Vector3(l, 0.05, 0.08), Vector3(cx, 0.9, z), laton)
		_forma(Vector3(l, 2.0, 0.3), Vector3(cx, 1.0, z))
		for x: float in [t.x + 0.05, t.y - 0.05]:
			_caja(Vector3(0.08, 1.0, 0.08), Vector3(x, 0.5, z), laton)
			_esfera(0.05, Vector3(x, 1.04, z), piloto)


func _tuneles() -> void:
	var marco: StandardMaterial3D = _mat("tunel", Color(0.12, 0.09, 0.08))
	var negro: StandardMaterial3D = _mat("negro", NOCHE)
	for s: float in [-1.0, 1.0]:
		var x: float = s * 46.0
		_caja(Vector3(0.6, 4.0, 0.6), Vector3(x, 1.0, 6.2), marco)
		_caja(Vector3(0.6, 4.0, 0.6), Vector3(x, 1.0, 11.6), marco)
		_caja(Vector3(0.7, 0.6, 6.0), Vector3(x, 3.2, 8.9), marco)
		_caja(Vector3(0.2, 3.6, 5.0), Vector3(x + s * 0.5, 0.6, 8.9), negro)
	# Semáforos de vía.
	for datos: Array in [[-31.5, ROJO], [36.2, SODIO]]:
		var x2: float = float(datos[0])
		var c: Color = datos[1]
		_caja(Vector3(0.12, 2.6, 0.12), Vector3(x2, 0.4, 10.2), _mat("poste_senal", METAL))
		_caja(Vector3(0.36, 0.6, 0.25), Vector3(x2, 1.75, 10.25), _mat("negro", NOCHE))
		_esfera(0.11, Vector3(x2, 1.85, 10.4), _mat("senal_%s" % c.to_html(), c, c, 4.0))
		_omni(Vector3(x2, 1.85, 10.8), c, 1.6, 4.0, 1.6)


# ── Iluminación ─────────────────────────────────────────────────
# Andén bajo: lámparas colgantes de sodio (ámbar). Una parpadea y otra está muerta,
# así quedan manchas oscuras donde conviene usar la linterna.

func _luces_anden() -> void:
	# Apliques de sodio en la cara de cada columna (iluminan el andén bajo).
	for i: int in COLUMNAS_X.size():
		var modo: String = "normal"
		if COLUMNAS_X[i] == -6.0:
			modo = "parpadea"
		elif COLUMNAS_X[i] == 18.0:
			modo = "muerta"
		_aplique(Vector3(COLUMNAS_X[i], 0.0, Z_GALERIA - 0.1 + 0.36), AMBAR, modo, 30 + i)
	# Faroles bajos junto al borde (entre los huecos de las puertas del metro).
	for x: float in [-24.0, -13.0, -3.75, 3.75, 13.0, 25.0]:
		_farol(Vector3(x, 0.0, Z_BORDE - 0.45))


func _aplique(base: Vector3, color: Color, modo: String, semilla: int) -> void:
	var metal: StandardMaterial3D = _mat("lampara", Color(0.12, 0.1, 0.09), Color.BLACK, 0.0, 0.6, 0.4)
	var alto: float = 3.0
	_caja(Vector3(0.12, 0.5, 0.25), base + Vector3(0, alto + 0.05, 0.1), metal)
	var muerta: bool = modo == "muerta"
	var foco_mat: StandardMaterial3D = StandardMaterial3D.new()
	foco_mat.albedo_color = color if not muerta else Color(0.2, 0.18, 0.15)
	if not muerta:
		foco_mat.emission_enabled = true
		foco_mat.emission = color
		foco_mat.emission_energy_multiplier = 4.0
	var foco: MeshInstance3D = _caja(Vector3(0.36, 0.14, 0.2), base + Vector3(0, alto - 0.22, 0.26), foco_mat)
	foco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if muerta:
		foco.rotation.x = 0.5
		return
	var cono: MeshInstance3D = _cono(base + Vector3(0, (alto - 0.3) / 2.0, 0.55), alto - 0.3, 0.2, 1.5, color, 0.2)
	var luz: OmniLight3D = OmniLight3D.new()
	luz.name = "LuzAplique"
	luz.light_color = color
	luz.light_energy = 2.4
	luz.light_specular = 0.15
	luz.omni_range = 9.5
	luz.omni_attenuation = 1.3
	luz.position = base + Vector3(0, alto - 0.45, 0.6)
	luz.set_script(LUZ_PARPADEANTE)
	luz.set("energia_base", 2.4)
	luz.set("amplitud", 0.9 if modo == "parpadea" else 0.06)
	luz.set("velocidad", 3.2 if modo == "parpadea" else 1.2)
	luz.set("semilla", semilla)
	luz.set("tubo", foco)
	luz.set("cono", cono)
	luz.set("emision_max", 4.0)
	if modo == "parpadea":
		luz.shadow_enabled = true
	_p.add_child(luz)


func _farol(base: Vector3) -> void:
	var metal: StandardMaterial3D = _mat("farol", Color(0.1, 0.09, 0.08), Color.BLACK, 0.0, 0.6, 0.4)
	_cilindro(0.05, 2.2, base + Vector3(0, 1.1, 0), metal)
	_cilindro(0.16, 0.08, base + Vector3(0, 0.04, 0), metal)
	_esfera(0.17, base + Vector3(0, 2.35, 0), _mat("globo_farol", Color(1.0, 0.85, 0.6), AMBAR_SUAVE, 3.0))
	_caja(Vector3(0.3, 0.05, 0.3), base + Vector3(0, 2.55, 0), metal)
	_forma(Vector3(0.3, 2.4, 0.3), base + Vector3(0, 1.2, 0))
	var luz: OmniLight3D = _omni(base + Vector3(0, 2.2, 0.0), AMBAR_SUAVE, 1.6, 7.6, 1.4)
	luz.name = "LuzFarol"


# Galería alta: tubos fríos viejos en el muro (contraste con el ámbar de abajo).
func _luces_galeria() -> void:
	var xs: Array[float] = [-37.0, -27.0, -21.0, -15.0, -9.0, 9.0, 15.0, 21.0, 27.0]
	for i: int in xs.size():
		var modo: String = "normal"
		if xs[i] == -37.0 or xs[i] == 15.0:
			modo = "parpadea"
		elif xs[i] == -21.0:
			modo = "muerta"
		_tubo_pared(xs[i], TUBO_FRIO if xs[i] > -30.0 else Color(0.7, 0.9, 0.75), modo, 60 + i)


func _tubo_pared(x: float, color: Color, modo: String, semilla: int) -> void:
	var y: float = Y_GALERIA + 3.4
	var carcasa: StandardMaterial3D = _mat("carcasa_tubo", Color(0.08, 0.07, 0.07), Color.BLACK, 0.0, 0.0, 0.6)
	var m: MeshInstance3D = _caja(Vector3(1.9, 0.14, 0.22), Vector3(x, y + 0.08, Z_FONDO + 0.12), carcasa)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var muerta: bool = modo == "muerta"
	var tubo_mat: StandardMaterial3D = StandardMaterial3D.new()
	tubo_mat.albedo_color = color if not muerta else Color(0.25, 0.25, 0.24)
	if not muerta:
		tubo_mat.emission_enabled = true
		tubo_mat.emission = color
		tubo_mat.emission_energy_multiplier = 4.0
	var tubo: MeshInstance3D = _caja(Vector3(1.75, 0.07, 0.09), Vector3(x, y, Z_FONDO + 0.24), tubo_mat)
	tubo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if muerta:
		tubo.rotation.z = 0.22
		tubo.position.y -= 0.12
		return
	var cono: MeshInstance3D = _cono(Vector3(x, Y_GALERIA + (3.3) / 2.0, Z_FONDO + 0.5), 3.3, 0.45, 1.4, color, 0.16)
	var luz: OmniLight3D = OmniLight3D.new()
	luz.name = "LuzTubo"
	luz.light_color = color
	luz.light_energy = 1.3
	luz.light_specular = 0.2
	luz.omni_range = 6.0
	luz.omni_attenuation = 1.8
	luz.position = Vector3(x, y - 0.25, Z_FONDO + 0.9)
	luz.set_script(LUZ_PARPADEANTE)
	luz.set("energia_base", 1.3)
	luz.set("amplitud", 0.95 if modo == "parpadea" else 0.08)
	luz.set("velocidad", 4.0 if modo == "parpadea" else 1.4)
	luz.set("semilla", semilla)
	luz.set("tubo", tubo)
	luz.set("cono", cono)
	_p.add_child(luz)


func _kiosco(base: Vector3) -> void:
	var cuerpo: StandardMaterial3D = _mat("kiosco", Color(0.18, 0.3, 0.22), Color.BLACK, 0.0, 0.3, 0.5)
	var persiana: StandardMaterial3D = _mat("persiana", Color(0.42, 0.4, 0.36), Color.BLACK, 0.0, 0.7, 0.4)
	var z: float = base.z + 0.85
	_bloque(Vector3(3.4, 2.5, 1.5), Vector3(base.x, base.y + 1.25, z), cuerpo)
	_caja(Vector3(3.6, 0.15, 1.9), Vector3(base.x, base.y + 2.6, z + 0.15), _mat("techo_kiosco", Color(0.5, 0.12, 0.1)))
	# Persiana a medio bajar con revistas debajo.
	_caja(Vector3(3.0, 1.0, 0.04), Vector3(base.x, base.y + 1.9, z + 0.77), persiana)
	for i: int in 10:
		var c: Color = Color.from_hsv(_rng.randf(), 0.5, 0.75)
		var revista: MeshInstance3D = _caja(Vector3(0.24, 0.32, 0.02), Vector3(base.x - 1.25 + i * 0.27, base.y + 1.05, z + 0.77), _mat("revista_%d" % i, c, c, 0.25))
		revista.rotation.z = _rng.randf_range(-0.12, 0.12)
	_omni(Vector3(base.x, base.y + 1.5, z + 1.4), AMBAR_SUAVE, 0.7, 3.0, 1.8)


func _taquillas(base: Vector3) -> void:
	var marco: StandardMaterial3D = _mat("taquilla", Color(0.3, 0.2, 0.14), Color.BLACK, 0.0, 0.2, 0.5)
	var vidrio: StandardMaterial3D = _mat("vidrio_taquilla", Color(0.4, 0.55, 0.5), Color(0.35, 0.55, 0.45), 0.7)
	for i: int in 3:
		var x: float = base.x - 1.6 + i * 1.6
		_bloque(Vector3(1.45, 1.1, 0.6), Vector3(x, base.y + 0.55, base.z + 0.3), marco)
		_caja(Vector3(1.2, 0.9, 0.03), Vector3(x, base.y + 1.6, base.z + 0.04), vidrio)
		_caja(Vector3(1.45, 0.08, 0.12), Vector3(x, base.y + 2.1, base.z + 0.06), marco)
	_omni(Vector3(base.x, base.y + 1.6, base.z + 1.1), Color(0.5, 0.9, 0.75), 0.6, 3.2, 1.8)


func _mapa_linea(pos: Vector3) -> void:
	_caja(Vector3(3.6, 1.3, 0.05), pos, _mat("mapa_fondo", Color(0.9, 0.86, 0.75), Color(0.4, 0.35, 0.25), 0.35))
	var linea: StandardMaterial3D = _mat("mapa_linea", Color(0.8, 0.15, 0.25), Color(0.8, 0.15, 0.25), 0.4)
	_caja(Vector3(3.0, 0.06, 0.02), pos + Vector3(0, -0.05, 0.03), linea)
	for i: int in 3:
		var x: float = -1.3 + i * 1.3
		var actual: bool = i == 1
		_esfera(0.1 if actual else 0.07, pos + Vector3(x, -0.05, 0.05), _mat("parada_on" if actual else "parada", Color(1, 0.85, 0.2) if actual else Color(0.3, 0.05, 0.1), Color(1, 0.7, 0.1) if actual else Color.BLACK, 3.0 if actual else 0.0))


func _reloj(pos: Vector3) -> void:
	var cara: MeshInstance3D = _cilindro(0.45, 0.06, pos, _mat("reloj", CREMA, CREMA, 0.7))
	cara.rotation.x = PI / 2.0
	var aro: MeshInstance3D = _cilindro(0.5, 0.04, pos - Vector3(0, 0, 0.02), _mat("laton", LATON, Color.BLACK, 0.0, 0.7, 0.35))
	aro.rotation.x = PI / 2.0
	# Las agujas marcan una hora imposible (las dos apuntan a las 13).
	for a: float in [0.35, 0.42]:
		var aguja: MeshInstance3D = _caja(Vector3(0.03, 0.34, 0.01), pos + Vector3(0, 0, 0.05), _mat("negro", NOCHE))
		aguja.rotation.z = -a
		aguja.position += Vector3(sin(a), cos(a), 0) * 0.15


func _expendedoras() -> void:
	var posiciones: Array[float] = [-9.6, -8.3]
	for i: int in posiciones.size():
		var maquina: Node3D = EXPENDEDORAS[i].instantiate() as Node3D
		maquina.position = Vector3(posiciones[i], Y_GALERIA, Z_FONDO + 0.45)
		_p.add_child(maquina)
		_forma(Vector3(1.1, 2.0, 0.7), maquina.position + Vector3(0, 1.0, 0))
		var l: OmniLight3D = maquina.get_node_or_null("Luz") as OmniLight3D
		if l != null:
			l.light_color = l.light_color.lerp(AMBAR_SUAVE, 0.4)


func _posters() -> void:
	var lista: Array = [
		["res://assets/npcs y posters/poster_atrapada.png", Vector3(-17.0, Y_GALERIA + 1.35, Z_FONDO + 0.05), 1.3],
		["res://assets/npcs y posters/felidae1.png", Vector3(-26.6, Y_GALERIA + 1.35, Z_FONDO + 0.05), 1.4],
		["res://assets/npcs y posters/RATINI1.jpg.jpeg", Vector3(25.2, Y_GALERIA + 1.35, Z_FONDO + 0.05), 1.4],
		["res://assets/npcs y posters/poster_se_vende.png", Vector3(-4.6, Y_GALERIA + 1.3, Z_FONDO + 0.05), 1.0],
	]
	for datos: Array in lista:
		var tex: Texture2D = load(str(datos[0])) as Texture2D
		if tex == null:
			continue
		var poster: Node3D = POSTER_PARED.new() as Node3D
		poster.set("alto", float(datos[2]))
		poster.set("color_luz", AMBAR_SUAVE)
		poster.set("tinte", Color(1.0, 0.86, 0.7))
		poster.set("saturacion", 0.7)
		poster.set("textura", tex)
		poster.position = datos[1]
		_p.add_child(poster)


func _charcos() -> void:
	# Charcos: chapotean (ruido) si caminas sin sigilo.
	var agua: StandardMaterial3D = _mat("agua", Color(0.12, 0.15, 0.18), Color(0.05, 0.09, 0.12), 0.6, 0.6, 0.06)
	var lista: Array = [[Vector3(14.6, 0.0, 2.4), Vector2(2.6, 1.6)], [Vector3(17.6, 0.0, 3.6), Vector2(2.2, 1.9)], [Vector3(-10.5, 0.0, 4.2), Vector2(1.8, 1.2)]]
	for datos: Array in lista:
		var c: Vector3 = datos[0]
		var t: Vector2 = datos[1]
		var charco: MeshInstance3D = MeshInstance3D.new()
		var cil: CylinderMesh = CylinderMesh.new()
		cil.top_radius = 0.5
		cil.bottom_radius = 0.5
		cil.height = 0.01
		cil.radial_segments = 20
		charco.mesh = cil
		charco.material_override = agua
		charco.scale = Vector3(t.x, 1.0, t.y)
		charco.position = c + Vector3(0, 0.008, 0)
		charco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_p.add_child(charco)
		if not Engine.is_editor_hint():
			var area: Area3D = Area3D.new()
			area.set_script(CHARCO)
			area.name = "Charco"
			var forma: CollisionShape3D = CollisionShape3D.new()
			var caja: BoxShape3D = BoxShape3D.new()
			caja.size = Vector3(t.x * 0.9, 1.0, t.y * 0.9)
			forma.shape = caja
			area.add_child(forma)
			area.position = c + Vector3(0, 0.5, 0)
			_p.add_child(area)


# ── Escalera a la zona segura (derecha) ─────────────────────────
# Igual idea que la primera estación: se sube por una escalera iluminada en azul y,
# arriba, se pasa a la escena del segundo piso (zona segura con la estación de carga).

func _escalera_zona_segura() -> void:
	var x: float = ESCALERA_X
	var w: float = ESCALERA_ANCHO
	var pozo: ShaderMaterial = _ladrillo(Color(0.13, 0.15, 0.24), Color(0.05, 0.06, 0.1), Vector2(0.5, 0.22), false, 0.06)
	var muro: ShaderMaterial = _ladrillo(Color(0.2, 0.165, 0.145), Color(0.07, 0.055, 0.05), Vector2(0.5, 0.22), false, 0.1)
	var peldano: StandardMaterial3D = _mat("peldano", Color(0.16, 0.17, 0.22), Color.BLACK, 0.0, 0.1, 0.8)
	var borde_azul: StandardMaterial3D = _mat("borde_azul", AZUL_NEON, AZUL_NEON, 1.6)
	var metal: StandardMaterial3D = _mat("baranda", Color(0.3, 0.26, 0.22), Color.BLACK, 0.0, 0.6, 0.4)
	var largo: float = ESCALERA_Z0 - ESCALERA_Z1
	var pasos: int = 16
	var huella: float = largo / float(pasos)
	var contrahuella: float = ESCALERA_ALTO / float(pasos)
	# Peldaños visibles con borde azul.
	for i: int in pasos:
		var alto: float = contrahuella * float(i + 1)
		var z: float = ESCALERA_Z0 - huella * (float(i) + 0.5)
		_caja(Vector3(w, alto, huella), Vector3(x, alto / 2.0, z), peldano)
		_caja(Vector3(w - 0.1, 0.02, 0.05), Vector3(x, alto + 0.01, ESCALERA_Z0 - huella * float(i) - 0.03), borde_azul)
	# Rampa invisible para caminar sin trabarse.
	var pendiente: float = atan2(ESCALERA_ALTO, largo)
	var largo_rampa: float = sqrt(largo * largo + ESCALERA_ALTO * ESCALERA_ALTO)
	var rampa: CollisionShape3D = _forma(Vector3(w, 0.2, largo_rampa + 0.3), Vector3(x, ESCALERA_ALTO / 2.0 - 0.1, (ESCALERA_Z0 + ESCALERA_Z1) / 2.0))
	rampa.rotation.x = pendiente
	# Descanso arriba.
	var prof_descanso: float = ESCALERA_Z1 - ESCALERA_FONDO
	_bloque(Vector3(w, 0.4, prof_descanso), Vector3(x, ESCALERA_ALTO - 0.2, (ESCALERA_Z1 + ESCALERA_FONDO) / 2.0), peldano)
	# Muros del pozo: altos detrás de la galería, bajos (antepecho) junto al andén.
	for lado: float in [-1.0, 1.0]:
		var mx: float = x + lado * (w / 2.0 + 0.15)
		var z_alto0: float = Z_GALERIA
		_bloque(Vector3(0.3, ALTO_MURO + 1.0, z_alto0 - ESCALERA_FONDO), Vector3(mx, (ALTO_MURO + 1.0) / 2.0, (z_alto0 + ESCALERA_FONDO) / 2.0), pozo)
		_bloque(Vector3(0.3, 1.1, ESCALERA_Z0 - Z_GALERIA), Vector3(mx, 0.55, (ESCALERA_Z0 + Z_GALERIA) / 2.0), pozo)
		# Pasamanos inclinado.
		var pas: MeshInstance3D = _caja(Vector3(0.05, 0.05, largo_rampa), Vector3(x + lado * (w / 2.0 - 0.08), ESCALERA_ALTO / 2.0 + 0.95, (ESCALERA_Z0 + ESCALERA_Z1) / 2.0), metal)
		pas.rotation.x = pendiente
	_bloque(Vector3(w + 0.6, ALTO_MURO + 1.0, 0.3), Vector3(x, (ALTO_MURO + 1.0) / 2.0, ESCALERA_FONDO - 0.15), pozo)
	# Cierre: la galería termina en X_SALA y el andén en X_FIN.
	_bloque(Vector3(x - w / 2.0 - 0.3 - X_SALA, ALTO_MURO + 0.6, Z_GALERIA - ESCALERA_FONDO), Vector3((X_SALA + x - w / 2.0 - 0.3) / 2.0, (ALTO_MURO + 0.6) / 2.0, (Z_GALERIA + ESCALERA_FONDO) / 2.0), muro)
	_bloque(Vector3(0.4, ALTO_MURO, Z_BORDE - ESCALERA_FONDO), Vector3(X_FIN + 0.2, ALTO_MURO / 2.0, (ESCALERA_FONDO + Z_BORDE) / 2.0), muro)
	# Dintel azul al pie de la escalera.
	var dintel: StandardMaterial3D = _mat("dintel", Color(0.06, 0.07, 0.12), Color.BLACK, 0.0, 0.3, 0.5)
	_caja(Vector3(w + 0.6, 0.55, 0.25), Vector3(x, 3.15, ESCALERA_Z0 - 0.1), dintel)
	_caja(Vector3(w + 0.5, 0.04, 0.03), Vector3(x, 3.42, ESCALERA_Z0 + 0.03), borde_azul)
	_caja(Vector3(w + 0.5, 0.04, 0.03), Vector3(x, 2.88, ESCALERA_Z0 + 0.03), borde_azul)
	# Luces azules de la escalera (abajo, a mitad y en el descanso).
	_caja(Vector3(1.2, 0.08, 0.14), Vector3(x, 2.7, ESCALERA_Z0 - 0.3), _mat("tubo_azul", AZUL_NEON, AZUL_NEON, 4.0))
	_cono(Vector3(x, 1.3, ESCALERA_Z0 + 0.1), 2.6, 0.35, 1.3, AZUL, 0.18)
	var l1: OmniLight3D = _omni(Vector3(x, 2.4, ESCALERA_Z0 + 0.4), AZUL, 1.8, 6.0, 1.4)
	l1.name = "LuzEscaleraAbajo"
	var l2: OmniLight3D = _omni(Vector3(x, ESCALERA_ALTO * 0.5 + 2.4, (ESCALERA_Z0 + ESCALERA_Z1) / 2.0), AZUL, 2.0, 6.0, 1.4)
	l2.name = "LuzEscaleraMedio"
	var l3: OmniLight3D = _omni(Vector3(x, ESCALERA_ALTO + 2.3, (ESCALERA_Z1 + ESCALERA_FONDO) / 2.0), AZUL_NEON, 2.2, 5.0, 1.4)
	l3.name = "LuzEscaleraArriba"
	for lado: float in [-1.0, 1.0]:
		_caja(Vector3(0.05, 0.05, prof_descanso), Vector3(x + lado * (w / 2.0 - 0.03), ESCALERA_ALTO + 0.02, (ESCALERA_Z1 + ESCALERA_FONDO) / 2.0), borde_azul)
	# Áreas: subir cambia de escena; en la escalera las criaturas no ven a la gata.
	if not Engine.is_editor_hint():
		var subida: Area3D = Area3D.new()
		subida.name = "SubidaZonaSegura"
		subida.collision_layer = 0
		subida.set_script(load("res://mecanicas/puerta_escena.gd"))
		subida.set("destino", ESCENA_ZONA_SEGURA)
		subida.set("llegada", "DesdeEstacion")
		var fs: CollisionShape3D = CollisionShape3D.new()
		var cs: BoxShape3D = BoxShape3D.new()
		cs.size = Vector3(w - 0.1, 1.8, 0.8)
		fs.shape = cs
		subida.add_child(fs)
		subida.position = Vector3(x, ESCALERA_ALTO + 0.9, ESCALERA_FONDO + 0.5)
		_p.add_child(subida)
		var zona: Area3D = Area3D.new()
		zona.name = "ZonaEscalera"
		zona.collision_layer = 0
		zona.set_script(load("res://niveles/zona_fuera_alcance.gd"))
		var fz: CollisionShape3D = CollisionShape3D.new()
		var cz: BoxShape3D = BoxShape3D.new()
		cz.size = Vector3(w, 6.0, ESCALERA_Z0 - ESCALERA_FONDO - 1.6)
		fz.shape = cz
		zona.add_child(fz)
		zona.position = Vector3(x, 3.0, (ESCALERA_Z0 - 1.6 + ESCALERA_FONDO) / 2.0)
		_p.add_child(zona)


# ════════════════════════════════════════════════════════════════
#  Ayudantes
# ════════════════════════════════════════════════════════════════

func _ladrillo(c1: Color, c2: Color, tam: Vector2, piso: bool, manchas: float) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = LADRILLO
	m.set_shader_parameter("color_ladrillo", c1)
	m.set_shader_parameter("color_junta", c2)
	m.set_shader_parameter("tamano", tam)
	m.set_shader_parameter("desfase", 0.0 if piso else 0.5)
	m.set_shader_parameter("junta", 0.04)
	m.set_shader_parameter("variacion", 0.1)
	m.set_shader_parameter("pixel", 0.045)
	m.set_shader_parameter("rugosidad", 0.85)
	m.set_shader_parameter("en_piso", piso)
	m.set_shader_parameter("manchas", manchas)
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


func _vidrio(clave: String, color: Color) -> StandardMaterial3D:
	if _mats.has(clave):
		return _mats[clave]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.4
	m.roughness = 0.08
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[clave] = m
	return m


func _caja(tam: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var b: BoxMesh = BoxMesh.new()
	b.size = tam
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	_p.add_child(mi)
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
	_p.add_child(mi)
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
	_p.add_child(mi)
	return mi


func _cono(centro: Vector3, alto: float, arriba: float, abajo: float, color: Color, intensidad: float) -> MeshInstance3D:
	var cono: MeshInstance3D = MeshInstance3D.new()
	cono.add_to_group(&"efectos_luz")
	var malla: CylinderMesh = CylinderMesh.new()
	malla.top_radius = arriba
	malla.bottom_radius = abajo
	malla.height = alto
	malla.radial_segments = 24
	malla.cap_top = false
	malla.cap_bottom = false
	cono.mesh = malla
	var mc: ShaderMaterial = ShaderMaterial.new()
	mc.shader = CONO_LUZ
	mc.set_shader_parameter("color", color)
	mc.set_shader_parameter("intensidad", intensidad)
	mc.set_shader_parameter("altura", alto)
	cono.material_override = mc
	cono.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cono.position = centro
	_p.add_child(cono)
	return cono


func _omni(pos: Vector3, color: Color, energia: float, alcance: float, atenuacion: float) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.light_color = color
	l.light_energy = energia
	l.light_specular = 0.1
	l.omni_range = alcance
	l.omni_attenuation = atenuacion
	l.position = pos
	_p.add_child(l)
	return l
