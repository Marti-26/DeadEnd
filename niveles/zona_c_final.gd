extends Node3D

@onready var personaje: CharacterBody3D = $Personaje
@onready var luces: Node3D = $Luces
@onready var ambiente: WorldEnvironment = $WorldEnvironment
@onready var amanecer: AnimationPlayer = $Amanecer
@onready var estacion: Node3D = $Estacion
@onready var destello: Sprite3D = $EscalerasSalida/Destello
@onready var luz_salida: OmniLight3D = $EscalerasSalida/LuzExteriorLateral

@onready var letrero_exit: Node3D = $Estacion/LetreroExitUnico/CartelExitPixel
@onready var inicio_luz: float = letrero_exit.global_position.x
@onready var fin_luz: float = inicio_luz + DISTANCIA_TRANSICION_LUZ
@onready var murmullo_anden: AudioStreamPlayer = $MurmulloAnden
@onready var anuncio_metro: AudioStreamPlayer = $AnuncioMetro
@onready var metro: Metro = $MetroLlegada

const ESCENA_FINAL: String = "res://niveles/escena_final.tscn"
const X_INICIAL_ANDEN: float = -32.0
const DISTANCIA_TRANSICION_LUZ: float = 16.0
const BALDOSA_OSCURA: Color = Color(0.13, 0.18, 0.21)
const BALDOSA_DORADA: Color = Color(0.42, 0.40, 0.37)
const JUNTA_OSCURA: Color = Color(0.05, 0.07, 0.09)
const JUNTA_DORADA: Color = Color(0.14, 0.13, 0.12)
const PARED_OSCURA: Color = Color(0.14, 0.21, 0.24)
const PARED_DORADA: Color = Color(0.39, 0.37, 0.34)
const PARED_JUNTA_OSCURA: Color = Color(0.05, 0.08, 0.1)
const PARED_JUNTA_DORADA: Color = Color(0.13, 0.12, 0.11)
const VENTANA_DORADA: Color = Color(0.8, 0.91, 0.97)
const LUZ_VENTANA: Color = Color(0.82, 0.93, 1.0)
const PARTELUZ_DORADO: Color = Color(0.22, 0.29, 0.33)
const RAYO_FRIO: Color = Color(0.72, 0.88, 1.0)
const RAYO_SOL: Color = Color(1.0, 0.91, 0.76)
const LUZ_SOLEADA: Color = Color(1.0, 0.93, 0.82)
const DIRECCION_SOL: Vector3 = Vector3(0.32, -0.78, 0.54)
const SHADER_RAYO_AMANECER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;
uniform vec4 color : source_color = vec4(0.72, 0.88, 1.0, 1.0);
uniform float intensidad = 0.0;
uniform float tiempo = 0.0;
uniform bool en_piso = false;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float r2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), u.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), u.x), u.y);
}
void fragment() {
	float lados = smoothstep(0.0, 0.36, UV.x) * smoothstep(0.0, 0.36, 1.0 - UV.x);
	float valor;
	if (en_piso) {
		float largo = smoothstep(0.0, 0.42, UV.y) * smoothstep(0.0, 0.42, 1.0 - UV.y);
		valor = lados * largo * 0.46;
	} else {
		float caida = pow(1.0 - UV.y, 1.2) * smoothstep(0.0, 0.06, UV.y);
		float hebras = 0.65 + 0.35 * r2(vec2(UV.x * 7.0 + tiempo * 0.05, UV.y * 1.5));
		vec2 celda = floor(vec2(UV.x * 40.0, UV.y * 90.0 - tiempo * 2.0));
		float polvo = step(0.992, h2(celda)) * 1.2;
		valor = lados * caida * (hebras * 0.32 + polvo * 0.5);
	}
	ALBEDO = color.rgb * valor * intensidad;
}
"""
var energias: Dictionary = {}
var baldosas: Array[Dictionary] = []
var paredes: Array[Dictionary] = []
var ventanas: Array[Dictionary] = []
var parteluces: Array[Dictionary] = []
var avance_maximo: float = X_INICIAL_ANDEN
var anuncio_reproducido := false
var terminado: bool = false
var _tiempo_luz: float = 0.0
var _rayos: Array[Dictionary] = []
var _pasajeros_idle: Array[Dictionary] = []
const DURACION_IDLE: float = 0.62

const Z_BORDE_ORIGINAL: float = 5.85
const POSICIONES_X: Dictionary = {
	"Banca3": -27.5,
	"Banca1": -18.5,
	"Expendedora1": -10.0,
	"Banca2": -2.0,
	"Expendedora2": 7.5,
	"CanecaCaida": 8.9,
	"Banca5": 21.0,
	"Carteles/PosterRatini": -6.5,
	"Carteles/PosterFelidae": 16.5,
	"Carteles/PosterSeVende": 25.0,
	"DetallesAnden/Intercomunicador": 2.5,
}
const RANGO_CAMARA: Vector2 = Vector2(-29.6, 38.2)
const X_FINAL_ANDEN: float = -39.05
const TINTE_POSTER: Color = Color(1.0, 0.96, 0.9)
const LUZ_POSTER: Color = Color(1.0, 0.88, 0.7)
const Z_BORDE: float = 5.1
const PENDIENTE_ESCALERA: float = 0.29145679
const Z_FONDO_ESCALERA: float = -5.08
const Z_FRENTE_ESCALERA: float = 5.08
const Z_FRENTE_NUEVO: float = 3.85
const FIN_ANDEN_ESCALERA: float = 54.0
const SHADER_SOMBRA_PELDANO: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float intensidad = 0.42;
void fragment() {
	float borde = smoothstep(0.0, 1.0, UV.x);
	ALBEDO = vec3(0.04, 0.035, 0.03);
	ALPHA = intensidad * borde * borde;
}
"""
const BORDE_INICIO: float = -39.5
const BORDE_FIN: float = -10.0
const ANCHO_HUECO_PUERTA: float = 1.6

