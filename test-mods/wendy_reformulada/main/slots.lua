-- Up to WR.MAX_ELIXIRS different elixirs at once, on Wendy and on Abigail,
-- the super ones included. One more takes the place of the oldest.
--
-- Vanilla knows two slots, "elixir_buff" and "super_elixir_buff", and asks
-- for the elixir in them by name. The others live in slots of our own, and
-- GetDebuff answers with the one the caller is interested in.
local G = GLOBAL
local SpawnPrefab = G.SpawnPrefab

local SLOTS =
{
    elixir_buff = { "elixir_buff", "elixir_buff_2", "elixir_buff_3" },
    super_elixir_buff = { "super_elixir_buff", "super_elixir_buff_2" },
}
local NAMES = { "attack", "retaliation", "shield", "speed", "slowregen", "fastregen", "shadow", "lunar", "revive" }

-- What vanilla looks for most of the time. WithElixirs() changes it.
local WANTED = { "ghostlyelixir_attack_buff", "ghostlyelixir_shadow_buff" }

local function Raw(inst, slot)
    local debuffable = inst.components.debuffable
    local debuff = debuffable ~= nil and debuffable.debuffs[slot] or nil
    return debuff ~= nil and debuff.inst or nil
end

local function Find(inst, slots, prefab)
    for _, slot in ipairs(slots) do
        local buff = Raw(inst, slot)
        if buff ~= nil and (prefab == nil or buff.prefab == prefab) then
            return buff, slot
        end
    end
end

-- The buff of one given elixir, if it is active.
function WR_GetElixir(inst, prefab)
    return Find(inst, SLOTS.elixir_buff, prefab) or Find(inst, SLOTS.super_elixir_buff, prefab) or nil
end
local GetElixir = WR_GetElixir

-- All of them, the oldest first: { slot =, buff = }
local function GetActive(inst)
    local active = {}
    for _, slots in pairs(SLOTS) do
        for _, slot in ipairs(slots) do
            local buff = Raw(inst, slot)
            if buff ~= nil then
                table.insert(active, { slot = slot, buff = buff })
            end
        end
    end
    table.sort(active, function(a, b)
        local x, y = a.buff.wr_order or math.huge, b.buff.wr_order or math.huge
        if x ~= y then
            return x < y
        end
        return a.slot < b.slot
    end)
    return active
end

-- Runs fn while GetDebuff looks for these elixirs first.
local function WithElixirs(inst, wanted, fn, ...)
    local old = inst.wr_wanted_elixirs
    inst.wr_wanted_elixirs = wanted
    fn(...)
    inst.wr_wanted_elixirs = old
end
WR_WithElixirs = WithElixirs

--------------------------------------------------------------------------
-- Icons: three around Abigail's badge, and three around Wendy's heart.

local function GetSymbols(inst)
    local symbols = {}
    for i, v in ipairs(GetActive(inst)) do
        symbols[i] = v.buff.prefab
    end
    return symbols[1] or 0, symbols[2] or 0, symbols[3] or 0
end

AddComponentPostInit("pethealthbar", function(self, inst)
    self.wr_symbol3 = G.net_hash(inst.GUID, "pethealthbar.wr_symbol3", "wr_petsymbol3dirty")
    inst:ListenForEvent("wr_petsymbol3dirty", function()
        inst:PushEvent("clientpethealthsymboldirty", {})
    end)

    local _SetSymbol, _SetSymbol2 = self.SetSymbol, self.SetSymbol2
    function self:WR_RefreshElixirs(pet)
        local first, second, third = GetSymbols(pet)
        _SetSymbol(self, first)
        _SetSymbol2(self, second)
        self.wr_symbol3:set(third)
    end
    for key, fn in pairs({ SetSymbol = _SetSymbol, SetSymbol2 = _SetSymbol2 }) do
        self[key] = function(self, ...)
            if self.ismastersim and self.pet ~= nil and self.pet:IsValid() and self.pet:HasTag("abigail") then
                self:WR_RefreshElixirs(self.pet)
            else
                fn(self, ...)
            end
        end
    end
end)

local function RefreshIcons(inst)
    if inst:HasTag("abigail") then
        local wendy = inst._playerlink
        if wendy ~= nil and wendy.components.pethealthbar ~= nil then
            wendy.components.pethealthbar:WR_RefreshElixirs(inst)
        end
    else
        local first, second, third = GetSymbols(inst)
        inst._buffsymbol:set(first)
        inst.wr_buffsymbol2:set(second)
        inst.wr_buffsymbol3:set(third)
    end
