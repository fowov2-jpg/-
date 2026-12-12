shader_type canvas_item;
render_mode unshaded;
uniform float detail : hint_range(0.0,1.0) = 0.0;
void fragment() {
	vec4 art = texture(TEXTURE, UV);
	float lum = dot(art.rgb,vec3(0.2126,0.7152,0.0722));
	vec3 quiet = mix(vec3(0.115,0.185,0.205),vec3(0.66,0.73,0.70),pow(clamp(lum,0.0,1.0),0.90));
	vec3 original = art.rgb * vec3(0.94,1.0,0.98);
	COLOR = vec4(mix(quiet,original,mix(0.16,0.82,detail)),art.a);
}
