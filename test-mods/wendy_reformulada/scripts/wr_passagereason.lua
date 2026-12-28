-- Why Wendy can't travel right now, as text, or nil when she can. Shared by the
-- map and the list. The rest time counts down here, on game time, so it stops
-- while the game is paused, as the real one does.
return function(data)
    data.opened = data.opened or GetTime()
    if data.reason == "COOLDOWN" and data.cooldown ~= nil then
        local left = data.cooldown - (GetTime() - data.opened)
        if left > 0 then
            return subfmt(STRINGS.WR_PASSAGE.COOLDOWN_TIME, { time = math.ceil(left) })
        end
        data.reason = data.nextreason -- whatever the rest was hiding
    end
    return data.reason ~= nil and STRINGS.WR_PASSAGE.REASONS[data.reason] or nil
end
