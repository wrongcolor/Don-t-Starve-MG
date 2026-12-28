-- The bond bar and the three strikes it pays for.
local G = GLOBAL
local STRINGS = G.STRINGS
local FRAMES = G.FRAMES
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

local function SetHaste(abigail, on)
    abigail.wr_haste = on or nil
    local mult = on and 1 / WR.MOURNING_ATTACK_SPEED or 1

    -- The aura is her attack; the lunar form uses the combat cooldown instead.
    local aura = abigail.components.aura
    aura.tickperiod = abigail.wr_aura_period * mult
    if aura.task ~= nil then
        aura.task:Cancel()
        aura.task = abigail:DoPeriodicTask(aura.tickperiod, function() aura:OnTick() end)
    end
    abigail.components.combat:SetAttackPeriod(abigail.wr_attack_period * mult)
end

AddPrefabPostInit("abigail", function(inst)
    if not G.TheWorld.ismastersim then
        return
    end

    inst.wr_aura_period = inst.components.aura.tickperiod
    inst.wr_attack_period = inst.components.combat.min_attack_period

    -- Changing form resets her attack period.
    for _, name in ipairs({ "SetToGestalt", "SetToNormal" }) do
        local _fn = inst[name]
        inst[name] = function(inst, ...)
            _fn(inst, ...)
            inst.wr_attack_period = inst.components.combat.min_attack_period
            if inst.wr_haste then
                SetHaste(inst, true)
            end
        end
    end

    local function GetBond()
        return inst._playerlink ~= nil and inst._playerlink.components.wr_bond or nil
    end

    inst:ListenForEvent("onhitother", function(inst, data)
        local bond = GetBond()
        if bond ~= nil and data ~= nil and data.target ~= nil then
            local elixir = inst:GetDebuff("elixir_buff")
            local nostrum = elixir ~= nil and elixir.prefab == "ghostlyelixir_attack_buff"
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

-- Shared Mourning: Abigail takes part of what a hit would do to Wendy, after
-- armor. Hunger, cold, crafting costs and the like stay Wendy's own.
local function ShareDamage(inst, amount, overtime, cause, afflicter, ignore_absorb)
    if amount >= 0 or overtime or ignore_absorb
        or not (afflicter ~= nil or cause == "NIL" or cause == "DARKNESS") -- the last two are Charlie
        or not inst.components.wr_bond:IsMourning() then
        return amount
    end
    local abigail = GetAbigail(inst)
    if abigail == nil then
        return amount
    end
    local health = abigail.components.health
    local room = math.max(0, health.currenthealth - health.maxhealth * WR.MOURNING_MIN_HEALTH)
    local share = math.min(-amount * WR.MOURNING_SHARE, room)
    if share > 0 then
        health:DoDelta(-share, nil, cause, nil, afflicter)
    end
    return amount + share
end

AddPrefabPostInit("wendy", function(inst)
    inst._wr_bond = G.net_byte(inst.GUID, "wendy._wr_bond", "wr_bonddirty")

    if not G.TheWorld.ismastersim or inst.components.ghostlybond == nil then
        return
    end

    local bond = inst:AddComponent("wr_bond")
    bond.tuning = WR
    bond.onmourningfn = function(inst, active)
        local ghost = inst.components.ghostlybond.ghost
        if ghost ~= nil and ghost:IsValid() then
            SetHaste(ghost, active)
        end
        if active then
            WR_FX.StartMourning(inst, ghost)
        else
            WR_FX.StopMourning(inst)
        end
    end

    inst:ListenForEvent("onhitother", function(inst, data)
        if data ~= nil and data.target ~= nil and not inst.wr_shadow_blow then -- see superdrinks.lua
            bond:OnWendyHit(data.target)
            if inst.wr_twin_until ~= nil then -- that was the doubled hit
                if GetTime() < inst.wr_twin_until then
                    WR_FX.TwinHit(data.target)
                end
                inst.wr_twin_until = nil
            end
        end
    end)
    inst:ListenForEvent("attacked", function() bond:TouchCombat() end)
    inst:ListenForEvent("death", function() bond:Break() end)
    inst:ListenForEvent("ms_becameghost", function() bond:Break() end)
    -- Putting her back in the flower ends the mourning.
    inst:ListenForEvent("ghostlybond_recallcomplete", function() bond:StopMourning() end)

    -- Twin Strike's doubled hit, planar damage included.
    local combat = inst.components.combat
    for _, key in ipairs({ "customdamagemultfn", "customspdamagemultfn" }) do
        local _fn = combat[key]
        combat[key] = function(inst, ...)
            local mult = _fn ~= nil and _fn(inst, ...) or 1
            return inst.wr_twin_until ~= nil and GetTime() < inst.wr_twin_until
                and mult * WR.TWIN_DAMAGE_MULT or mult
        end
    end

    local health = inst.components.health
    local _deltamodifierfn = health.deltamodifierfn
    health.deltamodifierfn = function(inst, amount, overtime, cause, ignore_invincible, afflicter, ignore_absorb, ...)
        if _deltamodifierfn ~= nil then
            amount = _deltamodifierfn(inst, amount, overtime, cause, ignore_invincible, afflicter, ignore_absorb, ...)
        end
        return ShareDamage(inst, amount, overtime, cause, afflicter, ignore_absorb)
    end

    -- A separate timer, so it can't cut short or outlive the invincibility
    -- other states turn on and off.
    local _IsInvincible = health.IsInvincible
    health.IsInvincible = function(self, ...)
        return (inst.wr_swap_until ~= nil and GetTime() < inst.wr_swap_until) or _IsInvincible(self, ...)
    end
end)

--------------------------------------------------------------------------
-- The strikes (server). Each returns why it can't be used, or nil once done.

local function IsTwinTarget(wendy, abigail, target)
    return type(target) == "table" and target.IsValid ~= nil and target:IsValid()
        and target ~= abigail and target ~= wendy
        and target.components.combat ~= nil
        and target.components.health ~= nil and not target.components.health:IsDead()
        and target:IsNear(wendy, WR.TWIN_RANGE)
        and not target:HasTag("companion") and not target:HasTag("wall")
        and wendy.components.combat:CanTarget(target)
        and not wendy.components.combat:IsAlly(target)
        and abigail.components.combat:CanTarget(target)
        and abigail:auratest(target, true)
end

local STRIKES = {}

STRIKES.twin = {
    cost = WR.TWIN_COST,
    fn = function(wendy, abigail, aimed)
        -- What the mouse is on, else whatever they are already fighting.
        local target
        for _, candidate in ipairs({
            aimed or false,
            wendy.components.combat.target or false,
            wendy.components.wr_bond.lastmark or false,
            abigail.components.combat.target or false,
        }) do
            if IsTwinTarget(wendy, abigail, candidate) then
                target = candidate
                break
            end
        end
        if target == nil then
            return "NOTARGET"
        end

        -- Same as the vanilla attack command, without its cooldown.
        local timer = abigail.components.timer
        abigail.components.combat:SetTarget(target)
        timer:StopTimer("block_retargets")
        timer:StartTimer("block_retargets", G.TUNING.WENDYSKILL_COMMAND_COOLDOWN)
        abigail.components.aura:Enable(false)
        abigail.sg:GoToState(abigail:HasTag("gestalt") and "gestalt_attack" or "abigail_attack_start", target:GetPosition())

        wendy.wr_twin_until = GetTime() + WR.TWIN_WINDOW
        WR_FX.Twin(wendy, abigail)
    end,
}

STRIKES.swap = {
    cost = WR.SWAP_COST,
    fn = function(wendy, abigail)
        if wendy.is_teleporting or not wendy.entity:IsVisible()
            or wendy.sg:HasStateTag("nointerrupt") or wendy.sg:HasStateTag("jumping")
            or wendy.sg:HasStateTag("drowning") or wendy.sg:HasStateTag("falling") then
            return "BUSY"
        end
        local wendy_pos, abigail_pos = wendy:GetPosition(), abigail:GetPosition()
        if not G.TheWorld.Map:IsPassableAtPoint(abigail_pos:Get()) then
            return "NOGROUND"
        end

        wendy.wr_swap_until = GetTime() + WR.SWAP_INVINCIBLE_TIME
        wendy.sg:GoToState("wr_soul_swap")
        wendy.Physics:Teleport(abigail_pos.x, 0, abigail_pos.z)
        abigail.Physics:Teleport(wendy_pos.x, 0, wendy_pos.z)
        if G.distsq(wendy_pos.x, wendy_pos.z, abigail_pos.x, abigail_pos.z) > 15 * 15 then
            wendy:SnapCamera()
        end
        WR_FX.Swap(wendy, abigail)
    end,
}

STRIKES.mourning = {
    cost = WR.MOURNING_COST,
    fn = function(wendy)
        wendy.components.wr_bond:StartMourning(WR.MOURNING_TIME)
        SayReason(wendy, "MOURNING")
    end,
}

AddModRPCHandler(NS, "strike", function(player, name, target)
    local bond = player.components.wr_bond
    local strike = type(name) == "string" and STRIKES[name] or nil
    if bond == nil or strike == nil
        or player.components.health:IsDead() or player:HasTag("playerghost")
        or (player.wr_last_strike ~= nil and GetTime() - player.wr_last_strike < WR.STRIKE_MIN_INTERVAL) then
        return
    end
    player.wr_last_strike = GetTime()

    local abigail = GetAbigail(player)
    local reason = abigail == nil and "NOABIGAIL"
        or bond:Get() < strike.cost and "NOBOND"
        or strike.fn(player, abigail, target)
    if reason ~= nil then
        SayReason(player, reason)
    else
        bond:Set(bond:Get() - strike.cost)
        bond:TouchCombat()
    end
end)

-- A short pause, so the client's movement prediction accepts the new place.
AddStategraphState("wilson", G.State{
    name = "wr_soul_swap",
    tags = { "busy", "nopredict", "nomorph" },

    onenter = function(inst)
        inst.components.locomotor:Stop()
        inst:ClearBufferedAction()
        inst.AnimState:PlayAnimation(inst.components.inventory:IsHeavyLifting() and not inst.components.rider:IsRiding() and "heavy_idle" or "idle_loop", true)
        inst.sg:SetTimeout(6 * FRAMES)
    end,

    ontimeout = function(inst)
        inst.sg:GoToState("idle", true)
    end,
})

--------------------------------------------------------------------------
-- Keys and HUD (client)

if not G.TheNet:IsDedicated() then
    for name, option in pairs({ twin = "KEY_TWIN", swap = "KEY_SWAP", mourning = "KEY_MOURNING" }) do
        local key = GetModConfigData(option, true)
        if key and G[key] ~= nil then
            G.TheInput:AddKeyDownHandler(G[key], function()
                local player = G.ThePlayer
                if player == nil or player._wr_bond == nil or player.HUD == nil
                    or player.HUD:HasInputFocus() or player:HasTag("playerghost") then
                    return
                end
                SendModRPCToServer(GetModRPC(NS, "strike"), name,
                    name == "twin" and G.TheInput:GetWorldEntityUnderMouse() or nil)
            end)
        end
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
        for _, cost in ipairs({ WR.TWIN_COST, WR.SWAP_COST, WR.MOURNING_COST }) do
            if shown < cost and value >= cost then -- another strike is ready
                badge:PulseGreen()
                G.TheFrontEnd:GetSound():PlaySound("dontstarve/characters/wendy/abigail/level_change/"..(cost == WR.BOND_MAX and "2" or "1"), nil, .5)
                break
            end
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
