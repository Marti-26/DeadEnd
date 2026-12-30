@tool
extends "res://niveles/zona_segura.gd"
## Zona segura del segundo piso de la Galería.
## Usa las mismas piezas e iluminación azul/violeta que la de la Línea 1 (zona_segura.gd),
## con otra distribución. En la pared del fondo hay una puerta que lleva a los baños
## (escena aparte: niveles/galeria_banos.tscn).

const ESCENA_BANOS: String = "res://niveles/galeria_banos.tscn"
const PUERTA_X: Vector2 = Vector2(-14.1, -12.3)   # hueco de la puerta en la pared del fondo
const ALTO_PUERTA: float = 2.5
const FONDO_PASILLO: float = 1.6                 # profundidad del pasillito detrás de la puerta
const VERDE_BANO: Color = Color(0.6, 0.92, 0.82)


func _ready() -> void:
	for h: Node in get_children():
		if h.name == "Sala":
			remove_child(h)
			h.free()
	_rng.seed = 2207
	var sala: Node3D = Node3D.new()
	sala.name = "Sala"
	add_child(sala)
	choques = StaticBody3D.new()
	choques.name = "Choques"
	sala.add_child(choques)
	_piso(sala)
	_paredes_galeria(sala)
	_bajada(sala)
	_baranda(sala)
	# Pared del fondo, de izquierda a derecha: puerta de los baños, casilleros, pósters,
	# (estación de carga, en la escena), póster, máquinas y tablero.
	_puerta_banos(sala)
	_casilleros(sala, Vector3(-10.0, 0.0, Z_FONDO))
	_poster_kitsuny(sala, -6.6)
	_poster(sala, "res://assets/npcs y posters/felidae1.png", -3.6, "Poster2")
	_poster(sala, "res://assets/npcs y posters/RATINI1.jpg.jpeg", 3.0, "Poster")
	_indice_maquina = 0
	var luces_maquinas: Array[Color] = [MAQUINA_CIAN, MAQUINA_BLANCO, MAQUINA_MAGENTA]
	_maquinas(sala, 5.0, luces_maquinas)
	_tablero_avisos(sala, Vector3(11.8, 1.7, Z_FONDO + 0.04))
	# Piso: dos filas de sillas en otra posición y pilares cambiados de lugar.
	_sillas(sala, Vector3(-7.4, 0, 2.6), 5)
	_sillas(sala, Vector3(2.6, 0, 0.9), 4)
	_pilar(sala, Vector3(-3.6, 0, -1.2), CIAN)
	_pilar(sala, Vector3(9.4, 0, -1.4), ROJO)
	_viga_galeria(sala)
	_detalles_galeria(sala)
	if not Engine.is_editor_hint():
		var area: Area3D = get_node_or_null("AreaZonaSegura") as Area3D
		if area == null:
			area = Area3D.new()
			area.name = "AreaZonaSegura"
			area.collision_layer = 0
			area.collision_mask = 1
			var forma: CollisionShape3D = CollisionShape3D.new()
			var caja: BoxShape3D = BoxShape3D.new()
			caja.size = Vector3(ANCHO, 5.0, Z_FRENTE - Z_FONDO + 0.6)
			forma.shape = caja
			forma.position = Vector3(0, 2.3, (Z_FONDO + Z_FRENTE) / 2.0 + 0.3)
			area.add_child(forma)
			add_child(area)
		if not area.body_entered.is_connected(_on_area_zona_segura_body_entered):
			area.body_entered.connect(_on_area_zona_segura_body_entered)
		if not area.body_exited.is_connected(_on_area_zona_segura_body_exited):
			area.body_exited.connect(_on_area_zona_segura_body_exited)


# ── Sala ────────────────────────────────────────────────────────

