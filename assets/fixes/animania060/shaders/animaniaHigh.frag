// The mod's high.frag, a blur away from the middle, without gl_FragCoord: that isn't always the texture's
#pragma header
uniform float iTime;
uniform float effectiveness;

void main()
{
	float focusPower = (20.0 + sin(iTime * 4.0) * 3.0) * effectiveness;
	vec2 focus = openfl_TextureCoordv - vec2(0.5);
	vec4 outColor = vec4(0.0);

	for (int i = 0; i < 12; i++)
	{
		float power = 1.0 - focusPower / openfl_TextureSize.x * float(i) * 0.75;
		outColor += flixel_texture2D(bitmap, focus * power + vec2(0.5));
	}
	gl_FragColor = outColor / 12.0;
}
