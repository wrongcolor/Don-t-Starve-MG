-- Abigail's look for a trip made while she rests in her flower. It has no
-- mind of its own: it plays one scene and goes away.
local function PlayDeath(inst)
    inst.AnimState:PlayAnimation("dissipate")
    inst.SoundEmitter:PlaySound("dontstarve/ghost/ghost_girl_howl")
end

local function PlayRebirth(inst)
    inst.AnimState:PlayAnimation("appear")
    inst.AnimState:PushAnimation("idle", false)
    inst.AnimState:PushAnimation("dissipate", false)
    inst.SoundEmitter:PlaySound("dontstarve/characters/wendy/abigail/howl")
end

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
    inst.PlayDeath = PlayDeath
    inst.PlayRebirth = PlayRebirth
    inst:ListenForEvent("animqueueover", inst.Remove)
    inst:DoTaskInTime(6, inst.Remove) -- animations stop while nobody is near

    return inst
end

return Prefab("wr_passage_abigail", fn, nil, { "abigail" })
