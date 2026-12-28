function onCreate()
	for i = 0, getProperty('unspawnNotes.length') - 1 do
		if getPropertyFromGroup('unspawnNotes', i, 'noteType') == 'Legacy Note' then
			setPropertyFromGroup('unspawnNotes', i, 'ignoreNote', true);
			setVar('ownNotes', (getVar('ownNotes') or 0) + 1);
		end
	end
end
