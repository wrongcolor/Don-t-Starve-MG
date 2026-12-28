-- What Wendy's elixirs put on screen: the vengeful spirits, the shadow twin
-- and her private moon. Everything is drawn with the game's own animations.
-- main/drinks.lua and main/superdrinks.lua run them from the server.

-- An animation with a single, centered image, used to show any other image.
-- It must ask for the image's frame 0: most images have no other.
local function SetPicture(inst, build, symbol)
    inst.AnimState:SetBank("thulecite")
    inst.AnimState:SetBuild("thulecite")
    inst.AnimState:OverrideSymbol("thulecite01", build, symbol)
    inst.AnimState:PlayAnimation("anim")
end

local function MakeLocalFx()
    local inst = CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst:AddTag("FX")
    inst:AddTag("NOCLICK")
    inst:AddTag("NOBLOCK")
    inst.entity:SetCanSleep(false)
    inst.persists = false
    return inst
end

local function MakeFx()
    local inst = CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddNetwork()
    inst:AddTag("FX")
    inst:AddTag("NOCLICK")
    inst:AddTag("NOBLOCK")
    return inst
end

local function OwnerIsVisible(inst)
    local owner = inst.entity:GetParent()
    return owner == nil or owner.entity:IsVisible()
end

--------------------------------------------------------------------------
-- The spirits circling her. Each client draws its own, so they move smoothly.

local MAX_SPIRITS = 3
local ORBIT_RADIUS = 1.5
local ORBIT_SPEED = 1.6 -- radians per second

local spirit_assets =
{
    Asset("ANIM", "anim/ghost_kid.zip"),
}

local function MakeSpiritLook(inst)
    inst.AnimState:SetBank("ghost_kid")
    inst.AnimState:SetBuild("ghost_kid")
    inst.AnimState:PlayAnimation("idle", true)
    inst.AnimState:SetBloomEffectHandle("shaders/anim_bloom_ghost.ksh")
    inst.AnimState:SetLightOverride(.2)
    inst.AnimState:SetMultColour(1, .55, .7, .85)
end

local function UpdateOrbit(inst)
    local x, y, z = inst.Transform:GetWorldPosition()
    local visible = OwnerIsVisible(inst)
    for i, spirit in ipairs(inst.spirits) do
        if visible and i <= inst.count:value() then
            local angle = GetTime() * ORBIT_SPEED + i * TWOPI / MAX_SPIRITS
            spirit.Transform:SetPosition(x + math.cos(angle) * ORBIT_RADIUS, y + .3, z + math.sin(angle) * ORBIT_RADIUS)
            spirit:Show()
        else
            spirit:Hide()
        end
    end
end

local function RemoveSpirits(inst)
    for _, spirit in ipairs(inst.spirits) do
        spirit:Remove()
    end
end

local function spirits_fn()
    local inst = MakeFx()
    inst.count = net_tinybyte(inst.GUID, "wr_spirits.count")

    if not TheNet:IsDedicated() then
        inst.spirits = {}
        for i = 1, MAX_SPIRITS do
            local spirit = MakeLocalFx()
            MakeSpiritLook(spirit)
            spirit.Transform:SetScale(.75, .75, .75)
            spirit.AnimState:SetTime(math.random() * 2)
            spirit:Hide()
            inst.spirits[i] = spirit
        end
        inst:DoPeriodicTask(0, UpdateOrbit)
        inst:ListenForEvent("onremove", RemoveSpirits)
    end

    inst.entity:SetPristine()
    inst.persists = false
    return inst
end

--------------------------------------------------------------------------
-- One of them, going after somebody.

local CHASE_SPEED = 14
local CHASE_TIME = 5

local function Dissipate(inst)
    if inst.chase ~= nil then
        inst.chase:Cancel()
        inst.chase = nil
        inst.Physics:Stop()
        inst.AnimState:PlayAnimation("dissipate")
        inst:DoTaskInTime(1, inst.Remove)
    end
end

