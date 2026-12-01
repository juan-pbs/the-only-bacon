shader_type canvas_item;

void fragment() {
	// The source sheet has a translucent studio backdrop around each object.
	COLOR.a = smoothstep(0.82, 0.97, COLOR.a);
}