func _ready() -> void:
	ambiente.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	amanecer.assigned_animation = &"amanecer"
	amanecer.seek(0.0, true)
	ambiente.environment.background_color = Color(0.02, 0.035, 0.055)
	Partida.estres = 0.0
	_ocultar_indicadores_hud.call_deferred()
	_completar_muro()
	_quitar_pasajeros_de_pie()
	_cerrar_extremo_izquierdo()
	_limitar_camara()
	_distribuir_anden()
	_ajustar_posters()
	_retirar_barandas()
	_cerrar_borde_anden()
	_mejorar_escaleras()
	_extender_anden()
	_conectar_salida()
	var esconderse: Node = personaje.get_node_or_null("Esconderse")
	if esconderse != null:
		esconderse.queue_free()
	for ruta: String in ["DetallesAnden/Rejilla", "DetallesAnden/RegistroMantenimiento"]:
		var cartel_piso: Node = estacion.get_node_or_null(ruta)
		if cartel_piso != null:
			cartel_piso.queue_free()
	metro.add_child(preload("res://objetos/hojas_viento.gd").new())
	_preparar_atmosfera()
	_crear_rayos_amanecer.call_deferred()

	for luz in luces.get_children():
		if luz is OmniLight3D:
			energias[luz] = luz.light_energy * 0.8
			luz.light_energy = 0.0

	for nodo in estacion.get_children():
		if str(nodo.name).begins_with("Piso"):
			var malla: MeshInstance3D = nodo.get_node_or_null("Malla")
			if malla != null and malla.material_override is ShaderMaterial:
				var material: ShaderMaterial = malla.material_override.duplicate() as ShaderMaterial
				malla.material_override = material
				material.set_shader_parameter("color_ladrillo", BALDOSA_OSCURA)
				material.set_shader_parameter("color_junta", JUNTA_OSCURA)
				baldosas.append({"material": material, "x": malla.global_position.x, "mezcla": 0.0})

	for malla in estacion.get_node("ParedTramos").get_children():
		if malla is MeshInstance3D and malla.material_override is ShaderMaterial:
			var material: ShaderMaterial = malla.material_override.duplicate() as ShaderMaterial
			malla.material_override = material
			material.set_shader_parameter("color_ladrillo", PARED_OSCURA)
			material.set_shader_parameter("color_junta", PARED_JUNTA_OSCURA)
			paredes.append({"material": material, "x": malla.global_position.x, "mezcla": 0.0})

	for nodo in estacion.get_children():
		if nodo is MeshInstance3D and nodo.material_override is StandardMaterial3D:
			if str(nodo.name).begins_with("Ventana"):
				var material: StandardMaterial3D = nodo.material_override.duplicate() as StandardMaterial3D
				nodo.material_override = material
				var color_inicial: Color = material.albedo_color
				material.emission_enabled = true
				material.emission = LUZ_VENTANA
				material.emission_energy_multiplier = 0.0
				ventanas.append({"material": material, "x": nodo.global_position.x, "mezcla": 0.0, "inicial": color_inicial})
			elif str(nodo.name).begins_with("Parteluz"):
				var material: StandardMaterial3D = nodo.material_override.duplicate() as StandardMaterial3D
				nodo.material_override = material
				parteluces.append({"material": material, "x": nodo.global_position.x, "mezcla": 0.0, "inicial": material.albedo_color})

