-- Abigail's look for a trip made while she rests in her flower. It has no
-- mind of its own: it plays one scene (WR_FX.AbigailDeath or AbigailRebirth) and
-- goes away.

local assets =
{
    -- The whole scene's animations, whatever else is loaded.
    Asset("ANIM", "anim/ghost_abigail_resurrect.zip"),
    Asset("ANIM", "anim/wendy_resurrect.zip"),
    Asset("ANIM", "anim/wendy_channel.zip"),
    Asset("ANIM", "anim/mole_build.zip"),
}

local function CopyLook(inst, abigail)
    local skin = abigail:GetSkinBuild()
    if skin ~= nil then
        inst.AnimState:SetSkin(skin, "ghost_abigail_build")
    end
end

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    inst.entity:AddNetwork()

    inst:AddTag("FX")
    inst:AddTag("NOCLICK")

    inst.AnimState:SetBank("ghost")
    inst.AnimState:SetBuild("ghost_abigail_build")
    inst.AnimState:SetBloomEffectHandle("shaders/anim_bloom_ghost.ksh")
    inst.AnimState:SetFinalOffset(1)

    inst.entity:SetPristine()
    if not TheWorld.ismastersim then
        return inst
    end

    inst.persists = false
    inst.CopyLook = CopyLook
    inst:ListenForEvent("animqueueover", inst.Remove)
    inst:DoTaskInTime(6, inst.Remove) -- animations stop while nobody is near

    return inst
end

return Prefab("wr_passage_abigail", fn, assets, { "abigail" })
