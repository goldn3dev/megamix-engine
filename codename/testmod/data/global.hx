// runs all the time that the mod does
import funkin.backend.system.Flags;
import funkin.backend.scripting.ModState;

static var launches:Int = 0;
static function testStatic(x) return x * 2;

function new() {
	launches++;
	trace("PASS global script");
	trace((Flags.customFlags.get("TEST_FLAG") == "hello" ? "PASS" : "FAIL") + " modpack.ini flags");
	FlxG.save.data.testLaunches = (FlxG.save.data.testLaunches == null ? 0 : FlxG.save.data.testLaunches) + 1;
	FlxG.save.flush();
	trace((FlxG.save.data.testLaunches > 0 ? "PASS" : "FAIL") + " save " + FlxG.save.data.testLaunches);
}

// the way that most mods put their own menus in
function preStateSwitch() {
	if (FlxG.game._requestedState is TitleState) {
		FlxG.game._requestedState = new ModState("TestMenu");
		trace("PASS state replaced by the global script");
	}
}

var updated = false;
function update(elapsed:Float) {
	if (!updated) trace("PASS global update");
	updated = true;
}

function destroy() trace("PASS global destroy");