func _process(delta: float) -> void:
	_animar_pasajeros(delta)
	if terminado:
		return

	Partida.estres = 0.0
	avance_maximo = maxf(avance_maximo, personaje.global_position.x)
	_actualizar_audio_anden()
	var progreso: float = smoothstep(inicio_luz, fin_luz, avance_maximo)

	amanecer.seek(progreso * amanecer.current_animation_length, true)
	_tiempo_luz += delta
	_actualizar_atmosfera(progreso)
	_actualizar_rayos(progreso)

	for luz in energias:
		var cercania: float = smoothstep(-9.0, 7.0, avance_maximo - luz.global_position.x)
		var intensidad: float = lerpf(0.65, 1.12, progreso)
		var respiro: float = 1.0 - 0.035 * (1.0 - progreso) * (0.5 + 0.5 * sin(_tiempo_luz * 1.3 + luz.global_position.x))
		var objetivo: float = energias[luz] * cercania * intensidad * respiro
		luz.light_energy = move_toward(luz.light_energy, objetivo, delta * 2.5)

	for baldosa in baldosas:
		var tramo: float = smoothstep(inicio_luz, fin_luz, baldosa["x"])
		var cercania: float = smoothstep(-10.0, 6.0, avance_maximo - baldosa["x"])
		var objetivo: float = minf(progreso, tramo * cercania)
		baldosa["mezcla"] = move_toward(baldosa["mezcla"], objetivo, delta * 0.65)
		var material: ShaderMaterial = baldosa["material"]
		material.set_shader_parameter("color_ladrillo", BALDOSA_OSCURA.lerp(BALDOSA_DORADA, baldosa["mezcla"]))
		material.set_shader_parameter("color_junta", JUNTA_OSCURA.lerp(JUNTA_DORADA, baldosa["mezcla"]))

	for pared in paredes:
		var tramo: float = smoothstep(inicio_luz, fin_luz, pared["x"])
		var cercania: float = smoothstep(-10.0, 6.0, avance_maximo - pared["x"])
		var objetivo: float = minf(progreso, tramo * cercania)
		pared["mezcla"] = move_toward(pared["mezcla"], objetivo, delta * 0.65)
		var material: ShaderMaterial = pared["material"]
		material.set_shader_parameter("color_ladrillo", PARED_OSCURA.lerp(PARED_DORADA, pared["mezcla"]))
		material.set_shader_parameter("color_junta", PARED_JUNTA_OSCURA.lerp(PARED_JUNTA_DORADA, pared["mezcla"]))

	for ventana in ventanas:
		var tramo: float = smoothstep(inicio_luz, fin_luz, ventana["x"])
		var cercania: float = smoothstep(-10.0, 6.0, avance_maximo - ventana["x"])
		var objetivo: float = minf(progreso, tramo * cercania)
		ventana["mezcla"] = move_toward(ventana["mezcla"], objetivo, delta * 0.65)
		var material: StandardMaterial3D = ventana["material"]
		material.albedo_color = ventana["inicial"].lerp(VENTANA_DORADA, ventana["mezcla"])
		material.emission_energy_multiplier = 0.9 * ventana["mezcla"]
		material.emission = LUZ_VENTANA.lerp(LUZ_SOLEADA, ventana["mezcla"])

	for parteluz in parteluces:
		var tramo: float = smoothstep(inicio_luz, fin_luz, parteluz["x"])
		var cercania: float = smoothstep(-10.0, 6.0, avance_maximo - parteluz["x"])
		var objetivo: float = minf(progreso, tramo * cercania)
		parteluz["mezcla"] = move_toward(parteluz["mezcla"], objetivo, delta * 0.65)
		var material: StandardMaterial3D = parteluz["material"]
		material.albedo_color = parteluz["inicial"].lerp(PARTELUZ_DORADO, parteluz["mezcla"])

func _actualizar_audio_anden() -> void:
	var distancia := personaje.global_position.x - letrero_exit.global_position.x
	if distancia <= 0.0:
		murmullo_anden.stop()
		return

	var mezcla := smoothstep(0.0, 10.0, distancia)
	murmullo_anden.volume_db = lerpf(-2.0, 8.0, mezcla)
	if not murmullo_anden.playing:
		murmullo_anden.play(1.0)

	if distancia >= 7.0 and not anuncio_reproducido:
		anuncio_reproducido = true
		anuncio_metro.play()
		if metro.estado == Metro.Estado.FUERA:
			metro.proxima = metro.reloj