func _paredes_galeria(p: Node3D) -> void:
	var m: ShaderMaterial = _ladrillo(PARED_AZUL, PARED_JUNTA, Vector2(0.5, 0.25), false, 0.08)
	var izq: float = -(ANCHO / 2.0 + 0.4)
	var der: float = ANCHO / 2.0 + 0.4
	var z: float = Z_FONDO - 0.2
	# Fondo: dos tramos y un dintel sobre la puerta de los baños.
	_bloque(p, Vector3(PUERTA_X.x - izq, ALTO, 0.4), Vector3((izq + PUERTA_X.x) / 2.0, ALTO / 2.0, z), m)
	_bloque(p, Vector3(der - PUERTA_X.y, ALTO, 0.4), Vector3((PUERTA_X.y + der) / 2.0, ALTO / 2.0, z), m)
	_bloque(p, Vector3(PUERTA_X.y - PUERTA_X.x, ALTO - ALTO_PUERTA, 0.4), Vector3((PUERTA_X.x + PUERTA_X.y) / 2.0, ALTO_PUERTA + (ALTO - ALTO_PUERTA) / 2.0, z), m)
	var largo: float = Z_FRENTE - Z_FONDO + 0.4
	var zc: float = (Z_FONDO + Z_FRENTE) / 2.0
	for s: int in [-1, 1]:
		_bloque(p, Vector3(0.4, ALTO, largo), Vector3(s * (ANCHO / 2.0 + 0.2), ALTO / 2.0, zc), m)
	var zocalo: StandardMaterial3D = _mat(PARED_JUNTA)
	_caja(p, Vector3(PUERTA_X.x + ANCHO / 2.0, 0.3, 0.05), Vector3((-ANCHO / 2.0 + PUERTA_X.x) / 2.0, 0.15, Z_FONDO + 0.02), zocalo)
	_caja(p, Vector3(ANCHO / 2.0 - PUERTA_X.y, 0.3, 0.05), Vector3((PUERTA_X.y + ANCHO / 2.0) / 2.0, 0.15, Z_FONDO + 0.02), zocalo)
	var cornisa: StandardMaterial3D = _mat(NOCHE, TUBO_VIOLETA, 0.6)
	_caja(p, Vector3(ANCHO, 0.06, 0.08), Vector3(0, 3.3, Z_FONDO + 0.04), cornisa)


func _puerta_banos(p: Node3D) -> void:
	# Puerta de frente a la cámara, sin letreros: un marco metálico y un pasillito
	# azulejado que se pierde en una luz verdosa.
	var cx: float = (PUERTA_X.x + PUERTA_X.y) / 2.0
	var w: float = PUERTA_X.y - PUERTA_X.x
	var metal: StandardMaterial3D = _mat(Color(0.6, 0.64, 0.66), Color.BLACK, 0.0, 0.8, 0.3)
	for x: float in [PUERTA_X.x, PUERTA_X.y]:
		_caja(p, Vector3(0.1, ALTO_PUERTA, 0.12), Vector3(x, ALTO_PUERTA / 2.0, Z_FONDO + 0.02), metal)
	_caja(p, Vector3(w + 0.1, 0.1, 0.12), Vector3(cx, ALTO_PUERTA, Z_FONDO + 0.02), metal)
	var azulejo: ShaderMaterial = _ladrillo(Color(0.4, 0.46, 0.4), Color(0.2, 0.24, 0.21), Vector2(0.3, 0.15), false, 0.06)
	var piso: ShaderMaterial = _ladrillo(Color(0.26, 0.32, 0.31), Color(0.1, 0.13, 0.13), Vector2(0.3, 0.3), true, 0.06)
	var z0: float = Z_FONDO - 0.4
	var z1: float = Z_FONDO - 0.4 - FONDO_PASILLO
	_bloque(p, Vector3(w, 1.0, z0 - z1 + 0.4), Vector3(cx, -0.5, (z0 + z1) / 2.0 + 0.2), piso)
	for x: float in [PUERTA_X.x - 0.2, PUERTA_X.y + 0.2]:
		_bloque(p, Vector3(0.4, ALTO_PUERTA + 0.1, z0 - z1), Vector3(x, (ALTO_PUERTA + 0.1) / 2.0, (z0 + z1) / 2.0), azulejo)
	_bloque(p, Vector3(w + 0.8, ALTO_PUERTA + 0.1, 0.4), Vector3(cx, (ALTO_PUERTA + 0.1) / 2.0, z1 - 0.2), azulejo)
	_caja(p, Vector3(w + 0.8, 0.2, z0 - z1 + 0.4), Vector3(cx, ALTO_PUERTA + 0.1, (z0 + z1) / 2.0), _mat(NOCHE))
	# Luz verdosa al fondo del pasillito (lo único que invita a entrar).
	var luz: OmniLight3D = OmniLight3D.new()
	luz.name = "LuzPasilloBanos"
	luz.light_color = VERDE_BANO
	luz.light_energy = 1.4
	luz.light_specular = 0.0
	luz.omni_range = 3.4
	luz.omni_attenuation = 1.8
	luz.position = Vector3(cx, 2.1, z1 + 0.4)
	p.add_child(luz)
	_caja(p, Vector3(0.7, 0.05, 0.08), Vector3(cx, 2.3, z1 + 0.04), _mat(VERDE_BANO, VERDE_BANO, 2.5))
	if Engine.is_editor_hint():
		return
	# Cruzar el pasillito: la pantalla se apaga un momento y carga los baños.
	var entrada: Area3D = Area3D.new()
	entrada.name = "EntradaBanos"
	entrada.collision_layer = 0
	entrada.set_script(load("res://mecanicas/puerta_escena.gd"))
	entrada.set("destino", ESCENA_BANOS)
	entrada.set("llegada", "Entrada")
	entrada.set("pausa", 1.1)
	var forma: CollisionShape3D = CollisionShape3D.new()
	var caja: BoxShape3D = BoxShape3D.new()
	caja.size = Vector3(w - 0.2, 2.0, 0.8)
	forma.shape = caja
	entrada.add_child(forma)
	entrada.position = Vector3(cx, 1.0, z1 + 0.7)
	p.add_child(entrada)


