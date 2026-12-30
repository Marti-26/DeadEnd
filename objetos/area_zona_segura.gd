class_name AreaZonaSegura
extends Area3D
## Área genérica de zona segura (la de la Línea 1 la arma zona_segura.gd).
## Dentro: el estrés no sube y las criaturas no ven a la gata.

signal jugador_entro(cuerpo: Node3D)
signal jugador_salio(cuerpo: Node3D)

@export var grupo: String = Grupos.FUERA_DE_ALCANCE


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	body_entered.connect(_al_entrar)
	body_exited.connect(_al_salir)


func _al_entrar(cuerpo: Node3D) -> void:
	if cuerpo.is_in_group(Grupos.JUGADOR):
		cuerpo.add_to_group(Grupos.ZONA_SEGURA)
		if grupo != "":
			cuerpo.add_to_group(grupo)
		jugador_entro.emit(cuerpo)


func _al_salir(cuerpo: Node3D) -> void:
	if cuerpo.is_in_group(Grupos.JUGADOR):
		cuerpo.remove_from_group(Grupos.ZONA_SEGURA)
		if grupo != "":
			cuerpo.remove_from_group(grupo)
		jugador_salio.emit(cuerpo)
