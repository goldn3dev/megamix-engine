package backend;

import haxe.macro.Context;
import haxe.macro.Expr;

/** Gives lime's Window an onResizing, called when the game or a mod's script (not the player) is about to change its size. **/
class WindowMacro
{
	public static macro function build():Array<Field>
	{
		var fields:Array<Field> = Context.getBuildFields();
		for (field in fields)
		{
			if(field.name != 'resize') continue;
			switch(field.kind)
			{
				case FFun(f):
					var body:Expr = f.expr;
					f.expr = macro { if(onResizing != null && (width != __width || height != __height)) onResizing(); $body; };
				default:
			}
		}
		return fields.concat((macro class { public static var onResizing:Void->Void = null; }).fields);
	}
}
