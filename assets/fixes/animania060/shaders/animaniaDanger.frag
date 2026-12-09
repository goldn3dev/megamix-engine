#pragma header

// The red that reaches into the player's side of the health bar
uniform float cutoff;
uniform float fadeSize;
uniform float strength;

void main()
{
	vec2 uv = openfl_TextureCoordv;
	float a = flixel_texture2D(bitmap, uv).a * (1.0 - smoothstep(cutoff, cutoff + fadeSize, uv.x)) * strength;
	gl_FragColor = vec4(a, 0.0, 0.0, a);
}
