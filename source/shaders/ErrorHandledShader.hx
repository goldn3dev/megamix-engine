package shaders;

import flixel.system.FlxAssets.FlxShader;
import flixel.addons.display.FlxRuntimeShader;
import openfl.display.Shader;
import lime.app.Application;

class ErrorHandledShader extends FlxShader implements IErrorHandler
{
	public var shaderName:String = '';
	public dynamic function onError(error:Dynamic):Void {}
	public function new(?shaderName:String)
	{
		this.shaderName = shaderName;
		super();
	}

	override function __initProgram(id:String)
		ErrorHandledShader.compile(this, id, error -> ErrorHandledShader.crashSave(shaderName, error, onError));
	
	// OpenFL's own doesn't say when it fails
	@:access(openfl.display.Shader) @:access(openfl.display3D)
	public static function compile(shader:Shader, id:String, onError:Dynamic->Void)
	{
		shader.program = shader.__context.createProgram(GLSL);
		try
		{
			var program = shader.program;
			program.uploadSources(shader.__glVertexSource, shader.__glFragmentSource);

			var gl = shader.__context.gl;
			if(gl.getProgramParameter(program.__glProgram, gl.LINK_STATUS) == 0)
				throw gl.getShaderInfoLog(program.__glVertexShader) + gl.getShaderInfoLog(program.__glFragmentShader) + gl.getProgramInfoLog(program.__glProgram);
			if(id != null) shader.__context.__programs.set(id, shader.program);
		}
		catch(error:Dynamic) onError(error);
		shader.glProgram = shader.program.__glProgram;
	}

	public static function crashSave(shaderName:String, error:Dynamic, onError:Dynamic) // prevent the app from dying immediately
	{
		if(shaderName == null) shaderName = 'unnamed';
		var alertTitle:String = 'Error on Shader: "$shaderName"';

		trace(error);

		#if SMOKE_TEST // which nobody would close the message of
		#elseif !debug
		// Save a crash log on Release builds
		var errMsg:String = "";
		var dateNow:String = Date.now().toString().replace(" ", "_").replace(":", "'");

		if (!FileSystem.exists('./crash/'))
			FileSystem.createDirectory('./crash/');

		var crashLogPath:String = './crash/shader_${shaderName}_${dateNow}.txt';
		File.saveContent(crashLogPath, error);
		Application.current.window.alert('Error log saved at: $crashLogPath', alertTitle);
		#else
		Application.current.window.alert('Error logs aren\'t created on debug builds, check the trace log instead.', alertTitle);
		#end

		onError(error);
	}
}

class ErrorHandledRuntimeShader extends FlxRuntimeShader implements IErrorHandler
{
	public var shaderName:String = '';
	public dynamic function onError(error:Dynamic):Void {}
	public function new(?shaderName:String, ?fragmentSource:String, ?vertexSource:String)
	{
		this.shaderName = shaderName;
		super(fragmentSource, vertexSource, '120'); // what mods wrote their shaders for
		// names Codename adds to the header, that mods define themselves
		var header:String = glFragmentHeaderRaw;
		__glFragmentPragmas = __glFragmentPragmas.copy();
		__glFragmentPragmas.set('header', header.substr(0, header.indexOf('#define map(')));
		__setDirty();
	}

	override function __initProgram(id:String)
		ErrorHandledShader.compile(this, id, error -> ErrorHandledShader.crashSave(shaderName, error, onError));
}

interface IErrorHandler
{
	public var shaderName:String;
	public dynamic function onError(error:Dynamic):Void;
}