-- The bond bar, and the fusion it pays for: with the bar full, Abigail goes into
-- Wendy. Until the bar runs out, Wendy's blows also land as Abigail's, on
-- everyone around the target, and she runs faster, through her enemies. Then
-- Abigail bursts out of her.
local G = GLOBAL
local STRINGS = G.STRINGS
local GetTime = G.GetTime

local NS = "wendy_reformulada"

local function SayReason(player, reason)
    if player.components.talker ~= nil then
        player.components.talker:Say(STRINGS.WR_BOND.REASONS[reason])
    end
end

-- Abigail, only while she is out and able to act.
local function GetAbigail(wendy)
    local ghostlybond = wendy.components.ghostlybond
    local abigail = ghostlybond ~= nil and ghostlybond.summoned and ghostlybond.ghost or nil
    return abigail ~= nil and abigail:IsValid() and not abigail.inlimbo
        and not abigail.components.health:IsDead()
        and not abigail.sg:HasStateTag("dissipate")
        and abigail or nil
end
WR_GetAbigail = GetAbigail -- also used by main/passage.lua

--------------------------------------------------------------------------
-- Abigail's side

AddPrefabPostInit("abigail", function(inst)
    if not G.TheWorld.ismastersim then
        return
    end

    local function GetBond()
        return inst._playerlink ~= nil and inst._playerlink.components.wr_bond or nil
    end

    inst:ListenForEvent("onhitother", function(inst, data)
        local bond = GetBond()
        if bond ~= nil and data ~= nil and data.target ~= nil then
            local nostrum = WR_GetElixir(inst, "ghostlyelixir_attack_buff") ~= nil
            bond:OnAbigailHit(data.target, nostrum and WR.BOND_NOSTRUM_MULT or 1)
        end
    end)
    inst:ListenForEvent("attacked", function()
        local bond = GetBond()
        if bond ~= nil then
            bond:TouchCombat()
        end
    end)
    inst:ListenForEvent("death", function()
        local bond = GetBond()
        if bond ~= nil then
            bond:Break()
        end
    end)
end)

--------------------------------------------------------------------------
-- Wendy's side

-- While fused she goes through creatures, but not through trees or walls. The
-- client does it too, as it predicts where she goes. Jumps and trips change what
-- she bumps into and then put it all back, so it is done again now and then.
local COLLISION = G.COLLISION
local function UpdateCollision(inst)
    if inst:HasTag("playerghost") or inst.sg ~= nil and inst.sg.statemem.isphysicstoggle then
        return
    end
    for _, group in ipairs({ COLLISION.CHARACTERS, COLLISION.GIANTS }) do
        if inst._wr_fused:value() then
            inst.Physics:ClearCollidesWith(group)
        else
            inst.Physics:CollidesWith(group)
        end
    end
end

local function OnFusedDirty(inst)
    if not (G.TheWorld.ismastersim or inst == G.ThePlayer) then
        return
    end
    if inst.wr_collision_task ~= nil then
        inst.wr_collision_task:Cancel()
        inst.wr_collision_task = nil
    end
    if inst._wr_fused:value() then
        inst.wr_collision_task = inst:DoPeriodicTask(.25, UpdateCollision)
    end
    UpdateCollision(inst)
end

local function IsBusy(wendy)
    local sg = wendy.sg
    return wendy.is_teleporting or not wendy.entity:IsVisible()
        or sg:HasStateTag("nointerrupt") or sg:HasStateTag("jumping")
        or sg:HasStateTag("drowning") or sg:HasStateTag("falling")
end

-- Abigail is kept the way the flower keeps her, except that the flower can't
-- call her: neither in it nor out of it. A world saved now opens with her there.
local function OnFused(wendy, abigail)
    if abigail._undo_transparency_task ~= nil then -- as when she is recalled
        abigail:UndoTransparency(true)
        abigail._undo_transparency_task:Cancel()
        abigail._undo_transparency_task = nil
    end
    WR_FX.StartFusion(wendy, abigail)
    abigail.sg:GoToState("idle")
    abigail.components.aura:Enable(false)
    abigail.components.combat:DropTarget()
    abigail:RemoveFromScene()
    abigail.entity:SetParent(wendy.entity)
    abigail.Transform:SetPosition(0, 0, 0)
    wendy.components.ghostlybond.summoned = false

    wendy.wr_safe_until = math.max(wendy.wr_safe_until or 0, GetTime() + WR.FUSION_SAFE_TIME)
    wendy.components.locomotor:SetExternalSpeedMultiplier(wendy, "wr_fusion", WR.FUSION_SPEED_MULT)
    wendy._wr_fused:set(true)
    OnFusedDirty(wendy)
    WR_Gesture(wendy, "fuse")
