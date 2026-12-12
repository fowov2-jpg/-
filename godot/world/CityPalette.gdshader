shader_type canvas_item;
render_mode unshaded;
uniform float detail : hint_range(0.0,1.0) = 0.0;
void fragment() {
	vec4 art = texture(TEXTURE, UV);
	float lum = dot(art.rgb,vec3(0.2126,0.7152,0.0722));
	vec3 quiet = mix(vec3(0.14,0.20,0.22),vec3(0.75,0.78,0.73),pow(clamp(lum,0.0,1.0),0.92));
	vec3 original = art.rgb * vec3(0.99,1.0,1.01);
	COLOR = vec4(mix(quiet,original,mix(0.40,0.94,detail)),art.a);
}
