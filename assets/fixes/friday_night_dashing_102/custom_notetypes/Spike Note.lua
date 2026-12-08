function onCreate()
	--Iterate over all notes
	for i = 0, getProperty('unspawnNotes.length')-1 do
		--Check if the note is an desviation note
		if getPropertyFromGroup('unspawnNotes', i, 'noteType') == 'Spike Note' then
			setPropertyFromGroup('unspawnNotes', i, 'texture', 'SpikeNOTE_assets'); --Change texture
				setPropertyFromGroup('unspawnNotes', i, 'ignoreNote', true); --Miss has no penalties
			setPropertyFromGroup('unspawnNotes', i, 'hitCausesMiss', true);
			setPropertyFromGroup('unspawnNotes', i, 'lowPriority', true);
			--only deadly while it touches the arrow
			setPropertyFromGroup('unspawnNotes', i, 'earlyHitMult', 0.4);
			setPropertyFromGroup('unspawnNotes', i, 'lateHitMult', 0.4);
			--smaller than a normal note, so it would sit off the middle of its lane
			setPropertyFromGroup('unspawnNotes', i, 'offsetX', (112 - getPropertyFromGroup('unspawnNotes', i, 'width')) / 2);
			setPropertyFromGroup('unspawnNotes', i, 'offsetY', (112 - getPropertyFromGroup('unspawnNotes', i, 'height')) / 2);

		end
	end
	--debugPrint('Script started!')
	function goodNoteHit(id, i, noteType, isSustainNote)
		if noteType == 'Spike Note' then
			setProperty('health', -500);
		characterPlayAnim('boyfriend', 'hurt', true);

	end
end
end

function noteMiss(id, noteData, noteType, isSustainNote)
	if noteType == 'Spike Note' then
		characterPlayAnim('boyfriend', 'dodge', true);
	end
end