-- onhit(target) is called once, if it gets there.
local function Chase(inst, target, onhit)
    local deadline = GetTime() + CHASE_TIME
    inst.chase = inst:DoPeriodicTask(FRAMES, function()
        if not target:IsValid() or target:IsInLimbo() or GetTime() > deadline
            or target.components.health == nil or target.components.health:IsDead() then
            Dissipate(inst)
        elseif inst:IsNear(target, target:GetPhysicsRadius(0) + .7) then
            Dissipate(inst)
            onhit(target)
        else
            inst:ForceFacePoint(target.Transform:GetWorldPosition())
            inst.Physics:SetMotorVel(CHASE_SPEED, 0, 0)
        end
    end, 0)
end

local function spirit_fn()
    local inst = MakeFx()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    MakeProjectilePhysics(inst, 1, .25)
    inst.Physics:SetCollisionMask(COLLISION.GROUND)
    MakeSpiritLook(inst)

    inst.entity:SetPristine()
    if not TheWorld.ismastersim then
        return inst
    end

    inst.persists = false
    inst.entity:SetCanSleep(false)
    inst.Chase = Chase
    return inst
end

--------------------------------------------------------------------------
-- The shadow twin: repeats one swing, then fades.

local twin_assets =
{
    Asset("ANIM", "anim/wendy.zip"),
    Asset("ANIM", "anim/player_attacks.zip"),
}

local TWIN_ALPHA = .75

local function Fade(inst)
    inst.alpha = inst.alpha - .15
    if inst.alpha <= 0 then
        inst:Remove()
    else
        inst.AnimState:SetMultColour(0, 0, 0, inst.alpha)
    end
end

-- Holding what Wendy holds.
local function CopyWeapon(inst, wendy)
    local build, symbol
    if wendy.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS) ~= nil then
        build, symbol = wendy.AnimState:GetSymbolOverride("swap_object")
    end
    if build ~= nil and symbol ~= nil then
        inst.AnimState:OverrideSymbol("swap_object", build, symbol)
        inst.AnimState:Show("ARM_carry")
        inst.AnimState:Hide("ARM_normal")
    end
end

local function twin_fn()
    local inst = MakeFx()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()

    inst.Transform:SetFourFaced()
    inst.AnimState:SetBank("wilson")
    inst.AnimState:SetBuild("wendy")
    inst.AnimState:PlayAnimation("atk_pre")
    inst.AnimState:PushAnimation("atk", false)
    inst.AnimState:Hide("ARM_carry")
    inst.AnimState:Hide("HAT")
    inst.AnimState:Hide("HAIR_HAT")
    inst.AnimState:SetMultColour(0, 0, 0, TWIN_ALPHA)
    inst.AnimState:UsePointFiltering(true)

    inst.entity:SetPristine()
    if not TheWorld.ismastersim then
        return inst
    end

    inst.persists = false
    inst.alpha = TWIN_ALPHA
    inst.CopyWeapon = CopyWeapon
    inst:DoPeriodicTask(2 * FRAMES, Fade, 18 * FRAMES)
    return inst
end

--------------------------------------------------------------------------
-- The moon over her head. Its phase is how close it is to falling.

local moon_assets =
{
    Asset("ANIM", "anim/thulecite.zip"),
    Asset("ANIM", "anim/moon_phases.zip"),
    Asset("ANIM", "anim/moonbase_fx.zip"),
}

local PHASES = { [0] = "moon_new", "moon_quarter_wax", "moon_half_wax", "moon_three_quarter_wax", "moon_full" }
local MOON_HEIGHT = 3.6
local MOON_SCALE = 1.4

local function OnPhaseDirty(inst)
    inst.moon.AnimState:OverrideSymbol("thulecite01", "moon_phases", PHASES[inst.phase:value()] or PHASES[0])
end

local function UpdateMoon(inst)
    if OwnerIsVisible(inst) then
        local x, y, z = inst.Transform:GetWorldPosition()
        inst.moon.Transform:SetPosition(x, y + MOON_HEIGHT + math.sin(GetTime() * 2) * .1, z)
        inst.moon:Show()
    else
        inst.moon:Hide()
    end
