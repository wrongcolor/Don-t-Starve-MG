-- A gravestone ghost that was given a petal and now follows Wendy, with
-- Abigail's own health and damage, and none of her elixirs, skills or shield.
local brain = require("brains/wr_ghostfriendbrain")

local assets =
{
    Asset("ANIM", "anim/ghost_build.zip"),
}

local function UpdateDamage(inst)
    inst.components.combat.defaultdamage = TUNING.ABIGAIL_DAMAGE[TheWorld.state.phase] or TUNING.ABIGAIL_DAMAGE.day
end

local function UpdateHealth(inst, wendy, percent)
    local health = inst.components.health
    if health:IsDead() then
        return
    end
    percent = percent or health:GetPercent()
    local bond = wendy.components.ghostlybond
    health:SetMaxHealth(TUNING["ABIGAIL_HEALTH_LEVEL"..tostring(bond ~= nil and bond.bondlevel or 1)] or TUNING.ABIGAIL_HEALTH_LEVEL1)
    health:SetPercent(percent)
end

local function FollowWendy(inst, wendy, percent)
    inst.components.follower:SetLeader(wendy)
    UpdateHealth(inst, wendy, percent)
    inst:ListenForEvent("ghostlybond_level_change", function() UpdateHealth(inst, wendy) end, wendy)
end

local function IsOurs(inst, wendy, other)
    return other == inst or other == wendy
        or (other.components.follower ~= nil and other.components.follower:GetLeader() == wendy)
end

-- Whoever fights Wendy or those who follow her, and whatever she attacks.
-- Idle monsters are left alone, so walking past a den doesn't start a fight.
local function IsFoe(inst, target)
    local wendy = inst.components.follower:GetLeader()
    local combat = target.components.combat
    if wendy == nil or combat == nil or IsOurs(inst, wendy, target) or target:HasAnyTag("wall", "companion", "noauradamage") then
        return false
    end
    if not TheNet:GetPVPEnabled() then
        local leader = target.components.follower ~= nil and target.components.follower:GetLeader() or nil
        if target.isplayer or (leader ~= nil and leader.isplayer) then
            return false
        end
    end
    return wendy.components.combat:TargetIs(target)
        or inst.components.combat:TargetIs(target)
        or (combat.target ~= nil and IsOurs(inst, wendy, combat.target))
end

local function KeepTarget(inst, target)
    local wendy = inst.components.follower:GetLeader()
    return wendy ~= nil and target:IsNear(wendy, 20)
end

local function OnAttacked(inst, data)
    if data ~= nil and data.attacker ~= nil and not data.attacker:HasTag("noauradamage") then
        inst.components.combat:SuggestTarget(data.attacker)
    end
end

local function OnDeath(inst)
    inst.components.aura:Enable(false)
end

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    inst.entity:AddLight()
    inst.entity:AddNetwork()

    MakeGhostPhysics(inst, .5, .5)

    inst.AnimState:SetBloomEffectHandle("shaders/anim_bloom_ghost.ksh")
    inst.AnimState:SetLightOverride(TUNING.GHOST_LIGHT_OVERRIDE)
    inst.AnimState:SetBank("ghost")
    inst.AnimState:SetBuild("ghost_build")
    inst.AnimState:PlayAnimation("idle", true)
    inst.AnimState:OverrideSymbol("ghost_eyes", "ghost_build", "ghost_eyes_happy")

    inst.Light:SetIntensity(.6)
    inst.Light:SetRadius(.5)
    inst.Light:SetFalloff(.6)
    inst.Light:Enable(true)
    inst.Light:SetColour(180/255, 195/255, 225/255)

    inst:AddTag("flying")
    inst:AddTag("ghost")
    inst:AddTag("companion")
    inst:AddTag("noauradamage")
    inst:AddTag("NOBLOCK")
    inst:AddTag("notraptrigger")

    inst.entity:SetPristine()
    if not TheWorld.ismastersim then
        return inst
    end

    inst.IsFoe = IsFoe
    inst.FollowWendy = FollowWendy

    local aura = inst:AddComponent("aura") -- as Abigail's
    aura.radius = 4
    aura.tickperiod = 1
    aura.auratestfn = IsFoe

    local combat = inst:AddComponent("combat")
    combat.playerdamagepercent = TUNING.ABIGAIL_DMG_PLAYER_PERCENT
    combat:SetKeepTargetFunction(KeepTarget)

    local follower = inst:AddComponent("follower")
    follower:KeepLeaderOnAttacked()
    follower.keepdeadleader = true
    follower.keepleaderduringminigame = true

    local health = inst:AddComponent("health")
    health:SetMaxHealth(TUNING.ABIGAIL_HEALTH_LEVEL1)
    health:StartRegen(1, 1) -- as Abigail's

    local inspectable = inst:AddComponent("inspectable")
    inspectable:SetNameOverride("ghost")

    local locomotor = inst:AddComponent("locomotor")
    locomotor.walkspeed = 3.5
    locomotor.runspeed = 7 -- Wendy runs at 6
    locomotor.directdrive = true
    locomotor.pathcaps = { allowocean = true, ignorecreep = true }
    locomotor:SetTriggersCreep(false)

    inst:AddComponent("knownlocations")
    inst:AddComponent("timer")

    inst:SetBrain(brain)
    inst:SetStateGraph("SGghost")
    inst.components.aura:Enable(true)

    inst:WatchWorldState("phase", UpdateDamage)
    UpdateDamage(inst)

    inst:ListenForEvent("attacked", OnAttacked)
    inst:ListenForEvent("death", OnDeath)

    inst.persists = false -- see components/wr_ghostfriends.lua

    return inst
end

return Prefab("wr_ghostfriend", fn, assets)