func _ocultar_indicadores_hud() -> void:
	var hud := get_tree().get_first_node_in_group(Grupos.GRUPO_HUD)
	if hud == null:
		return
	for ruta: NodePath in [
		^"Vidas",
		^"Contenedor/EtiquetaBateria",
		^"Contenedor/BarraBateria",
		^"Contenedor/EtiquetaEstres",
		^"Contenedor/BarraEstres",
	]:
		var indicador := hud.get_node_or_null(ruta) as Control
		if indicador != null:
			indicador.hide()

func _on_salida_superficie_body_entered(cuerpo: Node3D) -> void:
	if terminado or not cuerpo.is_in_group("jugador"):
		return
	if cuerpo.bateria <= 0.0:
		return
	terminado = true
	cuerpo.set_physics_process(false)
	cuerpo.set_process(false)
	var capa := CanvasLayer.new()
	capa.layer = 20
	add_child(capa)
	var fondo := ColorRect.new()
	fondo.color = Color(1.0, 0.91, 0.74, 0.0)
	capa.add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cierre := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cierre.tween_property(destello, "modulate:a", 1.0, 0.55)
	cierre.parallel().tween_property(luz_salida, "light_energy", 3.5, 0.55)
	cierre.parallel().tween_property(fondo, "color:a", 1.0, 0.9)
	cierre.tween_interval(0.2)
	await cierre.finished
	get_tree().change_scene_to_file(ESCENA_FINAL)


func _cerrar_borde_anden() -> void:
	var puertas: Array[float] = []
	if metro != null:
		for px: float in metro.puertas_x:
			puertas.append(metro.global_position.x + metro.x_parada + px)
	puertas.sort()
	var tramos: Array[Vector2] = []
	var desde: float = BORDE_INICIO
	for px: float in puertas:
		if px - ANCHO_HUECO_PUERTA * 0.5 > desde and px < BORDE_FIN:
			tramos.append(Vector2(desde, px - ANCHO_HUECO_PUERTA * 0.5))
			desde = px + ANCHO_HUECO_PUERTA * 0.5
	if desde < BORDE_FIN:
		tramos.append(Vector2(desde, BORDE_FIN))
	var barra: MeshInstance3D = estacion.get_node_or_null("Barrera3") as MeshInstance3D
	var barra_arriba: MeshInstance3D = estacion.get_node_or_null("BarreraArriba3") as MeshInstance3D
	var postes: MultiMeshInstance3D = estacion.get_node_or_null("PostesBarrera") as MultiMeshInstance3D
	var raiz: Node3D = Node3D.new()
	raiz.name = "BordeAndenSeguro"
	estacion.add_child(raiz)
	var choque: StaticBody3D = StaticBody3D.new()
	choque.name = "Choque"
	raiz.add_child(choque)
	for tramo: Vector2 in tramos:
		var largo: float = tramo.y - tramo.x
		var centro: float = (tramo.x + tramo.y) * 0.5
		var forma: CollisionShape3D = CollisionShape3D.new()
		var caja: BoxShape3D = BoxShape3D.new()
		caja.size = Vector3(largo, 2.0, 0.3)
		forma.shape = caja
		choque.add_child(forma)
		forma.global_position = Vector3(centro, 1.0, Z_BORDE)
		if barra != null:
			_barra_borde(raiz, Vector3(largo, 0.32, 0.05), Vector3(centro, 0.62, Z_BORDE), barra.material_override)
		if barra_arriba != null:
			_barra_borde(raiz, Vector3(largo, 0.05, 0.07), Vector3(centro, 0.8, Z_BORDE), barra_arriba.material_override)
		if postes != null and postes.multimesh != null and postes.multimesh.mesh != null:
			var x: float = tramo.x
			while x <= tramo.y + 0.01:
				var poste: MeshInstance3D = MeshInstance3D.new()
				poste.mesh = postes.multimesh.mesh
				raiz.add_child(poste)
				poste.global_position = Vector3(x, 0.42, Z_BORDE)
				x += minf(2.5, maxf(largo, 0.1))


func _barra_borde(padre: Node3D, tam: Vector3, pos: Vector3, material: Material) -> void:
	var malla: MeshInstance3D = MeshInstance3D.new()
	var caja: BoxMesh = BoxMesh.new()
	caja.size = tam
	malla.mesh = caja
	malla.material_override = material
	padre.add_child(malla)
	malla.global_position = pos