end

-- The art is one icon at the lower left; mirrored, it is at the lower right.
local function AddIcon(badge, mirrored, x, y)
    local icon = badge.underNumber:AddChild(G.require("widgets/uianim")())
    local anim = icon:GetAnimState()
    anim:SetBank("status_abigail")
    anim:SetBuild("status_abigail")
    anim:PlayAnimation("buff_none")
    anim:AnimateWhilePaused(false)
    icon:SetClickable(false)
    icon:SetScale(mirrored and -1 or 1, 1, 1)
    icon:SetPosition(x, y)
    icon.wr_symbol = 0
    return icon
end

local function ShowIcon(icon, symbol)
    local anim = icon:GetAnimState()
    if symbol == icon.wr_symbol then
        return
    elseif symbol == 0 then
        anim:PlayAnimation("buff_deactivate")
        anim:PushAnimation("buff_none", false)
    else
        anim:OverrideSymbol("buff_icon", "status_abigail", symbol)
        anim:PlayAnimation("buff_activate")
        anim:PushAnimation("buff_idle", false)
    end
    icon.wr_symbol = symbol
end

local MIDDLE_X, MIDDLE_Y = 26, -14 -- brings the lower left icon to the middle

AddClassPostConstruct("widgets/pethealthbadge", function(self)
    self.wr_icon3 = AddIcon(self, false, MIDDLE_X, MIDDLE_Y)
    local _SetValues = self.SetValues
    self.SetValues = function(self, ...)
        _SetValues(self, ...)
        local bar = self.owner ~= nil and self.owner.components.pethealthbar or nil
        ShowIcon(self.wr_icon3, bar ~= nil and bar.wr_symbol3 ~= nil and bar.wr_symbol3:value() or 0)
    end
end)

AddClassPostConstruct("widgets/healthbadge", function(self)
    if self.owner == nil or self.owner.wr_buffsymbol2 == nil then
        return
    end
    self.wr_icon2 = AddIcon(self, false, 0, 0)
    self.wr_icon3 = AddIcon(self, false, MIDDLE_X, MIDDLE_Y)
    local _UpdateBuff = self.UpdateBuff
    self.UpdateBuff = function(self, ...)
        _UpdateBuff(self, ...)
        ShowIcon(self.wr_icon2, self.owner.wr_buffsymbol2:value())
        ShowIcon(self.wr_icon3, self.owner.wr_buffsymbol3:value())
    end
end)

--------------------------------------------------------------------------

local function UseSlots(inst)
    local debuffable = inst.components.debuffable

    local _GetDebuff = debuffable.GetDebuff
    debuffable.GetDebuff = function(self, name, ...)
        local slots = SLOTS[name]
        if slots == nil then
            return _GetDebuff(self, name, ...)
        elseif inst.wr_wreath_off then
            return nil
        end
        for _, prefab in ipairs(inst.wr_wanted_elixirs or WANTED) do
            local buff = Find(inst, slots, prefab)
            if buff ~= nil then
                return buff
            end
        end
        return (Find(inst, slots))
    end

    for _, key in ipairs({ "ondebuffadded", "ondebuffremoved" }) do
        local _fn = debuffable[key]
        debuffable[key] = function(inst, name, ...)
            if _fn ~= nil then
                _fn(inst, name, ...)
            end
            if name:find("elixir_buff", 1, true) ~= nil then
                RefreshIcons(inst)
            end
        end
    end
end

-- Vanilla ends the elixir when the wreath comes off. What Wendy drank lasts
-- its whole time: while the wreath is being taken off, it finds no elixir.
AddPrefabPostInit("ghostflowerhat", function(inst)
    local equippable = inst.components.equippable
    if equippable == nil then
        return
    end
    local _onunequipfn = equippable.onunequipfn
    equippable:SetOnUnequip(function(inst, owner, ...)
        owner.wr_wreath_off = owner.components.wr_bond ~= nil or nil
        _onunequipfn(inst, owner, ...)
        owner.wr_wreath_off = nil
    end)
end)

