-- Abigail's shape around Wendy while the two are one: a pale, larger ghost at
-- her back that strikes whenever she does. Drawn with Abigail's own animations.
-- main/effects.lua runs it from the server.

local assets =
{
    Asset("ANIM", "anim/player_ghost_withhat.zip"),
    Asset("ANIM", "anim/ghost_abigail_build.zip"),
    Asset("ANIM", "anim/ghost_abigail.zip"),
}

local SCALE = 1.25
local ALPHA = .55

local function CopyLook(inst, abigail)
    local skin = abigail:GetSkinBuild()
    if skin ~= nil then
        inst.AnimState:SetSkin(skin, "ghost_abigail_build")
    end
end

local function Swing(inst)
    inst.AnimState:PlayAnimation("attack_pre")
    inst.AnimState:PushAnimation("attack_loop", false)
    inst.AnimState:PushAnimation("idle", true)
end

local function fn()
    local inst = CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddLight()
    inst.entity:AddNetwork()

    inst:AddTag("FX")
    inst:AddTag("NOCLICK")
    inst:AddTag("NOBLOCK")

    inst.Transform:SetScale(SCALE, SCALE, SCALE)
    inst.AnimState:SetBank("ghost")
    inst.AnimState:SetBuild("ghost_abigail_build")
    inst.AnimState:OverrideSymbol("ghost_eyes", "ghost_abigail_build", "angry_ghost_eyes")
    inst.AnimState:PlayAnimation("appear")
    inst.AnimState:PushAnimation("idle", true)
    inst.AnimState:SetBloomEffectHandle("shaders/anim_bloom_ghost.ksh")
    inst.AnimState:SetMultColour(1, .75, .85, ALPHA)
    inst.AnimState:SetLightOverride(.3)
    inst.AnimState:SetFinalOffset(-1) -- behind Wendy

    inst.Light:SetColour(255 / 255, 150 / 255, 190 / 255)
    inst.Light:SetIntensity(.6)
    inst.Light:SetFalloff(.7)
    inst.Light:SetRadius(2.5)
    inst.Light:Enable(true)

    inst.entity:SetPristine()
    if not TheWorld.ismastersim then
        return inst
    end

    inst.persists = false
    inst.CopyLook = CopyLook
    inst.Swing = Swing
    return inst
end

return Prefab("wr_fusion", fn, assets, { "abigail" })
