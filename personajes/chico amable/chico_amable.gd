extends CharacterBody3D

enum Estado { QUIETO, ACERCARSE, HABLAR, AVISO, GOLPE, RECARGA, HUIR }

@export var tecla = "hablar"
@export var radio_notar = 7.0
@export var distancia_charla = 1.4
@export var alcance_hablar = 2.0
@export var quedarse_en_su_lugar = true
@export var rapidez = 1.6
@export var rapidez_alcanzar = 3.8
@export var distancia_alcanzar = 4.0
@export var rango_ataque = 2.0
@export var tiempo_aviso = 0.5
@export var tiempo_recarga = 1.0
@export var senalar: Node3D
@export var frases: Array[String] = [
	"Otra vez tú. Empiezo a creer que me andas buscando. La estación de carga de allá todavía funciona.",
	"Tranquila, aquí arriba no entran. Aquí arriba solo estoy yo.",
]
@export var nombre_dialogo = "CHICO"
@export var rebote_caminar: float = 0.05
@export var vaiven_caminar: float = 0.035
@export var tiempo_confundido: float = 1.8

var estado = Estado.QUIETO
var jugador = null
var puesto = Vector3.ZERO
var reloj = 0.0
var _caminando = false
var _siguiendo = false
var _tiempo_paso = 0.0
var agresivo = false
var huyendo = false
var _confundido: float = 0.0
var animacion_hablando: StringName = &"idle"
var _transformando: bool = false
var _primer_plano: TextureRect = null
var _cuadros_primer_plano: Array = []
var _etapa_primer_plano: int = 0
var _tiempo_primer_plano: float = 0.0

const ETAPAS_SUSTO: int = 4
const RUTA_SUSTO: String = "res://assets/chico amable/chico_amable_susto_%d_frente_%d.png"
const ESTRES_SUSTO: float = 97.0
const RECORTE_PECHO: Rect2 = Rect2(112.0, 0.0, 264.0, 236.0)
const SHADER_PRIMER_PLANO: String = """
shader_type canvas_item;
uniform float alto_total = 1.0;
varying float altura;
void vertex() {
	altura = VERTEX.y;
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	c.a = smoothstep(0.03, 0.25, c.a);
	float abajo = smoothstep(0.6, 1.0, altura / alto_total);
	float luz = mix(1.0, 0.1, abajo);
	vec3 brillos = pow(c.rgb, vec3(3.5)) * 0.9;
	vec3 tono = (c.rgb * 0.22 + brillos) * luz;
	float gris = dot(tono, vec3(0.299, 0.587, 0.114));
	tono = mix(vec3(gris), tono, 0.55);
	COLOR = vec4(tono, c.a);
}
"""
@export var duracion_etapa_susto: float = 1.4
@export var frase_susto: String = "¿Sabes qué es lo mejor de que confíes en mí? Que ya no tengo que perseguirte... Hasta me caíste bien. Qué lástima."

@onready var sprite: AnimatedSprite3D = $Sprite
@onready var _sprite_y: float = $Sprite.position.y
@onready var salud = $Salud


func _ready():
	if Partida.chico_revelado and alcance_hablar >= 0.0:
		queue_free()
		return
	jugador = get_tree().get_first_node_in_group("jugador")
	puesto = global_position
	salud.vida_cambiada.connect(_al_cambiar_vida)
	_preparar_susto()
		