end

local function Burst(wendy, abigail, pos)
    WR_FX.FusionBurst(abigail, pos, WR.FUSION_BURST_RADIUS)
    WR_ForEachFoe(wendy, pos, WR.FUSION_BURST_RADIUS, wendy.components.wr_bond.lastmark, function(foe)
        local hauntable = foe.components.hauntable
        if hauntable ~= nil and hauntable.panicable and not foe:HasTag("epic") then
            hauntable:Panic(WR.FUSION_BURST_PANIC)
        end
        -- As Abigail's blow: whoever stays goes after her.
        foe.components.combat:GetAttacked(abigail, WR.FUSION_BURST_DAMAGE)
    end)
end

local function OnParted(wendy, abigail, burst)
    WR_FX.StopFusion(wendy)
    wendy.components.locomotor:RemoveExternalSpeedMultiplier(wendy, "wr_fusion")
    wendy._wr_fused:set(false)
    OnFusedDirty(wendy)

    local ghostlybond = wendy.components.ghostlybond
    if not abigail:IsValid() or ghostlybond.ghost ~= abigail or not abigail.inlimbo then
        return
    end
    local pos = wendy:GetPosition()
    abigail.entity:SetParent(nil)
    abigail.Transform:SetPosition(pos:Get())
    abigail:ReturnToScene()
    abigail.sg:GoToState("idle") -- she starts out appearing, and only leaving that state makes her count as summoned
    ghostlybond.summoned = true
    if abigail.components.health:IsDead() then
        ghostlybond:Recall(true)
    elseif wendy.components.health:IsDead() then
        ghostlybond:Recall() -- the game already tried, before she was out
    else
        abigail.components.aura:Enable(not abigail:HasTag("gestalt"))
        if burst then
            wendy.wr_safe_until = math.max(wendy.wr_safe_until or 0, GetTime() + WR.FUSION_SAFE_TIME)
            abigail.sg:GoToState("wr_howl")
            WR_Gesture(wendy, "part")
            Burst(wendy, abigail, pos)
        end
    end
end

-- Abigail's half of a blow Wendy has just landed.
local function Echo(wendy, abigail, target)
    local now = GetTime()
    if wendy.wr_last_echo ~= nil and now - wendy.wr_last_echo < WR.FUSION_ECHO_INTERVAL then -- one swing, many hits
        return
    end
    wendy.wr_last_echo = now
    WR_FX.FusionSwing(wendy, target)
    -- A blow that kills still reaches the others.
    WR_ForEachFoe(wendy, target:GetPosition(), WR.FUSION_ECHO_RADIUS, target, function(foe)
        local damage, spdamage = abigail.components.combat:CalcDamage(foe)
        -- In Wendy's name, but it isn't her blow. See superdrinks.lua.
        wendy:AddTag("attacktriggereddebuff")
        wendy.wr_shadow_blow = true
        foe.components.combat:GetAttacked(wendy, damage, nil, nil, spdamage)
        wendy.wr_shadow_blow = nil
        wendy:RemoveTag("attacktriggereddebuff")
        if foe:IsValid() then
            -- What her own blows set off: her curse, and her elixirs.
            abigail:PushEvent("onareaattackother", { target = foe })
            abigail:PushEvent("onhitother", { target = foe, damage = damage, damageresolved = damage, spdamage = spdamage, from_doattack = true })
        end
    end)
end

