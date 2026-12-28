local assets =
{
    Asset("ANIM", "anim/roseglasses_minimap_indicator.zip"), -- the flowers on the map
}

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddLight()
    inst.entity:AddNetwork()

    inst.Light:SetColour(180 / 255, 195 / 255, 225 / 255)
    inst.Light:SetIntensity(.6)
    inst.Light:SetRadius(.8)
    inst.Light:SetFalloff(.7)
    inst.Light:Enable(true)

    inst:AddTag("FX")
    inst:AddTag("NOCLICK")

    inst.entity:SetPristine()

    inst.persists = false

    return inst
end

return Prefab("wr_passage_glow", fn, assets)