func _physics_process(delta):
	if jugador == null or not is_instance_valid(jugador):
		jugador = get_tree().get_first_node_in_group("jugador")
	velocity += get_gravity() * delta
	reloj = maxf(reloj - delta, 0.0)
	if _transformando:
		frenar("idle")
		move_and_slide()
		return

	match estado:
		Estado.QUIETO:
			if agresivo:
				estado = Estado.ACERCARSE
				return
			if distancia() < radio_notar:
				if not _siguiendo:
					_confundido = tiempo_confundido
				_siguiendo = true
			if _siguiendo and distancia() > distancia_charla + 0.4:
				estado = Estado.ACERCARSE
			elif not _siguiendo and distancia_a(puesto) > 0.2:
				ir_a(puesto)
			else:
				frenar("idle")
				if distancia() < radio_notar:
					mirar(jugador.global_position)
		Estado.ACERCARSE:
			if agresivo:
				if distancia() <= rango_ataque:
					estado = Estado.AVISO
					reloj = tiempo_aviso
					frenar("idle")
				else:
					ir_a(jugador.global_position)
			else:
				if distancia() <= distancia_charla:
					estado = Estado.QUIETO
					frenar("idle")
				else:
					ir_a(jugador.global_position)
		Estado.HABLAR:
			frenar("interact-right" if reloj > 2.5 else "idle")
			if not _dialogo().esta_visible():
				estado = Estado.QUIETO
		Estado.AVISO:
			frenar("idle")
			mirar(jugador.global_position)
			if reloj <= 0.001:
				estado = Estado.GOLPE
				print("Chico Amable -> GOLPE cuadro ", Engine.get_physics_frames())
				reloj = 0.45
		Estado.GOLPE:
			frenar("attack-melee-right")
			if reloj <= 0.001:
				if distancia() <= rango_ataque:
					print("Jugador detectado: ", jugador.get_path())
					var salud_jugador = jugador.get_node_or_null("Salud")
					if salud_jugador == null:
						print("ERROR: No se encontró el nodo Salud en Gatita")
					else:
						salud_jugador.recibir_dano(20.0)
						print("Vida ", salud_jugador.vida_actual, "en el golpe del cuadro ", Engine.get_physics_frames())
				else:
					print("Golpe fallido: jugador fuera del alcance")
				estado = Estado.RECARGA
				reloj = tiempo_recarga
		Estado.RECARGA:
			frenar("idle")
			if reloj <= 0.001:
				estado = Estado.ACERCARSE
		Estado.HUIR:
			if jugador != null:
				var direccion_huida = global_position - jugador.global_position
				direccion_huida.y = 0.0
				if direccion_huida.length() > 0.05:
					ir_a(global_position + direccion_huida.normalized() * 3.0)
				else:
					frenar("idle")
			else:
				frenar("idle")
	if Input.is_action_just_pressed(tecla) and not agresivo and distancia() <= alcance_hablar and not _dialogo().esta_visible():
		interactuar()
	move_and_slide()



func interactuar():
	Partida.encuentros_chico += 1
	var n = Partida.encuentros_chico
	print("encuentro con el Chico: ", n)
	if n >= 3:
		Partida.encuentros_chico = 0
		_transformar()
		return
	animacion_hablando = animacion_charla() if n == 1 else &"idle"
	if n == 2 and sprite != null and sprite.sprite_frames.has_animation(&"susto_2"):
		animacion_hablando = &"susto_2"
	_dialogo().mostrar(nombre_dialogo, frases[mini(n - 1, frases.size() - 1)], 4.0, false, sprite.sprite_frames if sprite != null else null, animacion_hablando)
	estado = Estado.HABLAR
	reloj = 4.0
	if n == 1 and senalar:
		mirar(senalar.global_position)
	else:
		mirar(jugador.global_position)


func ir_a(destino):
	if quedarse_en_su_lugar:
		frenar("idle")
		mirar(destino)
		return
	var hacia = destino - global_position
	hacia.y = 0.0
	if hacia.length() < 0.05:
		frenar("idle")
		return
	var dir = hacia.normalized()
	var velocidad = rapidez
	if not agresivo and estado == Estado.ACERCARSE:
		velocidad = lerpf(rapidez, rapidez_alcanzar, clampf((distancia() - distancia_charla) / distancia_alcanzar, 0.0, 1.0))
	velocity.x = dir.x * velocidad
	velocity.z = dir.z * velocidad
	basis = Basis.looking_at(dir)
	_caminando = true


func frenar(_animacion):
	velocity.x = 0.0
	velocity.z = 0.0
	_caminando = false


