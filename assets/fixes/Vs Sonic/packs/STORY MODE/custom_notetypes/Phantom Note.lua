local dropTime = 0
local healthDrop = 0

function onCreate()
	for i = 0, getProperty('unspawnNotes.length')-1 do
		if getPropertyFromGroup('unspawnNotes', i, 'noteType') == 'Phantom Note' then
			setProperty('unspawnNotes['..i..'].texture', 'noteSkins/dani')
			setProperty('unspawnNotes['..i..'].noteSplashDisabled', true)
			setProperty('unspawnNotes['..i..'].ignoreNote', true)
			setProperty('unspawnNotes['..i..'].noAnimation', true)
			setProperty('unspawnNotes['..i..'].hitHealth', 0)
			setProperty('unspawnNotes['..i..'].ratingDisabled', true)
		end
	end
end

function onUpdatePost(e)
	if (getVar('rings') or 0) > 0 then return end
	if dropTime > 0 then
		dropTime = dropTime - e
		addHealth(-healthDrop * (e / (1 / 120)))
	end
	if dropTime <= 0 then
		healthDrop = 0
		dropTime = 0
	end
end

--only for whoever hit it: Boyfriend, or the opponent in Play as Opponent
function goodNoteHit(id,nd,nt,isn)
	if not getProperty('opponentPlay') then hit(nt, isn) end
end

function opponentNoteHit(id,nd,nt,isn)
	if getProperty('opponentPlay') then hit(nt, isn) end
end

function hit(nt, isn)
	if not isn and nt == 'Phantom Note' then
		if (getVar('rings') or 0) > 0 then
			callOnScripts('updateRingCounter', {-1})
			return
		end
		playSound('phantom', 0.35)
		healthDrop = healthDrop + 0.00025
		dropTime = 10
	end
end

function ringHit()
	dropTime = math.max(dropTime - 2, 0)
end
