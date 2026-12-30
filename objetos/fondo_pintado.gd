@tool
class_name FondoPintado
extends Node
## Pone la pintura de Krita sobre el decorado de la escena.
##
## Flujo:
##  1. herramientas/render_fondo.gd genera base_luz.png, base_plano.png y encuadre.json.
##  2. En Krita se pinta encima (arte_fondos/fuentes/*.ora) y se exporta como PNG a
##     la ruta de "pintura" (mismo tamaño que la imagen base).
##  3. Este nodo cambia el material de todo el decorado estático por uno que proyecta esa
##     pintura. Lo que brilla (tubos, neones, conos de luz), los pósters, los personajes,
##     el metro y los puntos de activación conservan su material original.

@export_file("*.png") var pintura: String = ""
@export_file("*.json") var encuadre: String = ""
## Nodos cuyo contenido se pinta (por defecto, el decorado que arma el script del nivel).
@export var raices: Array[NodePath] = [NodePath("../Decorado")]
@export var activo: bool = true:
	set(valor):
		activo = valor
		if is_inside_tree():
			_aplicar.call_deferred()
@export_range(0.0, 1.0) var luz_dinamica: float = 0.15:
	set(valor):
		luz_dinamica = valor
		if _material != null:
			_material.set_shader_parameter("luz_dinamica", valor)
@export_range(0.0, 3.0) var brillo: float = 1.0:
	set(valor):
		brillo = valor
		if _material != null:
			_material.set_shader_parameter("brillo", valor)

const SHADER: Shader = preload("res://shaders/fondo_pintado.gdshader")
const CONO: Shader = preload("res://zona_b/cono_luz.gdshader")

var _material: ShaderMaterial = null
var _originales: Dictionary = {}


func _ready() -> void:
	# El decorado se arma en el _ready del nivel: esperar a que exista.
	_aplicar.call_deferred()


func _aplicar() -> void:
	_restaurar()
	if not activo or pintura == "" or encuadre == "" or not ResourceLoader.exists(pintura):
		return
	var datos: Variant = JSON.parse_string(FileAccess.get_file_as_string(encuadre))
	if not datos is Dictionary:
		push_warning("FondoPintado: no se pudo leer " + encuadre)
		return
	var d: Dictionary = datos
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("pintura", load(pintura))
	var der: Array = d["derecha"]
	var arr: Array = d["arriba"]
	_material.set_shader_parameter("derecha", Vector3(der[0], der[1], der[2]))
	_material.set_shader_parameter("arriba", Vector3(arr[0], arr[1], arr[2]))
	_material.set_shader_parameter("encuadre", Vector4(float(d["u_min"]), float(d["v_min"]), float(d["u_max"]) - float(d["u_min"]), float(d["v_max"]) - float(d["v_min"])))
	_material.set_shader_parameter("luz_dinamica", luz_dinamica)
	_material.set_shader_parameter("brillo", brillo)
	for ruta: NodePath in raices:
		var raiz: Node = get_node_or_null(ruta)
		if raiz == null:
			continue
		for n: Node in raiz.find_children("*", "GeometryInstance3D", true, false):
			var g: GeometryInstance3D = n as GeometryInstance3D
			if _se_respeta(g):
				continue
			_originales[g] = g.material_override
			g.material_override = _material


func _restaurar() -> void:
	for g: Variant in _originales.keys():
		if is_instance_valid(g):
			(g as GeometryInstance3D).material_override = _originales[g]
	_originales.clear()


func _se_respeta(g: GeometryInstance3D) -> bool:
	if g is Label3D or g is SpriteBase3D or g is CPUParticles3D or g is GPUParticles3D:
		return true
	if not g.visible:
		return true
	# Pósters (tienen su propio arte) y cualquier cosa dentro de un nodo con script de póster.
	var p: Node = g
	while p != null and p != self.get_parent():
		var guion: Script = p.get_script() as Script
		if guion != null and guion.resource_path.ends_with("poster_pared.gd"):
			return true
		p = p.get_parent()
	var m: Material = g.material_override
	if m == null and g is MeshInstance3D:
		var mi: MeshInstance3D = g as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			m = mi.get_active_material(0)
	if m is StandardMaterial3D:
		var s: StandardMaterial3D = m as StandardMaterial3D
		if s.emission_enabled and s.emission_energy_multiplier > 0.5:
			return true   # tubos, neones, pilotos, pantallas
		if s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return true   # vidrios
	elif m is ShaderMaterial:
		var sh: Shader = (m as ShaderMaterial).shader
		if sh == CONO:
			return true   # conos de luz
		if sh != null and sh.resource_path.ends_with("ladrillo.gdshader"):
			return false
		if sh != null and sh.code.contains("blend_add"):
			return true
	return false