func _process(delta):
	if sprite == null:
		return
	if _transformando:
		_animar_primer_plano(delta)
		return
	_confundido = maxf(_confundido - delta, 0.0)
	var animacion: StringName = &"idle"
	if not agresivo and not huyendo:
		if estado == Estado.HABLAR:
			animacion = animacion_hablando if sprite.sprite_frames.has_animation(animacion_hablando) else &"idle"
		elif _confundido > 0.0 and sprite.sprite_frames.has_animation(&"confundido"):
			animacion = &"confundido"
	if sprite.animation != animacion:
		sprite.play(animacion)
	if _caminando:
		_tiempo_paso += delta * maxf(Vector2(velocity.x, velocity.z).length(), rapidez) * 5.5
		sprite.position.y = _sprite_y + absf(sin(_tiempo_paso)) * rebote_caminar
		sprite.rotation.z = sin(_tiempo_paso) * vaiven_caminar
	else:
		_tiempo_paso = 0.0
		sprite.position.y = lerpf(sprite.position.y, _sprite_y, minf(delta * 10.0, 1.0))
		sprite.rotation.z = lerpf(sprite.rotation.z, 0.0, minf(delta * 10.0, 1.0))


func animacion_charla() -> StringName:
	if sprite != null and sprite.sprite_frames.has_animation(&"entusiasmado"):
		return &"entusiasmado"
	return &"idle"


func mirar(p):
	var hacia = p - global_position
	hacia.y = 0.0
	if hacia.length() > 0.05:
		basis = Basis.looking_at(hacia.normalized())


func distancia():
	if jugador == null:
		return INF
	return distancia_a(jugador.global_position)


func distancia_a(p):
	var o = global_position
	return Vector2(p.x - o.x, p.z - o.z).length()
	
func _al_cambiar_vida(actual: float, maxima: float) -> void:
	if actual <= maxima * 0.30 and not huyendo:
		huyendo = true
		agresivo = false
		estado = Estado.HUIR
		_dialogo().ocultar()
		print("Chico Amable comienza a huir. Vida: ", actual)
		print("Atacante vida ", actual, " y HUIR cuadro ",
			Engine.get_physics_frames(), " a ",
			snappedf(distancia(), 0.01), " m: se aleja")


func _dialogo():
	return Dialogo.obtener(get_tree())


func _preparar_susto() -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	for etapa in range(1, ETAPAS_SUSTO + 1):
		var nombre: StringName = StringName("susto_%d" % etapa)
		if sprite.sprite_frames.has_animation(nombre):
			continue
		var primera: String = RUTA_SUSTO % [etapa, 1]
		if not ResourceLoader.exists(primera):
			continue
		sprite.sprite_frames.add_animation(nombre)
		sprite.sprite_frames.set_animation_speed(nombre, 3.0 + float(etapa))
		sprite.sprite_frames.set_animation_loop(nombre, true)
		for cuadro in range(1, 3):
			var ruta: String = RUTA_SUSTO % [etapa, cuadro]
			if ResourceLoader.exists(ruta):
				sprite.sprite_frames.add_frame(nombre, load(ruta))


func _transformar() -> void:
	_transformando = true
	Partida.chico_revelado = true
	_dialogo().ocultar()
	_silenciar_jugador()
	var hud: Node = get_tree().get_first_node_in_group(Grupos.GRUPO_HUD)
	if hud is CanvasLayer:
		(hud as CanvasLayer).visible = false
	_crear_primer_plano()
	var estres_inicial: float = Partida.estres
	var total: float = duracion_etapa_susto * float(ETAPAS_SUSTO)
	var tiempo: float = 0.0
	while tiempo < total:
		await get_tree().process_frame
		tiempo += get_process_delta_time()
		_etapa_primer_plano = mini(int(tiempo / duracion_etapa_susto), ETAPAS_SUSTO - 1)
		Partida.estres = lerpf(estres_inicial, ESTRES_SUSTO, smoothstep(0.0, total, tiempo))
	await get_tree().create_timer(0.6).timeout
	var dialogo = _dialogo()
	dialogo.mostrar(nombre_dialogo, frase_susto, 6.0, true)
	await get_tree().process_frame
	while dialogo.esta_visible():
		Partida.estres = ESTRES_SUSTO
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	Partida.perder("chico")


