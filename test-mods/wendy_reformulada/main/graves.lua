-- What grows on decorated gravestones: Mourning Glories, which now stack
-- without limit, and the ghosts, who follow Wendy after being given a petal.
local G = GLOBAL
local ACTIONS = G.ACTIONS
local STRINGS = G.STRINGS
local SpawnPrefab = G.SpawnPrefab

table.insert(PrefabFiles, "wr_ghostfriend")

--------------------------------------------------------------------------
-- Mourning Glories without a stack limit.

AddPrefabPostInit("ghostflower", function(inst)
    local stackable = inst.components.stackable
    if stackable == nil then
        return
    end
    -- Straight into the property: the setter would send the limit to the
    -- clients, and only the game's own sizes can be sent. Boxes that lift the
    -- limit for a while leave it alone when it is already infinite.
    G.rawget(stackable, "_").maxsize[1] = math.huge
    inst.replica.stackable:SetIgnoreMaxSize(true)
end)

-- So a client takes the whole stack instead of 40 at a time, like the server.
local StackableReplica = G.require("components/stackable_replica")
local _OriginalMaxSize = StackableReplica.OriginalMaxSize
StackableReplica.OriginalMaxSize = function(self, ...)
    return self.inst.prefab == "ghostflower" and math.huge or _OriginalMaxSize(self, ...)
end

--------------------------------------------------------------------------
-- A decorated gravestone gives one from time to time. They pile up beside it.

local FLOWER_TIMER = "wr_ghostflower"

local function IsDecorated(grave)
    return grave.components.upgradeable.stage > 1
end

local function StartFlowerTimer(grave)
    if IsDecorated(grave) and not grave.components.timer:TimerExists(FLOWER_TIMER) then
        grave.components.timer:StartTimer(FLOWER_TIMER, WR.GRAVE_FLOWER_TIME)
    end
end

local function GiveFlower(grave)
    local x, _, z = grave.Transform:GetWorldPosition()
    SpawnPrefab("ghostflower_spirit1_fx").Transform:SetPosition(x, 0, z)
    for _, v in ipairs(G.TheSim:FindEntities(x, 0, z, WR.GRAVE_FLOWER_RADIUS, { "ghostflower" }, { "INLIMBO" })) do
        if v.prefab == "ghostflower" then
            v.components.stackable:SetStackSize(v.components.stackable:StackSize() + 1)
            return
        end
    end
    local flower = SpawnPrefab("ghostflower")
    -- In front of it, where the mound doesn't hide it.
    flower.Transform:SetPosition(x + .9, 0, z + .9)
    flower:DelayedGrow()
end

AddPrefabPostInit("gravestone", function(inst)
    if not G.TheWorld.ismastersim then
        return
    end
    local upgradeable = inst.components.upgradeable
    local _onstageadvancefn = upgradeable.onstageadvancefn
    upgradeable.onstageadvancefn = function(...)
        local result = _onstageadvancefn(...)
        StartFlowerTimer(inst)
        return result
    end
    -- One decorated before the mod had this has no timer saved.
    local _OnLoad = inst.OnLoad
    inst.OnLoad = function(...)
        _OnLoad(...)
        StartFlowerTimer(inst)
    end
    inst:ListenForEvent("timerdone", function(_, data)
        if data.name == "petal_decay" then
            inst.components.timer:StopTimer(FLOWER_TIMER)
        elseif data.name == FLOWER_TIMER and IsDecorated(inst) then
            GiveFlower(inst)
            StartFlowerTimer(inst)
        end
    end)
end)

--------------------------------------------------------------------------
-- A petal for a ghost. The vanilla "give" action never accepts ghosts.

AddPrefabPostInit("graveguard_ghost", function(inst)
    if not G.TheWorld.ismastersim then
        return
    end
    local _LinkToHome = inst.LinkToHome
    inst.LinkToHome = function(inst, grave, ...)
        inst.wr_grave = grave
        return _LinkToHome(inst, grave, ...)
    end
end)

AddPrefabPostInit("petals", function(inst)
    if G.TheWorld.ismastersim then
        inst:AddComponent("wr_friendpetal")
    end
end)

AddPrefabPostInit("wendy", function(inst)
    if G.TheWorld.ismastersim and inst.components.ghostlybond ~= nil then
        inst:AddComponent("wr_ghostfriends")
    end
end)

AddAction("WR_BEFRIEND", STRINGS.WR_GHOSTS.ACTION, function(act)
    local ghost, doer = act.target, act.doer
    local friends = doer.components.wr_ghostfriends
    if ghost == nil or ghost.prefab ~= "graveguard_ghost" or act.invobject == nil
        or ghost.components.health:IsDead() or ghost.sg:HasStateTag("dissipate") then
        return false
    end
    local grave = ghost.wr_grave
    if friends == nil or grave == nil or not grave:IsValid() or not grave.components.wr_passage.awake then
        return false, "NOTBLESSED"
    elseif friends:Count() >= WR.FRIEND_MAX then
        return false, "FULL"
    end

    act.invobject.components.stackable:Get():Remove()
    local x, y, z = ghost.Transform:GetWorldPosition()
    ghost:Remove() -- its gravestone calls another one in a few seconds, as in vanilla
    friends:Add(x, y, z)
    SpawnPrefab("attune_out_fx").Transform:SetPosition(x, y, z)
    SpawnPrefab("ghostflower_spirit2_fx").Transform:SetPosition(x, y, z)
    return true
end)

AddComponentAction("USEITEM", "wr_friendpetal", function(inst, doer, target, actions)
    if target.prefab == "graveguard_ghost" and doer:HasTag("ghostlyfriend") and not doer:HasTag("playerghost") then
        table.insert(actions, ACTIONS.WR_BEFRIEND)
    end
end)

for _, sg in ipairs({ "wilson", "wilson_client" }) do
    AddStategraphActionHandler(sg, G.ActionHandler(ACTIONS.WR_BEFRIEND, "give"))
end