func _poster_kitsuny(p: Node3D, x: float) -> void:
	var kitsuny: Node3D = POSTER_PARED.new() as Node3D
	kitsuny.name = "Poster3"
	kitsuny.position = Vector3(x, poster_centro_y, Z_FONDO + 0.04)
	kitsuny.set("alto", poster3_alto)
	kitsuny.set("brillo", poster_brillo)
	kitsuny.set("luz", poster_luz)
	kitsuny.set("color_luz", Color(1.0, 0.86, 0.95))
	kitsuny.set("tinte", Color.WHITE)
	kitsuny.set("saturacion", 1.0)
	kitsuny.set("textura", load("res://assets/npcs y posters/poster_kitsuny.png"))
	p.add_child(kitsuny)


func _casilleros(p: Node3D, base: Vector3) -> void:
	var cuerpo: StandardMaterial3D = _mat(Color(0.22, 0.3, 0.5), Color.BLACK, 0.0, 0.5, 0.45)
	var oscuro: StandardMaterial3D = _mat(Color(0.03, 0.035, 0.06))
	var rejilla: StandardMaterial3D = _mat(Color(0.12, 0.15, 0.26))
	var n: int = 5
	var ancho: float = 0.58
	var z: float = base.z + 0.24
	_bloque(p, Vector3(ancho * n, 1.95, 0.46), Vector3(base.x, 0.975, z), cuerpo)
	for i: int in n:
		var x: float = base.x - ancho * n / 2.0 + ancho * (i + 0.5)
		if i == 3:
			# Un casillero abierto, oscuro por dentro.
			_caja(p, Vector3(ancho - 0.06, 1.8, 0.02), Vector3(x, 0.98, z + 0.235), oscuro)
			var puerta: MeshInstance3D = _caja(p, Vector3(ancho - 0.06, 1.8, 0.03), Vector3(x + 0.27, 0.98, z + 0.48), cuerpo)
			puerta.rotation.y = -1.1
			continue
		_caja(p, Vector3(ancho - 0.06, 1.8, 0.02), Vector3(x, 0.98, z + 0.24), cuerpo)
		for k: int in 3:
			_caja(p, Vector3(0.3, 0.03, 0.01), Vector3(x, 1.65 - k * 0.07, z + 0.255), rejilla)
		_caja(p, Vector3(0.04, 0.12, 0.02), Vector3(x + 0.2, 1.0, z + 0.26), _mat(Color(0.7, 0.75, 0.8), Color.BLACK, 0.0, 0.8, 0.3))