end

local function MakeMoonPicture()
    local moon = MakeLocalFx()
    SetPicture(moon, "moon_phases", PHASES[0])
    moon.AnimState:SetBloomEffectHandle("shaders/anim.ksh")
    moon.AnimState:SetLightOverride(1)
    moon.AnimState:SetFinalOffset(3)
    moon.Transform:SetScale(MOON_SCALE, MOON_SCALE, MOON_SCALE)
    return moon
end

-- Server.
local function SetPhase(inst, phase)
    inst.phase:set(phase)
    inst.Light:SetRadius(1.5 + phase)
    if inst.moon ~= nil then
        OnPhaseDirty(inst)
    end
end

local function moon_fn()
    local inst = MakeFx()
    inst.entity:AddLight()
    inst.Light:SetColour(170 / 255, 200 / 255, 1)
    inst.Light:SetIntensity(.7)
    inst.Light:SetFalloff(.7)
    inst.Light:SetRadius(1.5)
    inst.Light:Enable(true)

    inst.phase = net_tinybyte(inst.GUID, "wr_moon.phase", "phasedirty")

    if not TheNet:IsDedicated() then
        inst.moon = MakeMoonPicture()
        inst:ListenForEvent("phasedirty", OnPhaseDirty)
        inst:DoPeriodicTask(0, UpdateMoon)
        inst:ListenForEvent("onremove", function() inst.moon:Remove() end)
    end

    inst.entity:SetPristine()
    inst.persists = false
    inst.SetPhase = SetPhase
    return inst
end

--------------------------------------------------------------------------
-- The full moon falling on somebody, then the circle of moonlight it leaves.

local FALL_TIME = .4
local FALL_HEIGHT = 9
local RING_SIZE = 1.98 -- how wide the ring's image is, in world units

local function UpdateFall(inst)
    local progress = inst:GetTimeAlive() / FALL_TIME
    if progress >= 1 then
        inst.moon:Remove()
        inst.falltask:Cancel()
    else
        local x, y, z = inst.Transform:GetWorldPosition()
        inst.moon.Transform:SetPosition(x, FALL_HEIGHT * (1 - progress * progress), z)
    end
end

local function UpdateCircle(inst)
    local time = inst:GetTimeAlive() - FALL_TIME
    local strength = math.clamp(time / .25, 0, 1) * (inst.ending:value() and 0 or 1)
    inst.strength = inst.strength + math.clamp(strength - inst.strength, -.1, .15)
    local pulse = inst.strength * (.8 + .2 * math.sin(time * 3))
    inst.ring.AnimState:SetMultColour(pulse * .75, pulse * .9, pulse, pulse)
    inst.beam.AnimState:SetMultColour(pulse * .4, pulse * .5, pulse * .6, pulse * .5)
end

local function RemoveLocals(inst)
    for _, name in ipairs({ "moon", "ring", "beam" }) do
        if inst[name]:IsValid() then
            inst[name]:Remove()
        end
    end
end

-- Server. onland() is called when it touches the ground.
local function Fall(inst, radius, onland)
    inst.radius:set(radius)
    inst:DoTaskInTime(FALL_TIME, function()
        inst.Light:Enable(true)
        inst.SoundEmitter:PlaySound("dontstarve/common/together/moonbase/beam_stop")
        onland()
    end)
end

local function Finish(inst)
    inst.ending:set(true)
    inst:DoTaskInTime(.6, inst.Remove)
end

