shader_type canvas_item;
render_mode blend_mix, unshaded;

uniform vec2 world_size;
uniform vec2 flame_position;
uniform float light_radius;
uniform int torch_count = 0;
uniform vec2 torch_positions[12];
uniform float lightning = 0.0;
const float LIGHT_STRENGTH = 0.42;
const float TORCH_RADIUS_SQUARED = 48400.0;

void fragment() {
	vec2 world_position = UV * world_size;
	float light = LIGHT_STRENGTH * (1.0 - smoothstep(0.0, light_radius, distance(world_position, flame_position)));
	for (int i = 0; i < torch_count; i++) {
		vec2 offset = world_position - torch_positions[i];
		float glow = 0.69 * (1.0 - smoothstep(0.0, TORCH_RADIUS_SQUARED, dot(offset, offset)));
		light = max(light, glow);
	}
	float darkness = 1.0 - max(light, lightning);
	COLOR = vec4(vec3(0.10, 0.15, 0.22) * lightning, darkness);
}
