#pragma header

// The light from above after Dadbattle's video: holygrad.png as an overlay, which blend modes can't do, and rays
uniform float iTime;
uniform float amount;

float rays(vec2 source, vec2 direction, vec2 coord, float seedA, float seedB, float speed)
{
	vec2 to = coord - source;
	float angle = dot(normalize(to), direction);
	return clamp(0.45 + 0.15 * sin(angle * seedA + iTime * speed) + 0.30 + 0.20 * cos(-angle * seedB + iTime * speed), 0.0, 1.0) * clamp((1920.0 - length(to)) / 1920.0, 0.5, 1.0);
}

void main()
{
	vec2 uv = openfl_TextureCoordv;
	vec4 color = flixel_texture2D(bitmap, uv);

	vec2 coord = vec2((uv.x * 1280.0 + 320.0), (1.0 - uv.y) * 720.0);
	float ray = rays(vec2(384.0, 1080.0), normalize(vec2(1.0, -0.116)), coord, 36.2214, 21.11349, 1.5) * 0.5
		+ rays(vec2(576.0, 1152.0), normalize(vec2(1.0, 0.241)), coord, 22.3991, 18.0234, 1.1) * 0.4;
	color.rgb += clamp((ray * vec3(1.3, 1.2, 0.9) - 0.5) * 2.0 + 0.5, 0.0, 1.0) * 0.1 * amount;

	vec3 grad = mix(vec3(0.98, 0.89, 0.79), vec3(0.64, 0.40, 0.43), uv.y);
	vec3 over = mix(2.0 * color.rgb * grad, 1.0 - 2.0 * (1.0 - color.rgb) * (1.0 - grad), step(0.5, color.rgb));
	color.rgb = mix(color.rgb, clamp(over, 0.0, 1.0), mix(1.0, 0.42, uv.y) * 0.6 * amount);

	gl_FragColor = color;
}
