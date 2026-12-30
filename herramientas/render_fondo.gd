extends SceneTree
## Genera las imágenes base de un fondo para pintarlas encima en Krita.
## Renderiza la escena con la misma inclinación que la cámara del juego, en una sola tira
## larga, sin la gata, el metro, partículas ni HUD.
##
## Uso (desde la carpeta del proyecto):
##   godot --path . -s res://herramientas/render_fondo.gd -- <escena.tscn> <carpeta_salida> [px_por_metro]
## Ejemplo:
##   godot --path . -s res://herramientas/render_fondo.gd -- res://niveles/estacion_galeria.tscn arte_fondos/galeria 80
##
## Deja en la carpeta: base_luz.png, base_plano.png y encuadre.json (los límites que
## necesita objetos/fondo_pintado.gd para proyectar la pintura en el mismo lugar).

const OCULTAR: Array[String] = ["Personaje", "Metro", "HUD", "Celular"]


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("Uso: -- <escena.tscn> <carpeta_salida> [px_por_metro]")
		quit(1)
		return
	_render(args[0], args[1], float(args[2]) if args.size() > 2 else 80.0)


func _render(ruta: String, carpeta: String, px_por_metro: float) -> void:
	await process_frame
	change_scene_to_file(ruta)
	for i: int in 8:
		await physics_frame
	var escena: Node = current_scene
	var camara_juego: Camera3D = escena.get_node_or_null("Camara") as Camera3D
	if camara_juego == null:
		push_error("La escena no tiene un nodo Camara")
		quit(1)
		return
	var base: Basis = camara_juego.global_basis.orthonormalized()
	var derecha: Vector3 = base.x
	var arriba: Vector3 = base.y
	var adelante: Vector3 = -base.z
	for nombre: String in OCULTAR:
		var n: Node = escena.get_node_or_null(nombre)
		if n is Node3D:
			(n as Node3D).visible = false
		elif n is CanvasLayer:
			(n as CanvasLayer).visible = false
	# Sin la pintura proyectada ni filtros: se quiere la escena "cruda".
	for n: Node in escena.find_children("*", "", true, false):
		if n.get_script() != null and (n.get_script() as Script).resource_path.ends_with("fondo_pintado.gd"):
			n.set("activo", false)
	for n: Node in escena.find_children("*", "", true, false):
		if n is CPUParticles3D or n is GPUParticles3D:
			(n as Node3D).visible = false
		if n is Light3D and n.get_script() != null and "energia_base" in n:
			n.set_process(false)
			(n as Light3D).light_energy = float(n.get("energia_base"))
	# Encuadre: todo lo que puede llegar a ver la cámara del juego.
	var limites: Rect2 = _limites(escena, camara_juego, derecha, arriba)
	var ancho_px: int = int(ceil(limites.size.x * px_por_metro))
	var alto_px: int = int(ceil(limites.size.y * px_por_metro))
	# Se renderiza por tramos: el renderizador Compatibility solo dibuja ~32 luces a la vez,
	# así que una sola foto de toda la estación saldría casi a oscuras.
	var ancho_tramo_m: float = 10.0
	var tramo_px: int = int(ceil(ancho_tramo_m * px_por_metro))
	var vista: SubViewport = SubViewport.new()
	vista.size = Vector2i(tramo_px, alto_px)
	vista.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vista.msaa_3d = Viewport.MSAA_4X
	root.add_child(vista)
	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = limites.size.y
	cam.near = 0.05
	cam.far = 300.0
	vista.add_child(cam)
	cam.global_basis = base
	cam.current = true
	var destino: String = carpeta if carpeta.is_absolute_path() else ProjectSettings.globalize_path("res://" + carpeta)
	DirAccess.make_dir_recursive_absolute(destino)
	for pasada: String in ["luz", "plano"]:
		vista.debug_draw = Viewport.DEBUG_DRAW_UNSHADED if pasada == "plano" else Viewport.DEBUG_DRAW_DISABLED
		var lienzo: Image = Image.create(ancho_px, alto_px, false, Image.FORMAT_RGBA8)
		var x_px: int = 0
		while x_px < ancho_px:
			var u_centro: float = limites.position.x + (float(x_px) + tramo_px * 0.5) / px_por_metro
			cam.global_position = derecha * u_centro + arriba * limites.get_center().y - adelante * 120.0
			for i: int in 4:
				await process_frame
			var trozo: Image = vista.get_texture().get_image()
			trozo.convert(Image.FORMAT_RGBA8)
			var w: int = mini(tramo_px, ancho_px - x_px)
			lienzo.blit_rect(trozo, Rect2i(0, 0, w, alto_px), Vector2i(x_px, 0))
			x_px += tramo_px
		lienzo.save_png(destino.path_join("base_%s.png" % pasada))
	var datos: Dictionary = {
		"escena": ruta,
		"u_min": limites.position.x, "u_max": limites.end.x,
		"v_min": limites.position.y, "v_max": limites.end.y,
		"derecha": [derecha.x, derecha.y, derecha.z],
		"arriba": [arriba.x, arriba.y, arriba.z],
		"px_por_metro": px_por_metro,
		"ancho_px": ancho_px, "alto_px": alto_px,
	}
	var f: FileAccess = FileAccess.open(destino.path_join("encuadre.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(datos, "\t"))
	f.close()
	print("FONDO listo: ", destino, " · ", ancho_px, "x", alto_px, " px")
	quit()


## Rectángulo (en coordenadas de pantalla de la cámara: u = derecha, v = arriba) que cubre
## todo lo que la cámara del juego puede mostrar según sus límites de seguimiento.
func _limites(escena: Node, cam: Camera3D, derecha: Vector3, arriba: Vector3) -> Rect2:
	var rango_x: Vector2 = cam.get("rango_x") if "rango_x" in cam else Vector2.ZERO
	if rango_x == Vector2.ZERO and "limite_x" in cam:
		rango_x = Vector2(-float(cam.get("limite_x")), float(cam.get("limite_x")))
	var limite_z: Vector2 = cam.get("limite_z") if "limite_z" in cam else Vector2(-2.0, 2.0)
	var medio_alto: float = cam.size * 0.5 + 0.6
	var medio_ancho: float = cam.size * 0.5 * (21.0 / 9.0) + 0.5   # cubre hasta pantallas ultra anchas
	var u0: float = rango_x.x - medio_ancho
	var u1: float = rango_x.y + medio_ancho
	var v_a: float = arriba.dot(Vector3(0.0, 0.0, limite_z.x))
	var v_b: float = arriba.dot(Vector3(0.0, 0.0, limite_z.y))
	var v0: float = minf(v_a, v_b) - medio_alto
	var v1: float = maxf(v_a, v_b) + medio_alto
	return Rect2(u0, v0, u1 - u0, v1 - v0)