AddPrefabPostInit("wendy", function(inst)
    for i = 2, 3 do
        inst["wr_buffsymbol"..i] = G.net_hash(inst.GUID, "wendy.wr_buffsymbol"..i, "wr_buffsymboldirty")
    end
    inst:ListenForEvent("wr_buffsymboldirty", function()
        if inst == G.ThePlayer then
            inst:PushEvent("clienthealthbuffdirty", inst._buffsymbol:value())
        end
    end)
    if not G.TheWorld.ismastersim then
        return
    end
    for i = 2, 3 do
        inst["wr_buffsymbol"..i]:set(0)
    end
    UseSlots(inst)
end)

AddPrefabPostInit("abigail", function(inst)
    if not G.TheWorld.ismastersim then
        return
    end
    UseSlots(inst)

    for _, key in ipairs({ "SetToGestalt", "SetToNormal" }) do
        local _fn = inst[key]
        inst[key] = function(...)
            WithElixirs(inst, { "ghostlyelixir_lunar_buff" }, _fn, ...)
        end
    end

    -- The sisturn's skill, which acts on one healing elixir.
    local _updatehealingbuffs = inst.updatehealingbuffs
    inst.updatehealingbuffs = function(...)
        for _, prefab in ipairs({ "ghostlyelixir_slowregen_buff", "ghostlyelixir_fastregen_buff" }) do
            if GetElixir(inst, prefab) ~= nil then
                WithElixirs(inst, { prefab }, _updatehealingbuffs, ...)
            end
        end
    end

    local _LinkToPlayer = inst.LinkToPlayer
    inst.LinkToPlayer = function(...)
        _LinkToPlayer(...)
        RefreshIcons(inst)
    end
end)

--------------------------------------------------------------------------
-- Applying one.

local function ApplyElixir(elixir, giver, target)
    if not target:DebuffsEnabled() or G.IsEntityDeadOrGhost(target) then
        return
    end
    if elixir.buff_prefab == "ghostlyelixir_revive_buff" and not target:HasTag("abigail") then -- on Wendy it is over at once and takes no place
        local buff = target:AddDebuff("wr_revive_elixir", elixir.buff_prefab) and Raw(target, "wr_revive_elixir") or nil
        if buff ~= nil then
            buff:buff_skill_modifier_fn(giver, target)
        end
        return buff
    end
    local slots = SLOTS[elixir:HasTag("super_elixir") and "super_elixir_buff" or "elixir_buff"]
    local active = GetActive(target)
    local _, slot = Find(target, slots, elixir.buff_prefab) -- another dose
    if slot == nil then
        while #active >= WR.MAX_ELIXIRS do
            target:RemoveDebuff(table.remove(active, 1).slot)
        end
        for _, v in ipairs(slots) do
            if Raw(target, v) == nil then
                slot = v
                break
            end
        end
    end

    local buff = slot ~= nil and target:AddDebuff(slot, elixir.buff_prefab) and Raw(target, slot) or nil
    if buff ~= nil then
        buff:buff_skill_modifier_fn(giver, target)
        local newest = 0
        for _, v in ipairs(GetActive(target)) do
            newest = math.max(newest, v.buff.wr_order or 0)
        end
        buff.wr_order = newest + 1
        RefreshIcons(target)
    end
    return buff
end

for _, name in ipairs(NAMES) do
    AddPrefabPostInit("ghostlyelixir_"..name, function(inst)
        if inst.components.ghostlyelixir == nil then
            return
        end
        local _apply = inst.components.ghostlyelixir.doapplyelixerfn
        inst.components.ghostlyelixir.doapplyelixerfn = function(elixir, giver, target)
            if target:HasTag("abigail") or target.components.wr_bond ~= nil then
                return ApplyElixir(elixir, giver, target)
            end
            return _apply(elixir, giver, target)
        end
    end)

    AddPrefabPostInit("ghostlyelixir_"..name.."_buff", function(inst)
        if inst.components.debuff == nil then -- client copy, about to remove itself
            return
        end
        local _OnSave, _OnLoad = inst.OnSave, inst.OnLoad
        inst.OnSave = function(inst, data, ...)
            data.wr_order = inst.wr_order
            return _OnSave ~= nil and _OnSave(inst, data, ...) or nil
        end
        inst.OnLoad = function(inst, data, ...)
            inst.wr_order = data ~= nil and data.wr_order or nil
            if _OnLoad ~= nil then
                _OnLoad(inst, data, ...)
            end
        end
    end)
end
