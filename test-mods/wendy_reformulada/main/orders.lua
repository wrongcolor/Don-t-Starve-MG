--------------------------------------------------------------------------
-- Abigail always gets back to Wendy.
--
-- "Attack at" often leaves her far from Wendy, among the creatures she struck.
-- When calm she doesn't fight that far away, she only walks back, and in vanilla
-- the creatures still block her with their bodies: she pushes against them,
-- without moving, until the next order. Here nothing blocks her on the way back,
-- just like during the attack itself.

local CHECK_TIME = .25

local function IsComingBack(inst)
    local wendy = inst._playerlink
    if wendy == nil or not wendy:IsValid() or inst.inlimbo then
        return false
    end
    -- Too far to fight: whatever goes after her, she leaves it.
    if inst.is_defensive and not inst:IsWithinDefensiveRange()
        or not inst.is_defensive and not inst:IsNear(wendy, TUNING.ABIGAIL_COMBAT_TARGET_DISTANCE + 2) then
        return true
    elseif inst.components.combat.target ~= nil then
        return false
    end
    -- Beyond this distance she goes after Wendy, see her brain.
    local range = inst.is_defensive and TUNING.ABIGAIL_DEFENSIVE_MED_FOLLOW or TUNING.ABIGAIL_AGGRESSIVE_MED_FOLLOW
    return not inst:IsNear(wendy, range)
end

AddPrefabPostInit("abigail", function(inst)
    if not GLOBAL.TheWorld.ismastersim then
        return
    end

    local swooping = false -- what the game itself asked for
    local _SetTransparentPhysics = inst.SetTransparentPhysics
    inst.SetTransparentPhysics = function(inst, on, ...)
        swooping = on
        _SetTransparentPhysics(inst, on or inst.wr_coming_back == true, ...)
    end

    inst:DoPeriodicTask(CHECK_TIME, function()
        local back = IsComingBack(inst)
        if back ~= (inst.wr_coming_back == true) then
            inst.wr_coming_back = back or nil
            _SetTransparentPhysics(inst, swooping or back)
        end
    end)
end)
