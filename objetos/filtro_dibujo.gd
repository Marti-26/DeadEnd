class_name FiltroDibujo
extends CanvasLayer
## Filtro de pantalla con acabado de dibujo (shaders/filtro_dibujo.gdshader).
## Se pone como nodo en cualquier escena. Va en la capa -1: debajo del HUD y de los
## efectos de estrés, así que solo cambia cómo se ve el mundo.

@export var activo: bool = true:
	set(valor):
		activo = valor
		visible = valor
@export_range(0.0, 1.0) var tinta: float = 0.55
@export_range(2.0, 32.0) var niveles: float = 12.0
@export_range(0.0, 1.0) var mezcla_niveles: float = 0.4
@export_range(0.0, 0.2) var papel: float = 0.05
@export_range(0.0, 1.0) var trazo: float = 0.35

const SHADER: Shader = preload("res://shaders/filtro_dibujo.gdshader")


func _ready() -> void:
	layer = -1
	visible = activo
	var rect: ColorRect = ColorRect.new()
	rect.name = "Filtro"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("tinta", tinta)
	mat.set_shader_parameter("niveles", niveles)
	mat.set_shader_parameter("mezcla_niveles", mezcla_niveles)
	mat.set_shader_parameter("papel", papel)
	mat.set_shader_parameter("trazo", trazo)
	rect.material = mat
	add_child(rect)
