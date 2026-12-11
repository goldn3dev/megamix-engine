import backend.Lan;
import objects.LanNameTag;

// Multiplayer: Luigi and Yoshi sing the opponent's notes too, so their name is over them as it is over Wario
function onCreatePost()
{
	if (!Lan.connected) return;
	for (who in ['luigi', 'yoshi']) tag(who);
}

function tag(who)
{
	var name = game.opponentPlay ? Lan.myName() : Lan.rivalName;
	game.add(new LanNameTag(name, game.opponentPlay ? 0xFFFFD84A : 0xFFFFFFFF, function() {
		if (who == 'yoshi') return game.variables.get('yoshi');
		return game.gf != null && game.gf.curCharacter == 'lg2' ? game.gf : null;
	}));
}
