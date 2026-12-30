extends Node3D
## Segundo piso de la Estación Galería: la zona segura (niveles/zona_segura_galeria.gd,
## misma luz azul de la Línea 1) con su estación de carga. Al fondo, la puerta de los baños.

const RUTAS_HAMSTER: Array[String] = [
	"res://assets/npcs y posters/hamster_idle_frente_1.png",
	"res://assets/npcs y posters/hamster_idle_frente_2.png",
]
const RUTAS_ARDILLA: Array[String] = [
	"res://assets/npcs y posters/ardilla_idle_frente_1.png",
	"res://assets/npcs y posters/ardilla_idle_frente_2.png",
]


func _ready() -> void:
	var decorado: Node3D = get_node_or_null("Decorado") as Node3D
	if decorado == null or not decorado.has_method("_visitante"):
		return
	var sala: Node3D = decorado.get_node_or_null("Sala") as Node3D
	if sala == null:
		return
	var frases_hamster: Array[String] = [
		"Yo ya no entro ahí. Me miré en el espejo y tardé en devolverme el saludo.",
		"Aquí arriba no llega nada. Ni el ruido.",
		"Allá adentro las luces se van apagando solas.",
	]
	var frases_ardilla: Array[String] = [
		"Si te cansas, siéntate. Nadie te va a apurar aquí.",
		"La máquina de café da vueltas, pero nunca café.",
		"El último tren va a la Terminal Sur. Dicen que allá sale el sol.",
	]
	decorado.call("_visitante", sala, "Hamster", RUTAS_HAMSTER, Vector3(-6.78, 0.5, 2.62), 1.2, 23.0, 528.0, Color(1.0, 0.9, 0.95), 0.8, "HÁMSTER", frases_hamster)
	decorado.call("_visitante", sala, "Ardilla", RUTAS_ARDILLA, Vector3(12.6, 0.0, -2.6), 1.35, 19.0, 484.0, Color(0.55, 0.65, 1.0), 0.55, "ARDILLA", frases_ardilla)