func _silenciar_jugador() -> void:
	var bus_juego: int = AudioServer.get_bus_index("Juego")
	if bus_juego >= 0:
		AudioServer.set_bus_mute(bus_juego, true)
	if jugador == null or not is_instance_valid(jugador):
		return
	jugador.velocity = Vector3.ZERO
	jugador.set_process(false)
	jugador.set_physics_process(false)
	jugador.set_process_unhandled_input(false)
	jugador.set_process_input(false)
	for hijo: Node in jugador.get_children():
		hijo.set_process(false)
		hijo.set_physics_process(false)
		if hijo is AudioStreamPlayer:
			(hijo as AudioStreamPlayer).stop()
		elif hijo is AudioStreamPlayer3D:
			(hijo as AudioStreamPlayer3D).stop()


func _crear_primer_plano() -> void:
	var capa: CanvasLayer = CanvasLayer.new()
	capa.layer = -1
	add_child(capa)
	var fondo: ColorRect = ColorRect.new()
	fondo.color = Color.BLACK
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(fondo)
	_cuadros_primer_plano.clear()
	for etapa in range(1, ETAPAS_SUSTO + 1):
		var cuadros: Array[AtlasTexture] = []
		for cuadro in range(1, 3):
			var ruta: String = RUTA_SUSTO % [etapa, cuadro]
			if not ResourceLoader.exists(ruta):
				continue
			var recorte: AtlasTexture = AtlasTexture.new()
			recorte.atlas = load(ruta)
			recorte.region = RECORTE_PECHO
			cuadros.append(recorte)
		if not cuadros.is_empty():
			_cuadros_primer_plano.append(cuadros)
	if _cuadros_primer_plano.is_empty():
		return
	var pantalla: Vector2 = get_viewport().get_visible_rect().size
	var alto: float = pantalla.y * 0.82
	var ancho: float = alto * RECORTE_PECHO.size.x / RECORTE_PECHO.size.y
	var sombreado: Shader = Shader.new()
	sombreado.code = SHADER_PRIMER_PLANO
	var material_plano: ShaderMaterial = ShaderMaterial.new()
	material_plano.shader = sombreado
	material_plano.set_shader_parameter("alto_total", alto)
	_primer_plano = TextureRect.new()
	_primer_plano.texture = (_cuadros_primer_plano[0] as Array)[0]
	_primer_plano.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_primer_plano.stretch_mode = TextureRect.STRETCH_SCALE
	_primer_plano.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_primer_plano.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_primer_plano.size = Vector2(ancho, alto)
	_primer_plano.position = Vector2((pantalla.x - ancho) * 0.5, pantalla.y - alto)
	_primer_plano.pivot_offset = Vector2(ancho * 0.5, alto)
	_primer_plano.material = material_plano
	_primer_plano.modulate = Color(1.0, 1.0, 1.0, 0.0)
	capa.add_child(_primer_plano)
	_tiempo_primer_plano = 0.0
	_etapa_primer_plano = 0
	create_tween().tween_property(_primer_plano, "modulate:a", 1.0, 0.5).set_trans(Tween.TRANS_SINE)


func _animar_primer_plano(delta: float) -> void:
	if _primer_plano == null or not is_instance_valid(_primer_plano) or _cuadros_primer_plano.is_empty():
		return
	_tiempo_primer_plano += delta
	var respiro: float = sin(_tiempo_primer_plano * 1.9)
	_primer_plano.scale = Vector2(1.0 - respiro * 0.008, 1.0 + respiro * 0.028)
	var cuadros: Array = _cuadros_primer_plano[mini(_etapa_primer_plano, _cuadros_primer_plano.size() - 1)]
	var cuadro: int = int(_tiempo_primer_plano / 0.5) % cuadros.size()
	_primer_plano.texture = cuadros[cuadro]
