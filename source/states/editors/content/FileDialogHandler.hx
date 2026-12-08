package states.editors.content;

import openfl.net.FileFilter;

import haxe.Exception;
import haxe.io.Path;
import sys.io.File;
import lime.ui.FileDialog;
import lime.ui.FileDialogFilter;

import flixel.FlxBasic;

//Currently only supports OPEN and SAVE, might change that in the future, who knows
class FileDialogHandler extends FlxBasic
{
	// callbacks
	public var onComplete:Void->Void;
	public var onCancel:Void->Void;
	public var onError:Void->Void;

	public var data:String;
	public var path:String;
	public var completed:Bool = true;

	public function save(?fileName:String = '', ?dataToSave:String = '', ?onComplete:Void->Void, ?onCancel:Void->Void, ?onError:Void->Void)
	{
		_startUp(onComplete, onCancel, onError);

		var ext:String = Path.extension(fileName);
		FileDialog.saveFile(FlxG.stage.window, null, (path, _) -> _finish(path, function()
		{
			File.saveContent(path, dataToSave);
			trace('Saved file to: $path');
		}), ext == '' ? null : [new FileDialogFilter(ext.toUpperCase(), ext)], fileName);
	}

	public function open(?defaultName:String = null, ?title:String = null, ?filter:Array<FileFilter> = null, ?onComplete:Void->Void, ?onCancel:Void->Void, ?onError:Void->Void)
	{
		_startUp(onComplete, onCancel, onError);

		if(filter == null) filter = [new FileFilter('JSON', 'json')];
		FileDialog.openFile(FlxG.stage.window, title, (paths, _) -> _finish(paths == null ? null : paths[0], function()
		{
			data = File.getContent(path);
			trace('Loaded file from: $path');
		}), [for (type in filter) new FileDialogFilter(type.description, type.extension.replace('*.', ''))], defaultName);
	}

	public function openDirectory(?title:String = null, ?onComplete:Void->Void, ?onCancel:Void->Void, ?onError:Void->Void)
	{
		_startUp(onComplete, onCancel, onError);
		FileDialog.openDirectory(FlxG.stage.window, title, paths -> _finish(paths == null ? null : paths[0], () -> trace('Loaded directory: $path')));
	}

	function _startUp(onComplete:Void->Void, onCancel:Void->Void, onError:Void->Void)
	{
		if(!completed)
		{
			throw new Exception('You must finish previous operation before starting a new one.');
		}

		this.onComplete = onComplete;
		this.onCancel = onCancel;
		this.onError = onError;
		this.completed = false;

		this.data = null;
		this.path = null;
	}

	// No path is the dialog being cancelled
	function _finish(path:String, action:Void->Void)
	{
		if(!exists) return; // destroyed while the dialog was open

		this.completed = true;
		if(path == null || path.length < 1)
		{
			if(onCancel != null) onCancel();
			return;
		}

		this.path = path;
		try action()
		catch(e:Exception)
		{
			trace('$path: ${e.message}');
			if(onError != null) onError();
			return;
		}
		if(onComplete != null) onComplete();
	}

	override function destroy()
	{
		onComplete = null;
		onCancel = null;
		onError = null;
		data = null;
		path = null;
		completed = true;
		super.destroy();
	}
}