func _preparar_atmosfera() -> void:
	var entorno: Environment = ambiente.environment
	entorno.glow_enabled = true
	entorno.glow_intensity = 0.3
	entorno.glow_bloom = 0.0
	entorno.glow_hdr_threshold = 0.9
	entorno.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	entorno.tonemap_white = 6.0
	entorno.fog_enabled = false


func _actualizar_atmosfera(progreso: float) -> void:
	var entorno: Environment = ambiente.environment
	entorno.tonemap_exposure = lerpf(1.25, 1.4, progreso)
	entorno.glow_intensity = lerpf(0.3, 0.38, progreso)
	if luz_salida != null and not terminado:
		luz_salida.light_energy = maxf(luz_salida.light_energy, lerpf(0.0, 0.6, smoothstep(0.55, 1.0, progreso)))


func _retirar_barandas() -> void:
	var desplazo: float = Z_BORDE - Z_BORDE_ORIGINAL
	for nodo: Node in estacion.get_children():
		var nombre: String = str(nodo.name)
		var es_baranda: bool = nombre.begins_with("Barrera") or nombre in ["PostesBarrera", "MuroBarrera", "BarandasExtremos", "BarandaPasilloDespuesMetro"]
		if es_baranda and nodo is Node3D:
			(nodo as Node3D).position.z += desplazo


func _completar_muro() -> void:
	var muro: StaticBody3D = StaticBody3D.new()
	muro.name = "MuroFondoCompleto"
	var forma: CollisionShape3D = CollisionShape3D.new()
	var caja: BoxShape3D = BoxShape3D.new()
	caja.size = Vector3(76.0, 5.0, 0.6)
	forma.shape = caja
	muro.add_child(forma)
	estacion.add_child(muro)
	muro.global_position = Vector3(-3.0, 2.5, -3.7)


func _distribuir_anden() -> void:
	for ruta: String in POSICIONES_X:
		var nodo: Node3D = estacion.get_node_or_null(ruta) as Node3D
		if nodo != null:
			nodo.position.x = float(POSICIONES_X[ruta])


func _ajustar_posters() -> void:
	var carteles: Node = estacion.get_node_or_null("Carteles")
	if carteles == null:
		return
	for poster: Node in carteles.get_children():
		if poster.get("tinte") == null:
			continue
		poster.set("tinte", TINTE_POSTER)
		poster.set("saturacion", 0.95)
		poster.set("color_luz", LUZ_POSTER)
		poster.set("luz", maxf(float(poster.get("luz")), 0.5))


func _limitar_camara() -> void:
	var camara: Camera3D = get_node_or_null("Camara") as Camera3D
	if camara == null or camara.get("rango_x") == null:
		return
	camara.set("rango_x", RANGO_CAMARA)
	if camara.has_method("saltar"):
		camara.call("saltar")


func _cerrar_extremo_izquierdo() -> void:
	var raiz: Node3D = Node3D.new()
	raiz.name = "ExtremoIzquierdo"
	estacion.add_child(raiz)
	var muro_mat: Material = null
	var tramo: MeshInstance3D = estacion.get_node_or_null("ParedTramos/Tramo00") as MeshInstance3D
	if tramo != null and tramo.material_override is ShaderMaterial:
		var mat: ShaderMaterial = (tramo.material_override as ShaderMaterial).duplicate() as ShaderMaterial
		mat.set_shader_parameter("color_ladrillo", PARED_OSCURA.darkened(0.25))
		mat.set_shader_parameter("color_junta", PARED_JUNTA_OSCURA)
		muro_mat = mat
	else:
		var simple: StandardMaterial3D = StandardMaterial3D.new()
		simple.albedo_color = PARED_OSCURA.darkened(0.25)
		muro_mat = simple
	var concreto: StandardMaterial3D = StandardMaterial3D.new()
	concreto.albedo_color = Color(0.07, 0.09, 0.1)
	concreto.roughness = 0.95
	var vacio: StandardMaterial3D = StandardMaterial3D.new()
	vacio.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vacio.albedo_color = Color(0.008, 0.01, 0.014)
	var x: float = X_FINAL_ANDEN
	_caja_extremo(raiz, Vector3(7.0, 6.0, 10.4), Vector3(x - 3.5, 1.8, 0.95), muro_mat)
	_caja_extremo(raiz, Vector3(7.2, 0.4, 18.8), Vector3(x - 3.5, 4.95, 5.05), concreto)
	_caja_extremo(raiz, Vector3(0.6, 1.6, 8.3), Vector3(x - 0.3, 3.95, 10.3), concreto)
	_caja_extremo(raiz, Vector3(0.6, 6.5, 0.6), Vector3(x - 0.3, 1.6, 14.45), concreto)
	_caja_extremo(raiz, Vector3(6.0, 6.5, 8.4), Vector3(x - 3.6, 0.8, 10.3), vacio)
	var luz: OmniLight3D = OmniLight3D.new()
	luz.light_color = Color(0.55, 0.65, 0.75)
	luz.light_energy = 0.35
	luz.omni_range = 5.0
	luz.shadow_enabled = false
	raiz.add_child(luz)
	luz.global_position = Vector3(X_FINAL_ANDEN + 1.2, 3.4, -1.5)