AddPrefabPostInit("wendy", function(inst)
    inst._wr_bond = G.net_byte(inst.GUID, "wendy._wr_bond", "wr_bonddirty")
    inst._wr_fused = G.net_bool(inst.GUID, "wendy._wr_fused", "wr_fuseddirty")

    if not G.TheWorld.ismastersim then
        inst:ListenForEvent("wr_fuseddirty", OnFusedDirty)
    end
    if not G.TheWorld.ismastersim or inst.components.ghostlybond == nil then
        return
    end

    local bond = inst:AddComponent("wr_bond")
    bond.tuning = WR
    bond.onfusedfn = OnFused
    bond.onpartedfn = OnParted
    bond.canpartfn = function(inst) return not IsBusy(inst) end

    inst:ListenForEvent("onhitother", function(inst, data)
        if data ~= nil and data.target ~= nil and not inst.wr_shadow_blow then -- see superdrinks.lua
            bond:OnWendyHit(data.target)
            if bond:IsFused() and data.from_doattack and data.target:IsValid() then
                Echo(inst, bond.fused, data.target)
            end
        end
    end)
    inst:ListenForEvent("attacked", function() bond:TouchCombat() end)
    inst:ListenForEvent("death", function() bond:Break() end)
    inst:ListenForEvent("ms_becameghost", function() bond:Break() end)

    local health = inst.components.health
    -- A separate timer, so it can't cut short or outlive the invincibility
    -- other states turn on and off.
    local _IsInvincible = health.IsInvincible
    health.IsInvincible = function(self, ...)
        return (inst.wr_safe_until ~= nil and GetTime() < inst.wr_safe_until) or _IsInvincible(self, ...)
    end
end)

--------------------------------------------------------------------------
-- The key: fuses with the bar full, and parts early once fused (server).

AddModRPCHandler(NS, "fusion", function(player)
    local bond = player.components.wr_bond
    if bond == nil or player.components.health:IsDead() or player:HasTag("playerghost")
        or (player.wr_last_fusion ~= nil and GetTime() - player.wr_last_fusion < WR.FUSION_KEY_INTERVAL) then
        return
    end
    player.wr_last_fusion = GetTime()

    if IsBusy(player) then
        SayReason(player, "BUSY")
    elseif bond:IsFused() then
        bond:Part(true)
    elseif GetAbigail(player) == nil then
        SayReason(player, "NOABIGAIL")
    elseif not bond:IsFull() then
        SayReason(player, "NOBOND")
    else
        bond:Fuse(GetAbigail(player))
        SayReason(player, "FUSED")
    end
end)

--------------------------------------------------------------------------
-- Key and HUD (client)

if not G.TheNet:IsDedicated() then
    local key = GetModConfigData("KEY_FUSION", true)
    if key and G[key] ~= nil then
        G.TheInput:AddKeyDownHandler(G[key], function()
            local player = G.ThePlayer
            if player == nil or player._wr_bond == nil or player.HUD == nil
                or player.HUD:HasInputFocus() or player:HasTag("playerghost") then
                return
            end
            SendModRPCToServer(GetModRPC(NS, "fusion"))
        end)
    end
end

AddClassPostConstruct("widgets/statusdisplays", function(self)
    local owner = self.owner
    if owner == nil or owner._wr_bond == nil then
        return
    end
    local Badge = require("widgets/badge")
    local badge = self:AddChild(Badge(nil, owner, { 226 / 255, 110 / 255, 150 / 255, 1 }, nil, nil, nil, true))
    badge:SetPosition(self.column5, 20, 0)
    -- Abigail's flower in place of the default icon.
    badge.circleframe:GetAnimState():Hide("icon")
    badge.circleframe:GetAnimState():HideSymbol("icon")
    local Image = require("widgets/image")
    local flower = badge.underNumber:AddChild(Image(G.GetInventoryItemAtlas("abigail_flower_level0.tex"), "abigail_flower_level0.tex"))
    flower:SetScale(.6)
    flower:SetClickable(false)
    self.wr_bondbadge = badge

    local shown = owner._wr_bond:value()
    local function Refresh()
        local value = owner._wr_bond:value()
        if shown < WR.BOND_MAX and value >= WR.BOND_MAX then -- ready
            badge:PulseGreen()
            G.TheFrontEnd:GetSound():PlaySound("dontstarve/characters/wendy/abigail/level_change/2", nil, .5)
        end
        shown = value
        badge:SetPercent(value / WR.BOND_MAX, WR.BOND_MAX)
    end
    badge.inst:ListenForEvent("wr_bonddirty", Refresh, owner)
    Refresh()

    local _SetGhostMode = self.SetGhostMode
    self.SetGhostMode = function(self, ghostmode, ...)
        _SetGhostMode(self, ghostmode, ...)
        if ghostmode then badge:Hide() else badge:Show() end
    end
    local _ShowStatusNumbers = self.ShowStatusNumbers
    self.ShowStatusNumbers = function(self, ...)
        _ShowStatusNumbers(self, ...)
        badge.num:Show()
    end
    local _HideStatusNumbers = self.HideStatusNumbers
    self.HideStatusNumbers = function(self, ...)
        _HideStatusNumbers(self, ...)
        badge.num:Hide()
    end
end)
