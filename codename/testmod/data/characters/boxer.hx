function postCreate() trace("PASS character script " + this.curCharacter);
var danced = false;
function onDance(event) {
	if (!danced) trace("PASS character onDance");
	danced = true;
}