func _caja_extremo(padre: Node3D, tam: Vector3, pos: Vector3, material: Material) -> void:
	var malla: MeshInstance3D = MeshInstance3D.new()
	var caja: BoxMesh = BoxMesh.new()
	caja.size = tam
	malla.mesh = caja
	malla.material_override = material
	padre.add_child(malla)
	malla.global_position = pos


func _crear_rayos_amanecer() -> void:
	var sombreador: Shader = Shader.new()
	sombreador.code = SHADER_RAYO_AMANECER
	var raiz: Node3D = Node3D.new()
	raiz.name = "RayosAmanecer"
	add_child(raiz)
	var direccion: Vector3 = DIRECCION_SOL.normalized()
	var arriba: float = 4.4
	var largo: float = (arriba - 0.02) / -direccion.y
	for i: int in ventanas.size():
		if i % 2 == 1:
			continue
		var x: float = float(ventanas[i]["x"])
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = sombreador
		var rayo: MeshInstance3D = MeshInstance3D.new()
		rayo.mesh = _malla_rayo(Vector3(x, arriba, -3.6), direccion * largo, 1.6)
		rayo.material_override = mat
		rayo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		raiz.add_child(rayo)
		var piso_mat: ShaderMaterial = ShaderMaterial.new()
		piso_mat.shader = sombreador
		piso_mat.set_shader_parameter("en_piso", true)
		var mancha: MeshInstance3D = MeshInstance3D.new()
		var punto: Vector3 = Vector3(x, arriba, -3.6) + direccion * largo
		var plano: Vector3 = Vector3(direccion.x, 0.0, direccion.z).normalized() * 1.8
		mancha.mesh = _malla_rayo(Vector3(punto.x, 0.03, punto.z) - plano * 0.55, plano, 1.9)
		mancha.material_override = piso_mat
		mancha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		raiz.add_child(mancha)
		_rayos.append({"materiales": [mat, piso_mat], "ventana": i, "x": x})


func _malla_rayo(inicio: Vector3, recorrido: Vector3, ancho: float) -> ArrayMesh:
	var lado: Vector3 = Vector3(ancho * 0.5, 0.0, 0.0)
	var vertices: PackedVector3Array = PackedVector3Array([inicio - lado, inicio + lado, inicio + recorrido + lado, inicio - lado, inicio + recorrido + lado, inicio + recorrido - lado])
	var uvs: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)])
	var datos: Array = []
	datos.resize(Mesh.ARRAY_MAX)
	datos[Mesh.ARRAY_VERTEX] = vertices
	datos[Mesh.ARRAY_TEX_UV] = uvs
	var malla: ArrayMesh = ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, datos)
	return malla


func _actualizar_rayos(progreso: float) -> void:
	for r: Dictionary in _rayos:
		var x: float = float(r["x"])
		var mezcla: float = float(ventanas[int(r["ventana"])]["mezcla"])
		var cercania: float = smoothstep(-12.0, 6.0, avance_maximo - x)
		var tono_solar: float = minf(progreso, smoothstep(inicio_luz, fin_luz, x))
		var intensidad: float = 0.35 * cercania + (0.75 + 0.22 * tono_solar * mezcla) * mezcla
		var color: Color = RAYO_FRIO.lerp(RAYO_SOL, tono_solar)
		for m: ShaderMaterial in r["materiales"]:
			m.set_shader_parameter("intensidad", intensidad)
			m.set_shader_parameter("color", color)
			m.set_shader_parameter("tiempo", _tiempo_luz)


