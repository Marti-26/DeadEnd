class_name Charco
extends Area3D
## Charco de agua: caminar encima chapotea y hace más ruido que un paso normal.
## En sigilo (o quieta) no suena. Las criaturas que escuchan lo oyen desde más lejos.

@export var radio_chapoteo: float = 8.0
@export var cada: float = 0.45

var _jugador: Personaje = null
var _reloj: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitorable = false
	body_entered.connect(_al_entrar)
	body_exited.connect(_al_salir)
	set_physics_process(false)


func _al_entrar(cuerpo: Node3D) -> void:
	if cuerpo is Personaje:
		_jugador = cuerpo as Personaje
		_reloj = 0.0
		set_physics_process(true)


func _al_salir(cuerpo: Node3D) -> void:
	if cuerpo == _jugador:
		_jugador = null
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _jugador == null or not is_instance_valid(_jugador):
		return
	_reloj = maxf(_reloj - delta, 0.0)
	if _jugador.ruido <= 0.0 or _reloj > 0.0:
		return
	_reloj = cada
	var emisor: Node = _jugador.get_node_or_null("Ruido")
	if emisor != null and emisor.has_method("sonar"):
		emisor.call("sonar", maxf(radio_chapoteo, _jugador.ruido), false)
