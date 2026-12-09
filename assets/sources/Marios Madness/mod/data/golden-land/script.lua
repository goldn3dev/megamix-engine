function onCreatePost()
    setProperty('gf.y',1000)
end
function onEvent(name,v1,v2)
    if name == 'Triggers Universal' then
        if v1 == '1' then
            doTweenY('gfY','gf',410,1,'circOut')
        end
    end
end