func _quitar_pasajeros_de_pie() -> void:
	var grupo: Node = estacion.get_node_or_null("NpcEsperandoMetro")
	if grupo == null:
		return
	for hijo: Node in grupo.get_children():
		if hijo is Sprite3D:
			hijo.queue_free()
	for nodo: Node in estacion.find_children("*", "Sprite3D", true, false):
		var sprite: Sprite3D = nodo as Sprite3D
		if sprite.get_parent() == grupo or sprite.texture == null:
			continue
		var ruta: String = sprite.texture.resource_path
		var ruta_2: String = ""
		if ruta.ends_with("_idle_frente_1.png"):
			ruta_2 = ruta.trim_suffix("_1.png") + "_2.png"
		elif ruta.ends_with("(1).png") and ruta.contains("_idle_frente_"):
			ruta_2 = ruta.trim_suffix("(1).png") + "(2).png"
		if ruta_2 == "" or not ResourceLoader.exists(ruta_2):
			continue
		_pasajeros_idle.append({
			"sprite": sprite,
			"texturas": [sprite.texture, load(ruta_2)],
			"tiempo": randf_range(0.0, DURACION_IDLE),
			"cuadro": 0,
		})


func _mejorar_escaleras() -> void:
	var escaleras: Node3D = get_node_or_null("EscalerasSalida") as Node3D
	if escaleras == null:
		return
	_acortar_escaleras(escaleras)
	var hormigon: StandardMaterial3D = StandardMaterial3D.new()
	hormigon.albedo_color = Color(0.47, 0.46, 0.41)
	hormigon.roughness = 0.92
	var franja_suave: StandardMaterial3D = StandardMaterial3D.new()
	franja_suave.albedo_color = Color(0.64, 0.54, 0.3)
	franja_suave.roughness = 0.9
	var sombreado: Shader = Shader.new()
	sombreado.code = SHADER_SOMBRA_PELDANO
	var sombra: ShaderMaterial = ShaderMaterial.new()
	sombra.shader = sombreado
	for lado: float in [1.0, -1.0]:
		var zanca: MeshInstance3D = MeshInstance3D.new()
		zanca.name = "Zanca" + ("Frente" if lado > 0.0 else "Fondo")
		var caja: BoxMesh = BoxMesh.new()
		caja.size = Vector3(12.53, 0.62, 0.24)
		zanca.mesh = caja
		zanca.material_override = hormigon
		zanca.position = Vector3(6.0, 1.74, _z_escalera(4.95 * lado))
		zanca.rotation.z = PENDIENTE_ESCALERA
		escaleras.add_child(zanca)
	for hijo: Node in escaleras.get_children():
		var malla: MeshInstance3D = hijo as MeshInstance3D
		if malla == null:
			continue
		if str(malla.name).begins_with("Franja"):
			malla.material_override = franja_suave
			malla.scale.x = 0.7
			malla.position.x -= 0.04
		elif str(malla.name).begins_with("Escalon") and malla.mesh is BoxMesh:
			var tam: Vector3 = (malla.mesh as BoxMesh).size
			var franja_sombra: MeshInstance3D = MeshInstance3D.new()
			franja_sombra.name = "Sombra" + str(malla.name)
			var plano: PlaneMesh = PlaneMesh.new()
			plano.size = Vector2(0.26, tam.z - 0.1)
			franja_sombra.mesh = plano
			franja_sombra.material_override = sombra
			franja_sombra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			franja_sombra.position = malla.position + Vector3(tam.x * 0.5 - 0.13, tam.y * 0.5 + 0.004, 0.0)
			escaleras.add_child(franja_sombra)


func _z_escalera(z: float) -> float:
	var factor: float = (Z_FRENTE_NUEVO - Z_FONDO_ESCALERA) / (Z_FRENTE_ESCALERA - Z_FONDO_ESCALERA)
	return Z_FONDO_ESCALERA + (z - Z_FONDO_ESCALERA) * factor