local function moonfall_fn()
    local inst = MakeFx()
    inst.entity:AddSoundEmitter()
    inst.entity:AddLight()
    inst.Light:SetColour(170 / 255, 200 / 255, 1)
    inst.Light:SetIntensity(.8)
    inst.Light:SetFalloff(.6)
    inst.Light:SetRadius(5)
    inst.Light:Enable(false)

    inst.radius = net_float(inst.GUID, "wr_moonfall.radius", "radiusdirty")
    inst.ending = net_bool(inst.GUID, "wr_moonfall.ending")

    if not TheNet:IsDedicated() then
        inst.strength = 0
        inst.moon = MakeMoonPicture()
        inst.moon.AnimState:OverrideSymbol("thulecite01", "moon_phases", "moon_full")
        inst.moon.Transform:SetPosition(0, 100, 0) -- until the first update

        inst.ring = MakeLocalFx()
        SetPicture(inst.ring, "moonbase_fx", "lunar_ring")
        inst.ring.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround)
        inst.ring.AnimState:SetLayer(LAYER_BACKGROUND)
        inst.ring.AnimState:SetSortOrder(3)
        inst.beam = MakeLocalFx()
        SetPicture(inst.beam, "moonbase_fx", "lunar_spotlight")
        for _, name in ipairs({ "ring", "beam" }) do
            inst[name].AnimState:SetBloomEffectHandle("shaders/anim.ksh")
            inst[name].AnimState:SetLightOverride(1)
            inst[name].AnimState:SetMultColour(0, 0, 0, 0)
            inst[name].entity:SetParent(inst.entity)
        end

        local function Resize()
            local scale = 2 * inst.radius:value() / RING_SIZE
            inst.ring.AnimState:SetScale(scale, scale)
            inst.beam.AnimState:SetScale(scale * .7, scale * .5)
        end
        inst:ListenForEvent("radiusdirty", Resize)
        inst.falltask = inst:DoPeriodicTask(0, UpdateFall)
        inst:DoPeriodicTask(0, UpdateCircle)
        inst:ListenForEvent("onremove", RemoveLocals)
    end

    inst.entity:SetPristine()
    if not TheWorld.ismastersim then
        return inst
    end

    inst.persists = false
    inst.Fall = Fall
    inst.Finish = Finish
    return inst
end

--------------------------------------------------------------------------
-- A ring opening on the ground: the burst of Abigail's elixir of light.

local BURST_TIME = .35

local function UpdateBurst(inst)
    local progress = math.min(1, inst:GetTimeAlive() / BURST_TIME)
    local scale = 2 * inst.radius:value() / RING_SIZE * (.2 + .8 * progress)
    local strength = 1 - progress * progress
    inst.ring.AnimState:SetScale(scale, scale)
    inst.ring.AnimState:SetMultColour(strength * .75, strength * .9, strength, strength)
end

local function burst_fn()
    local inst = MakeFx()
    inst.radius = net_float(inst.GUID, "wr_burst.radius")

    if not TheNet:IsDedicated() then
        inst.ring = MakeLocalFx()
        SetPicture(inst.ring, "moonbase_fx", "lunar_ring")
        inst.ring.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround)
        inst.ring.AnimState:SetLayer(LAYER_BACKGROUND)
        inst.ring.AnimState:SetSortOrder(3)
        inst.ring.AnimState:SetBloomEffectHandle("shaders/anim.ksh")
        inst.ring.AnimState:SetLightOverride(1)
        inst.ring.AnimState:SetMultColour(0, 0, 0, 0)
        inst.ring.entity:SetParent(inst.entity)
        inst:DoPeriodicTask(0, UpdateBurst)
        inst:ListenForEvent("onremove", function()
            if inst.ring:IsValid() then
                inst.ring:Remove()
            end
        end)
    end

    inst.entity:SetPristine()
    inst.persists = false
    if TheWorld.ismastersim then
        inst:DoTaskInTime(1, inst.Remove)
    end
    return inst
end

return Prefab("wr_spirits", spirits_fn, spirit_assets),
    Prefab("wr_spirit", spirit_fn, spirit_assets),
    Prefab("wr_twin", twin_fn, twin_assets),
    Prefab("wr_moon", moon_fn, moon_assets),
    Prefab("wr_moonfall", moonfall_fn, moon_assets),
    Prefab("wr_burst", burst_fn, moon_assets)
