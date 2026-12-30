class_name CriaturaPatrulla
extends Criatura
## Criatura que ve, pero en vez de quedarse quieta recorre una ruta.
## Usa toda la lógica de Criatura (ver, perseguir, golpear, buscar, volver);
## solo cambia lo que hace mientras está "en su puesto": caminar entre puntos.

## Puntos de la ruta en coordenadas globales (X/Z; la Y se ignora).
@export var ruta: Array[Vector3] = []
## Segundos que se queda mirando al llegar a cada punto.
@export var espera_en_punto: float = 1.6
## Rapidez al patrullar (más lenta que la persecución).
@export var rapidez_patrulla: float = 1.5

var _indice_ruta: int = 0
var _espera: float = 0.0
var _trabada: float = 0.0
var _distancia_antes: float = INF


func _ready() -> void:
	super._ready()
	if not ruta.is_empty():
		puesto = _punto(0)


func frenar(animacion: String) -> void:
	# Solo patrulla cuando está tranquila en su puesto y no tiene sospechas.
	if estado != Estado.EN_PUESTO or ruta.size() < 2 or tiempo_visto > 0.0:
		super.frenar(animacion)
		return
	_patrullar(get_physics_process_delta_time())


func _patrullar(delta: float) -> void:
	var meta: Vector3 = _punto(_indice_ruta)
	if distancia_a(meta) < 0.35:
		if _espera <= 0.0:
			_espera = espera_en_punto
		_espera -= delta
		super.frenar("idle")
		if _espera <= 0.0:
			_indice_ruta = (_indice_ruta + 1) % ruta.size()
			puesto = _punto(_indice_ruta)
			_distancia_antes = INF
		return
	# Si algo le estorba el paso, sigue con el siguiente punto en vez de quedarse pegada.
	var d: float = distancia_a(meta)
	if _distancia_antes - d < rapidez_patrulla * delta * 0.25:
		_trabada += delta
	else:
		_trabada = 0.0
	_distancia_antes = d
	if _trabada > 1.5:
		_trabada = 0.0
		_distancia_antes = INF
		_indice_ruta = (_indice_ruta + 1) % ruta.size()
		puesto = _punto(_indice_ruta)
		return
	var hacia: Vector3 = meta - global_position
	hacia.y = 0.0
	var dir: Vector3 = hacia.normalized()
	velocity.x = dir.x * rapidez_patrulla
	velocity.z = dir.z * rapidez_patrulla
	basis = Basis.looking_at(dir)
	if absf(dir.x) > 0.15:
		lado = "derecha" if dir.x > 0.0 else "izquierda"
	animar("caminar_" + lado, rapidez_patrulla / maxf(rapidez, 0.1))


func cambiar_a(nuevo: Estado) -> void:
	var mirada: Basis = basis
	super.cambiar_a(nuevo)
	# Criatura vuelve a su orientación inicial al llegar al puesto;
	# la patrulla conserva la dirección en la que venía caminando.
	if nuevo == Estado.EN_PUESTO and ruta.size() >= 2:
		basis = mirada


func _punto(i: int) -> Vector3:
	var p: Vector3 = ruta[i]
	return Vector3(p.x, global_position.y, p.z)
