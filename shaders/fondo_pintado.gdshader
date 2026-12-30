shader_type spatial;
// Proyecta una pintura (hecha en Krita sobre una imagen base) sobre la geometría,
// desde la misma dirección que la cámara ortográfica del juego. Como esa cámara nunca
// gira, la pintura queda pegada exactamente donde se pintó desde cualquier posición.
//
// La imagen de Krita ya es "lo que se ve en pantalla", pero el entorno de la escena le
// vuelve a aplicar su post-proceso (tonemap, contraste...). La curva "correccion" lo
// deshace para que en el juego se vea igual que en Krita. Se midió con
// herramientas/calibrar_fondo.gd para el entorno de la Galería.

uniform sampler2D pintura : filter_linear_mipmap, repeat_disable; // sin source_color: se lee tal cual (sRGB)
uniform vec3 derecha = vec3(1.0, 0.0, 0.0);
uniform vec3 arriba = vec3(0.0, 0.766, -0.643);
uniform vec4 encuadre = vec4(-45.5, -8.66, 86.5, 17.96); // u_min, v_min, ancho, alto
// Cuánto suman las luces del juego (linterna, parpadeos) encima de la pintura.
uniform float luz_dinamica : hint_range(0.0, 1.0) = 0.15;
uniform float brillo : hint_range(0.0, 3.0) = 1.0;
uniform bool corregir = true;
const float curva_r[17] = {0.0800, 0.1104, 0.1893, 0.2545, 0.3066, 0.3549, 0.3817, 0.3986, 0.4154, 0.4378, 0.4862, 0.5492, 0.6011, 0.6540, 0.6932, 0.7548, 0.9832};
const float curva_g[17] = {0.0800, 0.1717, 0.2114, 0.2346, 0.2511, 0.2722, 0.3049, 0.3624, 0.4141, 0.4637, 0.4921, 0.5254, 0.5631, 0.5935, 0.6330, 0.6939, 1.0000};
const float curva_b[17] = {0.0800, 0.1107, 0.1402, 0.1849, 0.2370, 0.2655, 0.3069, 0.3496, 0.3863, 0.4214, 0.4406, 0.4668, 0.5113, 0.5609, 0.6135, 0.7872, 1.0000};

varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 srgb_a_lineal(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec3 curva(vec3 y) {
	vec3 x = clamp(y, 0.0, 1.0) * 16.0;
	ivec3 i = ivec3(min(floor(x), vec3(15.0)));
	vec3 f = x - vec3(i);
	return vec3(mix(curva_r[i.r], curva_r[i.r + 1], f.r),
			mix(curva_g[i.g], curva_g[i.g + 1], f.g),
			mix(curva_b[i.b], curva_b[i.b + 1], f.b));
}

void fragment() {
	vec2 uv = vec2((dot(mundo, derecha) - encuadre.x) / encuadre.z,
			1.0 - (dot(mundo, arriba) - encuadre.y) / encuadre.w);
	vec3 s = clamp(texture(pintura, uv).rgb * brillo, 0.0, 1.0);
	// La curva da directamente la emisión que, tras el post-proceso, vuelve a mostrar
	// el mismo color que tiene el píxel en Krita.
	vec3 e = corregir ? curva(s) : srgb_a_lineal(s);
	ALBEDO = e * luz_dinamica;
	EMISSION = e;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
