shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;
// Reflejo de la gata que se va deformando: ondas, estiramiento, cortes de "glitch",
// doble imagen y ojos que se encienden en rojo. "distorsion" va de 0 (normal) a 1.

uniform sampler2D cuadro : source_color, filter_nearest;
uniform float distorsion : hint_range(0.0, 1.0) = 0.0;
uniform float voltear = 0.0;
uniform vec4 tinte : source_color = vec4(0.66, 0.82, 0.8, 1.0);
uniform float tiempo = 0.0;

float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }

vec4 muestra(vec2 uv) {
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return vec4(0.0);
	return texture(cuadro, uv);
}

void fragment() {
	float d = distorsion;
	vec2 uv = UV;
	if (voltear > 0.5) uv.x = 1.0 - uv.x;
	// Ondas que suben por el cuerpo.
	uv.x += sin(uv.y * 14.0 + tiempo * 3.0) * 0.025 * d;
	uv.y += sin(uv.x * 9.0 - tiempo * 2.0) * 0.01 * d;
	// La cabeza se alarga: la mitad de arriba se estira hacia abajo.
	uv.y = mix(uv.y, pow(uv.y, 1.0 + 0.6 * d), step(uv.y, 0.5));
	// Franjas que se corren (glitch), más seguido cuanto más distorsión.
	float banda = floor(uv.y * 24.0);
	float paso = floor(tiempo * 9.0);
	float salto = step(1.0 - 0.35 * d, h1(banda + paso * 13.0));
	uv.x += (h1(banda * 3.1 + paso) - 0.5) * 0.25 * d * salto;
	vec4 c = muestra(uv);
	// Doble imagen desfasada.
	vec4 eco = muestra(uv + vec2(0.04 + 0.03 * sin(tiempo * 1.7), -0.01) * d);
	c.rgb = mix(c.rgb, eco.rgb * 0.6, 0.35 * d * eco.a);
	c.a = max(c.a, eco.a * 0.45 * d);
	if (c.a < 0.4) discard;
	// Color: se apaga y desatura; lo más brillante (los ojos) se vuelve rojo.
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 col = mix(c.rgb, vec3(l), 0.6 * d) * tinte.rgb * (1.0 - 0.45 * d);
	// Ojos: lo más brillante en la zona de la cabeza (la chaqueta no cuenta).
	float cabeza = step(0.12, UV.y) * step(UV.y, 0.42);
	float brillo_ojos = smoothstep(0.62, 0.8, l) * step(0.7, c.r) * cabeza;
	col = mix(col, vec3(1.4, 0.05, 0.05), brillo_ojos * smoothstep(0.35, 0.9, d));
	ALBEDO = col;
}
