shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture :
	hint_screen_texture, repeat_disable, filter_nearest;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float distortion_strength = 0.22;
uniform float line_strength = 0.9;
uniform float line_count = 90.0;
uniform float effect_time = 0.0;

float random_value(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 offset = uv - vec2(0.5);

	float power = clamp(intensity, 0.0, 1.0);

	// Bildschirmrand unabhaengig vom Seitenverhaeltnis
	float edge_distance = max(
		abs(offset.x),
		abs(offset.y)
	) * 2.0;

	float edge = smoothstep(0.55, 1.0, edge_distance);

	// Verzerrung steigt bei hohem Tempo staerker an
	float distortion_power = pow(power, 1.7);

	vec2 warped_uv = vec2(0.5) + offset * (
		1.0 - edge * distortion_power * distortion_strength
	);

	warped_uv = clamp(
		warped_uv,
		vec2(0.001),
		vec2(0.999)
	);

	vec3 scene = textureLod(
		screen_texture,
		warped_uv,
		0.0
	).rgb;

	// Dezente Bewegungsunschaerfe am Rand
	vec2 blur_offset = offset * edge * distortion_power * 0.06;

	vec3 blur_sample = textureLod(
		screen_texture,
		warped_uv - blur_offset,
		0.0
	).rgb;

	scene = mix(
		scene,
		blur_sample,
		edge * distortion_power * 0.35
	);

	// SPEED LINES
	vec2 p = offset;
	p.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;

	float angle = atan(p.y, p.x + 0.00001);
	float count = floor(clamp(line_count / 3.0, 18.0, 32.0));

	float sector = (angle / 6.2831853 + 0.5) * count;
	float id = floor(sector);
	float local = fract(sector);

	float seed = random_value(id + 1.0);
	float seed_b = random_value(id + 57.0);

	// Individuelle Lebenszeit pro Strich
	float cycle = effect_time * mix(0.8, 1.8, seed)
		+ seed_b * 20.0;

	float life = fract(cycle);
	float generation = floor(cycle);

	float random_seed = random_value(
		id * 17.0 + generation * 31.0
	);

	// Unterschiedliche Positionen pro Durchlauf
	float line_center = mix(0.2, 0.8, random_seed);

	float angle_delta = (
		local - line_center
	) * 6.2831853 / count;

	float distance_px = abs(sin(angle_delta))
		* length(p) / SCREEN_PIXEL_SIZE.y;

	// Duennere und dickere einzelne Striche
	float width = mix(0.7, 1.8, seed_b);

	float line_shape = 1.0 - smoothstep(
		width,
		width + 0.8,
		distance_px
	);

	// Striche bewegen sich nach aussen
	float head = mix(0.72, 1.12, life);
	float line_length = mix(0.07, 0.19, random_seed);
	line_length *= mix(0.7, 1.3, power);

	float radial_shape =
		smoothstep(
			head - line_length,
			head - line_length + 0.025,
			edge_distance
		)
		* (1.0 - smoothstep(
			head - 0.015,
			head,
			edge_distance
		));

	// Individuelles Ein- und Ausblenden
	float fade = smoothstep(0.0, 0.18, life)
		* (1.0 - smoothstep(0.65, 1.0, life));

	// Wenige Striche am Anfang, mehr bei hohem Tempo
	float density = mix(0.25, 0.55, power);
	float active = step(random_seed, density);

	float brightness = mix(
		0.35,
		1.0,
		random_value(id + generation + 91.0)
	);

	float lines = line_shape
		* radial_shape
		* fade
		* active
		* brightness
		* smoothstep(0.02, 0.55, power)
		* line_strength;

	// Kontrast fuer helle und dunkle Umgebungen
	float luminance = dot(
		scene,
		vec3(0.299, 0.587, 0.114)
	);

	vec3 wind_color = mix(
		vec3(0.95, 0.98, 1.0),
		vec3(0.25, 0.32, 0.40),
		smoothstep(0.65, 0.95, luminance)
	);

	scene = mix(
		scene,
		wind_color,
		clamp(lines, 0.0, 0.85)
	);

	// Randverdunkelung
	scene *= 1.0 - edge * power * 0.12;

	COLOR = vec4(scene, 1.0);
}