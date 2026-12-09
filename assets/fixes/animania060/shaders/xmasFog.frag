#pragma header

// Overlay blending, which sprites can't do: over a bright picture it's SCREEN by 2c - 1, over a dark one MULTIPLY by 2c
uniform float overDark;

void main()
{
	vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
	gl_FragColor = vec4(overDark > 0.5 ? 2.0 * color.rgb : max(2.0 * color.rgb - color.a, 0.0), color.a);
}
