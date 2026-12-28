function onEvent(name, value1, value2)
	if name == 'Legacy Event' then setVar('events', (getVar('events') or '')..value1..'+'..value2..';') end
end
