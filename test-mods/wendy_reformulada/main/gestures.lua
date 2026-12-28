-- What the sisters do when a bond strike is used. All of it is Wendy's and
-- Abigail's own vanilla animation, cut short: a strike is used mid-fight, so
-- she can walk or attack again after the first few frames.
local G = GLOBAL
local FRAMES = G.FRAMES
local SpawnPrefab = G.SpawnPrefab

-- frame: where the first animation starts. busy: frames until she can act.
local GESTURES =
{
    -- Whispers to the flower: Abigail, go.
    twin = { anims = { "wendy_commune_pre", "wendy_commune_pst" }, busy = 10, whisper = true },
    -- The flower bursts and she opens her arms, already in the other place.
    swap = { anims = { "wendy_recall_pst" }, frame = 4, busy = 6, fx = "abigailunsummonfx", sound = "dontstarve/characters/wendy/recall" },
    -- Throws the flower up with both hands.
    mourning = { anims = { "wendy_channel_pst" }, frame = 12, busy = 14, fx = "abigailsummonfx", sound = "dontstarve/characters/wendy/summon" },
}

-- The flower she carries, or the plain one.
local function ShowFlower(inst, anim)
    local flower = inst.components.inventory:FindItem(function(item) return item:HasTag("abigail_flower") end)
    local skin = flower ~= nil and flower:GetSkinBuild() or nil
    if skin ~= nil then
        anim:OverrideItemSkinSymbol("flower", skin, "flower", flower.GUID, flower.AnimState:GetBuild())
    else
        anim:OverrideSymbol("flower", "abigail_flower_rework", "flower")
    end
end

AddStategraphState("wilson", G.State{
    name = "wr_strike",
    -- nointerrupt: a blow still hurts, but the flinch would cut every gesture
    -- short in a fight. Only while she is busy.
    tags = { "busy", "nointerrupt", "nopredict", "nomorph", "nodangle" },

    onenter = function(inst, name)
        local gesture = GESTURES[name]
        local riding = inst.components.rider:IsRiding()
        inst.components.locomotor:Stop()
        inst:ClearBufferedAction()
        if inst.components.inventory:IsHeavyLifting() and not riding then -- hands full
            inst.AnimState:PlayAnimation("heavy_idle", true)
            inst.sg.statemem.plain = true
            inst.sg:SetTimeout(6 * FRAMES)
            return
        end

        for i, anim in ipairs(gesture.anims) do
            if i == 1 then
                inst.AnimState:PlayAnimation(anim)
            else
                inst.AnimState:PushAnimation(anim, false)
            end
        end
        if gesture.frame ~= nil then
            inst.AnimState:SetFrame(gesture.frame)
        end
        ShowFlower(inst, inst.AnimState)

        if gesture.fx ~= nil then
            local fx = SpawnPrefab(riding and gesture.fx.."_mount" or gesture.fx)
            fx.entity:SetParent(inst.entity)
            ShowFlower(inst, fx.AnimState)
        end
        if gesture.sound ~= nil then
            inst.SoundEmitter:PlaySound(gesture.sound)
        end
        if gesture.whisper then
            inst.SoundEmitter:PlaySound("dontstarve/characters/wendy/wisper", "wr_whisper")
        end
        inst.sg:SetTimeout(gesture.busy * FRAMES)
    end,

    ontimeout = function(inst)
        if inst.sg.statemem.plain then
            inst.sg:GoToState("idle", true)
        else
            inst.sg:RemoveStateTag("busy")
            inst.sg:RemoveStateTag("nointerrupt")
            inst.sg:RemoveStateTag("nopredict")
        end
    end,

    events =
    {
        G.EventHandler("animqueueover", function(inst)
            if not inst.sg.statemem.plain and inst.AnimState:AnimDone() then
                inst.sg:GoToState("idle")
            end
        end),
    },

    onexit = function(inst)
        inst.SoundEmitter:KillSound("wr_whisper")
        inst.AnimState:ClearOverrideSymbol("flower")
    end,
})

-- Waits a moment for her own blow to land, then plays. What the strike does
-- never waits for it.
function WR_Gesture(wendy, name)
    if wendy.wr_gesture_task ~= nil then
        wendy.wr_gesture_task:Cancel()
        wendy.wr_gesture_task = nil
    end
    local tries = 10
    local function Try()
        wendy.wr_gesture_task = nil
        local sg = wendy.sg
        if wendy.components.health:IsDead() or wendy:HasTag("playerghost") then
            return
        elseif sg:HasStateTag("abouttoattack") or sg:HasStateTag("nointerrupt")
            or sg:HasStateTag("jumping") or sg:HasStateTag("sleeping")
            or (sg:HasStateTag("busy") and not sg:HasStateTag("attack") and sg.currentstate.name ~= "wr_strike") then
            tries = tries - 1
            if tries > 0 then
                wendy.wr_gesture_task = wendy:DoTaskInTime(2 * FRAMES, Try)
            end
            return
        end
        sg:GoToState("wr_strike", name)
    end
    Try()
end

--------------------------------------------------------------------------
-- Abigail

-- Shows up where Wendy was.
AddStategraphState("abigail", G.State{
    name = "wr_swap",
    tags = { "busy" },

    onenter = function(inst)
        inst.components.locomotor:Stop()
        inst.AnimState:PlayAnimation("appear")
    end,

    events =
    {
        G.EventHandler("animover", function(inst)
            if inst.AnimState:AnimDone() then
                inst.sg:GoToState("idle")
            end
        end),
    },
})

-- Swells with rage. She keeps hurting whoever is around her meanwhile.
AddStategraphState("abigail", G.State{
    name = "wr_mourning",
    tags = { "busy" },

    onenter = function(inst)
        inst.components.locomotor:Stop()
        inst.AnimState:PlayAnimation("abigail_scare")
        inst.SoundEmitter:PlaySound("meta5/abigail/jumpscare")
        inst.sg:SetTimeout(48 * FRAMES) -- the rest is only calming down
    end,

    timeline =
    {
        G.TimeEvent(15 * FRAMES, function(inst)
            local fx = SpawnPrefab("abigaillevelupfx")
            fx.entity:SetParent(inst.entity)
            local skin = inst:GetSkinBuild()
            if skin ~= nil then
                fx.AnimState:OverrideItemSkinSymbol("flower", skin, "flower", inst.GUID, "abigail_attack_fx")
            end
        end),
    },

    ontimeout = function(inst)
        inst.sg:GoToState("idle")
    end,
})

-- Not over a dive, an escape or a change of form.
function WR_AbigailGesture(abigail, state)
    if not abigail.sg:HasStateTag("nointerrupt") and not abigail.sg:HasStateTag("swoop")
        and not abigail.sg:HasStateTag("noattack") then
        abigail.sg:GoToState(state)
    end
end