func _tablero_avisos(p: Node3D, centro: Vector3) -> void:
	_caja(p, Vector3(2.6, 1.5, 0.05), centro, _mat(Color(0.3, 0.2, 0.14)))
	_caja(p, Vector3(2.75, 1.65, 0.03), centro - Vector3(0, 0, 0.02), _mat(Color(0.12, 0.12, 0.18), Color.BLACK, 0.0, 0.5, 0.4))
	var colores: Array[Color] = [Color(0.95, 0.9, 0.6), Color(0.85, 0.95, 1.0), Color(1.0, 0.75, 0.85), Color(0.9, 0.9, 0.9), Color(0.75, 1.0, 0.8)]
	for i: int in 7:
		var nota: MeshInstance3D = _caja(p, Vector3(0.42, 0.34, 0.01), centro + Vector3(-0.95 + (i % 4) * 0.62, 0.3 - (i / 4) * 0.55, 0.035), _mat(colores[i % colores.size()]))
		nota.rotation.z = _rng.randf_range(-0.15, 0.15)
	var l: OmniLight3D = OmniLight3D.new()
	l.light_color = Color(0.75, 0.8, 1.0)
	l.light_energy = 0.6
	l.light_specular = 0.0
	l.omni_range = 3.0
	l.omni_attenuation = 1.8
	l.position = centro + Vector3(0, 0.6, 1.0)
	p.add_child(l)


func _viga_galeria(p: Node3D) -> void:
	# Mismo tipo de luz que la Línea 1 (viga violeta + tubos cian/violeta), en otro ritmo.
	_caja(p, Vector3(ANCHO - 1.0, 0.14, 0.35), Vector3(0, 3.7, Z_FONDO + 1.4), _mat(NOCHE))
	_caja(p, Vector3(ANCHO - 1.2, 0.04, 0.25), Vector3(0, 3.62, Z_FONDO + 1.4), _mat(TUBO_VIOLETA, TUBO_VIOLETA, 1.2))
	var xs: Array[float] = [-10.2, -5.4, -0.6, 4.2, 9.0, 13.4]
	for i: int in xs.size():
		_tubo(p, xs[i], TUBO_VIOLETA if i % 2 == 0 else TUBO_CIAN)
	for xc: float in [-7.4, 2.6]:
		var c: OmniLight3D = OmniLight3D.new()
		c.light_color = TUBO_VIOLETA
		c.light_energy = 0.5
		c.light_specular = 0.0
		c.omni_range = 4.5
		c.omni_attenuation = 2.0
		c.position = Vector3(xc, 2.6, 2.0)
		p.add_child(c)


func _detalles_galeria(p: Node3D) -> void:
	var caneca: MeshInstance3D = _cilindro(p, 0.22, 0.75, Vector3(-11.6, 0.375, 2.4), _mat(ROJO, Color.BLACK, 0.0, 0.3, 0.4))
	_forma(Vector3(0.45, 0.8, 0.45), caneca.position)
	_cilindro(p, 0.18, 0.03, Vector3(-11.6, 0.76, 2.4), _mat(Color(0.15, 0.15, 0.18)))
	var reloj: MeshInstance3D = _cilindro(p, 0.35, 0.05, Vector3(-1.7, 3.0, Z_FONDO + 0.05), _mat(CREMA, CREMA, 0.6))
	reloj.rotation.x = PI / 2.0
	for a: float in [0.6, 2.5]:
		var aguja: MeshInstance3D = _caja(p, Vector3(0.03, 0.26, 0.01), Vector3(-1.7, 3.0, Z_FONDO + 0.09), _mat(NOCHE))
		aguja.rotation.z = a
		aguja.position += Vector3(sin(-a), cos(a), 0) * 0.1
	for x: float in [-14.6, 14.6]:
		_esfera(p, 0.06, Vector3(x, 2.8, Z_FONDO + 0.1), _mat(CIAN, CIAN, 4.0))
	# Alfombra gastada frente a la puerta de los baños.
	_caja(p, Vector3(1.6, 0.01, 1.2), Vector3((PUERTA_X.x + PUERTA_X.y) / 2.0, 0.005, Z_FONDO + 0.9), _mat(Color(0.16, 0.12, 0.3)))
