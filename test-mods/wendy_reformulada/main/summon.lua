-- Plays Wendy's whole summoning cast faster instead of cutting it short.
local VANILLA_CAST_TIME = 74 * GLOBAL.FRAMES -- when "busy" is dropped

AddStategraphPostInit("wilson", function(sg)
    local state = sg.states.summon_abigail
    if state == nil or state.wr_sped_up then
        return
    end
    state.wr_sped_up = true

    local speed = VANILLA_CAST_TIME / WR.SUMMON_TIME

    for _, event in ipairs(state.timeline) do
        event.time = event.time / speed
        local _fn = event.fn
        event.fn = function(inst, ...)
            _fn(inst, ...)
            local fx = inst.sg.statemem.fx
            if fx ~= nil and fx:IsValid() then
                fx.AnimState:SetDeltaTimeMultiplier(speed)
            end
        end
    end

    local _onenter = state.onenter
    state.onenter = function(inst, ...)
        _onenter(inst, ...)
        inst.AnimState:SetDeltaTimeMultiplier(speed)
    end

    local _onexit = state.onexit
    state.onexit = function(inst, ...)
        inst.AnimState:SetDeltaTimeMultiplier(1)
        if _onexit ~= nil then
            _onexit(inst, ...)
        end
    end
end)
