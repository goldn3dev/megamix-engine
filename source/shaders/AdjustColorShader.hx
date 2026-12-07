package shaders;

import flixel.addons.display.FlxRuntimeShader;

class AdjustColorShader extends FlxRuntimeShader
{
	public var hue(default, set):Float = 0;
	public var saturation(default, set):Float = 0;
	public var brightness(default, set):Float = 0;
	public var contrast(default, set):Float = 0;

	function set_hue(value:Float):Float { setFloat('hue', value); return hue = value; }
	function set_saturation(value:Float):Float { setFloat('saturation', value); return saturation = value; }
	function set_brightness(value:Float):Float { setFloat('brightness', value); return brightness = value; }
	function set_contrast(value:Float):Float { setFloat('contrast', value); return contrast = value; }

	public function new()
	{
		super('
		#pragma header
		uniform float hue;
		uniform float saturation;
		uniform float brightness;
		uniform float contrast;

		void main()
		{
			vec4 tex = flixel_texture2D(bitmap, openfl_TextureCoordv);
			vec3 c = tex.a > 0.0 ? tex.rgb / tex.a : tex.rgb;

			float h = radians(hue);
			vec3 k = vec3(0.57735);
			c = c * cos(h) + cross(k, c) * sin(h) + k * dot(k, c) * (1.0 - cos(h));
			c = clamp(c + brightness / 255.0, 0.0, 1.0);
			c = clamp((c - 0.5) * (1.0 + contrast / 100.0 * (contrast > 0.0 ? 1.5 : 1.0)) + 0.5, 0.0, 1.0);
			float grey = dot(c, vec3(0.3086, 0.6094, 0.0820));
			c = clamp(mix(vec3(grey), c, 1.0 + saturation / 100.0 * (saturation > 0.0 ? 2.0 : 1.0)), 0.0, 1.0);
			gl_FragColor = vec4(c * tex.a, tex.a);
		}');
	}
}