func _acortar_escaleras(escaleras: Node3D) -> void:
	var factor: float = (Z_FRENTE_NUEVO - Z_FONDO_ESCALERA) / (Z_FRENTE_ESCALERA - Z_FONDO_ESCALERA)
	var copias: Dictionary = {}
	for hijo: Node in escaleras.get_children():
		if hijo is Node3D:
			(hijo as Node3D).position.z = _z_escalera((hijo as Node3D).position.z)
		if hijo is Sprite3D:
			(hijo as Sprite3D).scale.y *= factor
	for nodo: Node in escaleras.find_children("*", "", true, false):
		if nodo is MeshInstance3D and (nodo as MeshInstance3D).mesh is BoxMesh:
			var malla: MeshInstance3D = nodo as MeshInstance3D
			if (malla.mesh as BoxMesh).size.z > 1.5:
				if not copias.has(malla.mesh):
					var copia: BoxMesh = malla.mesh.duplicate() as BoxMesh
					copia.size.z *= factor
					copias[malla.mesh] = copia
				malla.mesh = copias[malla.mesh]
		elif nodo is CollisionShape3D and (nodo as CollisionShape3D).shape is BoxShape3D:
			var forma: CollisionShape3D = nodo as CollisionShape3D
			if (forma.shape as BoxShape3D).size.z > 1.5:
				if not copias.has(forma.shape):
					var copia_forma: BoxShape3D = forma.shape.duplicate() as BoxShape3D
					copia_forma.size.z *= factor
					copias[forma.shape] = copia_forma
				forma.shape = copias[forma.shape]


func _extender_anden() -> void:
	var piso_base: Node3D = estacion.get_node_or_null("Piso15") as Node3D
	if piso_base != null:
		var malla_base: MeshInstance3D = piso_base.get_node_or_null("Malla") as MeshInstance3D
		if malla_base != null and malla_base.mesh is BoxMesh:
			var borde_derecho: float = piso_base.position.x + (malla_base.mesh as BoxMesh).size.x * 0.5 - 0.02
			var ancho: float = FIN_ANDEN_ESCALERA - borde_derecho
			var piso: Node3D = piso_base.duplicate() as Node3D
			piso.name = "PisoEscalera"
			piso.position.x = borde_derecho + ancho * 0.5
			var malla: MeshInstance3D = piso.get_node("Malla") as MeshInstance3D
			var caja: BoxMesh = malla.mesh.duplicate() as BoxMesh
			caja.size.x = ancho
			malla.mesh = caja
			malla.position.x = 0.0
			var forma: CollisionShape3D = piso.get_node_or_null("Forma") as CollisionShape3D
			if forma != null and forma.shape is BoxShape3D:
				var caja_forma: BoxShape3D = forma.shape.duplicate() as BoxShape3D
				caja_forma.size.x = ancho
				forma.shape = caja_forma
				forma.position.x = 0.0
			estacion.add_child(piso)
	for nombre: String in ["FranjaTactil", "Borde"]:
		var base: MeshInstance3D = estacion.get_node_or_null(nombre) as MeshInstance3D
		if base == null or not base.mesh is BoxMesh:
			continue
		var fin_base: float = base.position.x + (base.mesh as BoxMesh).size.x * 0.5
		if fin_base >= FIN_ANDEN_ESCALERA:
			continue
		var tramo: MeshInstance3D = base.duplicate() as MeshInstance3D
		tramo.name = nombre + "Escalera"
		var caja_tramo: BoxMesh = base.mesh.duplicate() as BoxMesh
		caja_tramo.size.x = FIN_ANDEN_ESCALERA - fin_base + 0.02
		tramo.mesh = caja_tramo
		tramo.position.x = fin_base - 0.02 + caja_tramo.size.x * 0.5
		estacion.add_child(tramo)


func _animar_pasajeros(delta: float) -> void:
	for p: Dictionary in _pasajeros_idle:
		var sprite: Sprite3D = p["sprite"]
		if not is_instance_valid(sprite):
			continue
		p["tiempo"] = float(p["tiempo"]) + delta
		if float(p["tiempo"]) < DURACION_IDLE:
			continue
		p["tiempo"] = float(p["tiempo"]) - DURACION_IDLE
		p["cuadro"] = 1 - int(p["cuadro"])
		sprite.texture = (p["texturas"] as Array)[int(p["cuadro"])]


func _conectar_salida() -> void:
	var escaleras: Node3D = get_node_or_null("EscalerasSalida") as Node3D
	if escaleras == null:
		return
	var meta: Area3D = escaleras.get_node_or_null("Meta") as Area3D
	if meta != null and not meta.body_entered.is_connected(_on_salida_superficie_body_entered):
		meta.body_entered.connect(_on_salida_superficie_body_entered)
	var tope: StaticBody3D = StaticBody3D.new()
	tope.name = "TopeDescanso"
	var forma: CollisionShape3D = CollisionShape3D.new()
	var caja: BoxShape3D = BoxShape3D.new()
	caja.size = Vector3(0.3, 3.0, 10.4)
	forma.shape = caja
	tope.add_child(forma)
	tope.position = Vector3(14.15, 5.1, _z_escalera(0.0))
	escaleras.add_child(tope)
