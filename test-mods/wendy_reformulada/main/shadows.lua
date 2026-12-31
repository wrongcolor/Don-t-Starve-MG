--------------------------------------------------------------------------
-- Abigail against the creatures of the shadows.
--
-- In vanilla she can't touch anything tagged "shadow": only players, who have
-- sanity, and the "crazy" can. So they never fight back at her either. Here she
-- fights the ones that go after Wendy or herself, the one Wendy is attacking,
-- and those she is ordered to attack. The others are left alone. Once hit, they
-- turn on her by themselves.
--
-- She doesn't get the "crazy" tag: it would let her hit anything at any time,
-- and shadows killed by a "crazy" one drop less.

local function IsShadowFoe(inst, target)
    local wendy = inst._playerlink
    if wendy == nil or not wendy:IsValid() then
        return false
    end
    local foe = target.components.combat.target
    if foe == inst then
        return true
    elseif foe == wendy then
        -- With the bone helm on they follow her, but do no harm.
        return target.HostileToPlayerTest == nil or target:HostileToPlayerTest(wendy)
    end
    local combat = wendy.components.combat
    local ordered = inst.wr_ordered or inst.components.combat.target == target
        or inst.sg.currentstate ~= nil and inst.sg.currentstate.name:find("^abigail_attack") ~= nil
    -- Only what Wendy herself could hit: when sane, hers can't be seen.
    return (combat.target == target or ordered) and combat:CanTarget(target)
end

AddPrefabPostInit("abigail", function(inst)
    if not GLOBAL.TheWorld.ismastersim then
        return
    end

    local combat = inst.replica.combat
    local _IsValidTarget = combat.IsValidTarget
    combat.IsValidTarget = function(self, target, ...)
        if _IsValidTarget(self, target, ...) then
            return true
        end
        -- The game's own conditions, without the one about shadows.
        return target ~= nil and target ~= inst
            and target.entity:IsValid() and target.entity:IsVisible()
            and target:HasTag("shadow") and not target:HasTag("spawnprotection")
            and target.components.combat ~= nil and not GLOBAL.IsEntityDead(target, true)
            and target:GetPosition().y <= self._attackrange:value()
            and IsShadowFoe(inst, target)
    end

    local _PushEvent = inst.PushEvent
    inst.PushEvent = function(self, event, ...)
        if event ~= "do_ghost_attackat" then
            return _PushEvent(self, event, ...)
        end
        inst.wr_ordered = true
        _PushEvent(self, event, ...)
        inst.wr_ordered = nil
    end
end)
