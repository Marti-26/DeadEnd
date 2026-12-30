shader_type canvas_item;
// Filtro de pantalla "dibujado": tinta en los bordes, color en pocos tonos y grano de
// papel. Va debajo del HUD, así que solo afecta el mundo.

uniform sampler2D pantalla : hint_screen_texture, filter_linear_mipmap;
uniform float tinta : hint_range(0.0, 1.0) = 0.55;      // fuerza de los contornos
uniform float umbral_tinta : hint_range(0.0, 0.5) = 0.07;
uniform vec3 color_tinta : source_color = vec3(0.07, 0.04, 0.05);
uniform float niveles : hint_range(2.0, 32.0) = 9.0;     // tonos por canal (posterizado)
uniform float mezcla_niveles : hint_range(0.0, 1.0) = 0.55;
uniform float papel : hint_range(0.0, 0.2) = 0.05;       // grano de papel
uniform float trazo : hint_range(0.0, 1.0) = 0.35;       // leve "pincelada" que suaviza el detalle

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float r2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), u.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), u.x), u.y);
}
float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 uv = SCREEN_UV;
	// Pincelada: mezcla con una versión desenfocada a lo largo de un ruido lento.
	float ang = r2(uv * vec2(90.0, 50.0)) * 6.2831;
	vec2 dir = vec2(cos(ang), sin(ang)) * px * 1.5;
	vec3 base = texture(pantalla, uv).rgb;
	vec3 suave = (texture(pantalla, uv + dir).rgb + texture(pantalla, uv - dir).rgb + base) / 3.0;
	vec3 c = mix(base, suave, trazo);
	// Contornos (Sobel sobre la luminancia).
	float tl = luma(texture(pantalla, uv + px * vec2(-1.0, -1.0)).rgb);
	float t = luma(texture(pantalla, uv + px * vec2(0.0, -1.0)).rgb);
	float tr = luma(texture(pantalla, uv + px * vec2(1.0, -1.0)).rgb);
	float l = luma(texture(pantalla, uv + px * vec2(-1.0, 0.0)).rgb);
	float r = luma(texture(pantalla, uv + px * vec2(1.0, 0.0)).rgb);
	float bl = luma(texture(pantalla, uv + px * vec2(-1.0, 1.0)).rgb);
	float b = luma(texture(pantalla, uv + px * vec2(0.0, 1.0)).rgb);
	float br = luma(texture(pantalla, uv + px * vec2(1.0, 1.0)).rgb);
	float gx = -tl - 2.0 * l - bl + tr + 2.0 * r + br;
	float gy = -tl - 2.0 * t - tr + bl + 2.0 * b + br;
	float borde = smoothstep(umbral_tinta, umbral_tinta * 2.5, length(vec2(gx, gy)));
	// Tonos limitados (como colores elegidos a mano).
	vec3 post = floor(c * niveles + 0.5) / niveles;
	c = mix(c, post, mezcla_niveles);
	c = mix(c, color_tinta, borde * tinta);
	// Papel.
	float grano = r2(FRAGCOORD.xy * 0.35) * 0.6 + r2(FRAGCOORD.xy * 1.3) * 0.4;
	c *= 1.0 + (grano - 0.5) * papel * 2.0;
	COLOR = vec4(c, 1.0);
}
