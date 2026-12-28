-- Passage of the Dead: Wendy travels between gravestones she built and awoke.
local G = GLOBAL
local ACTIONS = G.ACTIONS
local STRINGS = G.STRINGS
local FRAMES = G.FRAMES
local SpawnPrefab = G.SpawnPrefab

local NS = "wendy_reformulada"

table.insert(PrefabFiles, "wr_passage_glow")

--------------------------------------------------------------------------
-- Gravestones

AddPrefabPostInit("gravestone", function(inst)
    -- Both sides: the client needs these to know which actions to offer.
    inst._wr_owner = G.net_string(inst.GUID, "gravestone._wr_owner")
    inst._wr_awake = G.net_bool(inst.GUID, "gravestone._wr_awake")

    if G.TheWorld.ismastersim then
        inst:AddComponent("wr_passage")
    end
end)

-- The recipe places a proxy that spawns the real gravestone once the epitaph
-- is written, without telling it who built it.
local building_for = nil

AddPrefabPostInit("wendy_recipe_gravestone", function(inst)
    local writeable = inst.components.writeable
    if writeable == nil then
        return
    end
    local _onwritingended = writeable.onwritingended
    writeable.onwritingended = function(inst, ...)
        building_for = writeable.writer_userid
        _onwritingended(inst, ...)
        building_for = nil
    end
end)

AddComponentPostInit("wr_passage", function(self)
    if building_for ~= nil then
        self:SetOwner(building_for)
    end
end)

-- Moving a gravestone puts it back to sleep, before the urn records it.
AddPrefabPostInit("graveurn", function(inst)
    local gravedigger = inst.components.gravedigger
    if gravedigger == nil then
        return
    end
    local _onused = gravedigger.onused
    gravedigger.onused = function(inst, user, target, ...)
        if target.components.wr_passage ~= nil then
            target.components.wr_passage:SetAwake(false)
        end
        return _onused(inst, user, target, ...)
    end
end)

AddPrefabPostInit("ghostflower", function(inst)
    if G.TheWorld.ismastersim then
        inst:AddComponent("wr_gravewaker")
    end
end)

AddPrefabPostInit("wendy", function(inst)
    if G.TheWorld.ismastersim then
        inst:AddComponent("wr_traveler")
    end
end)

--------------------------------------------------------------------------
-- Rules (server)

local function GetGrave(id, userid)
    local registry = G.TheWorld.wr_passages
    local grave = registry ~= nil and type(id) == "number" and registry.graves[id] or nil
    return grave ~= nil and grave:IsValid() and grave.components.wr_passage.owner == userid and grave or nil
end

local function GetGraves(userid)
    local graves = {}
    local registry = G.TheWorld.wr_passages
    if registry ~= nil then
        for id, grave in pairs(registry.graves) do
            if grave.components.wr_passage.owner == userid then
                table.insert(graves, grave)
            end
        end
        table.sort(graves, function(a, b) return a.components.wr_passage.id < b.components.wr_passage.id end)
    end
    return graves
end

-- In the caves "isnight" is always true; the iscave* pair follows the real
-- clock in both worlds.
local function IsNight()
    return G.TheWorld.state.iscavenight
end

local function IsFullMoon()
    return G.TheWorld.state.iscavefullmoon
end

local function GetSanityCost(origin, dest)
    if IsFullMoon() then
        return 0
    end
    local dist = math.sqrt(origin:GetDistanceSqToInst(dest))
    local t = G.math.clamp((dist - WR.PASSAGE_NEAR) / (WR.PASSAGE_FAR - WR.PASSAGE_NEAR), 0, 1)
    local cost = WR.PASSAGE_SANITY_MIN + t * (WR.PASSAGE_SANITY_MAX - WR.PASSAGE_SANITY_MIN)
    if IsNight() then
        cost = cost * WR.PASSAGE_NIGHT_MULT
    end
    return math.floor(cost + .5)
end

local function HasSanity(player, cost)
    return cost <= 0 or (player.components.sanity ~= nil and player.components.sanity.current >= cost)
end

-- Anything that keeps a player, Wendy or guest, from sinking into the ground.
local function GetBodyBlock(player)
    return (player.components.health:IsDead() or player:HasTag("playerghost")) and "DEAD"
        or (player.components.rider ~= nil and player.components.rider:IsRiding()) and "RIDING"
        or player.components.inventory:IsHeavyLifting() and "HEAVY"
        or nil
end

local function GetTravelBlock(doer)
    local traveler = doer.components.wr_traveler
    return traveler == nil and "NOTYOURS"
        or GetBodyBlock(doer)
        or traveler:WasHurtWithin(WR.PASSAGE_COMBAT_LOCK) and "COMBAT"
        or traveler:GetCooldown() > 0 and "COOLDOWN"
        or not doer.components.inventory:Has("ghostflower", 1) and "NOFLOWER"
        or nil
end

local function SayReason(player, reason)
    if player.components.talker ~= nil then
        player.components.talker:Say(STRINGS.WR_PASSAGE.REASONS[reason])
    end
end

--------------------------------------------------------------------------
-- The trip (server)

local function TeleportTo(inst, pos, radius)
    local offset = G.FindWalkableOffset(pos, math.random() * G.TWOPI, radius, 8, true, false) or G.Vector3(0, 0, 0)
    if inst.Physics ~= nil then
        inst.Physics:Teleport(pos.x + offset.x, 0, pos.z + offset.z)
    else
        inst.Transform:SetPosition(pos.x + offset.x, 0, pos.z + offset.z)
    end
end

local function SpawnHostileGhost(pos, target)
    local ghost = SpawnPrefab("ghost")
    TeleportTo(ghost, pos, 3)
    -- Ghosts ignore Wendy unless she is their target. Wait until she is out.
    ghost:DoTaskInTime(1.5, function()
        if target:IsValid() and not target.components.health:IsDead() then
            ghost.components.combat:SetTarget(target)
        end
    end)
end

-- Called for each traveler when they are fully underground.
local function Arrive(inst, trip)
    if trip.success == nil then
        trip.success = trip.dest:IsValid() and trip.dest.components.wr_passage.awake
    end

    if not trip.success then
        if inst == trip.leader then
            inst.components.inventory:GiveItem(SpawnPrefab("ghostflower"))
            SayReason(inst, "DESTROYED")
        end
        return
    end

    local pos = trip.dest:GetPosition()
    TeleportTo(inst, pos, 1.5)
    if inst.components.leader ~= nil then
        for follower in pairs(inst.components.leader.followers) do
            if not follower:IsInLimbo() and not (follower.components.follower ~= nil and follower.components.follower.noleashing) then
                TeleportTo(follower, pos, 2)
            end
        end
    end
    inst:SnapCamera()

    -- A strong bond: Abigail is there first, while Wendy is still underground.
    if inst == trip.leader and inst.components.wr_bond ~= nil
        and inst.components.wr_bond:Get() >= WR.PASSAGE_VANGUARD_BOND then
        local abigail = WR_GetAbigail(inst)
        if abigail ~= nil then
            abigail.sg:GoToState("scare")
        end
    end

    if inst == trip.leader then
        inst.components.wr_traveler:StartCooldown(WR.PASSAGE_COOLDOWN)
        if trip.fullmoon and math.random() < WR.PASSAGE_GHOST_CHANCE then
            SpawnHostileGhost(pos, inst)
        end
    end
end

local function CanStart(doer, origin, dest)
    if not (origin:IsValid() and dest:IsValid()
        and origin.components.wr_passage.awake and dest.components.wr_passage.awake) then
        return "DESTROYED"
    elseif not doer:IsNear(origin, WR.PASSAGE_USE_RANGE) then
        return "TOOFAR"
    end
    return GetTravelBlock(doer)
        or not HasSanity(doer, GetSanityCost(origin, dest)) and "NOSANITY"
        or nil
end

local function StartTrip(doer, origin, dest, guests)
    local reason = CanStart(doer, origin, dest)
    if reason ~= nil then
        SayReason(doer, reason)
        return
    end

    local cost = GetSanityCost(origin, dest)
    local trip = { leader = doer, dest = dest, fullmoon = IsFullMoon() }

    doer.components.inventory:ConsumeByName("ghostflower", 1)
    local travelers = { doer }
    for _, guest in ipairs(guests) do
        if guest:IsValid() and guest:IsNear(origin, WR.PASSAGE_INVITE_RANGE)
            and GetBodyBlock(guest) == nil and HasSanity(guest, cost) then
            table.insert(travelers, guest)
        end
    end
    for _, traveler in ipairs(travelers) do
        if cost > 0 then
            traveler.components.sanity:DoDelta(-cost)
        end
        traveler.sg:GoToState("wr_passage_enter", trip)
    end
end

--------------------------------------------------------------------------
-- Invitations (server)

local invites = {}
local next_invite = 1

local function CloseInvite(id)
    local invite = invites[id]
    if invite ~= nil then
        invites[id] = nil
        invite.task:Cancel()
        if invite.leader:IsValid() then
            StartTrip(invite.leader, invite.origin, invite.dest, invite.accepted)
        end
    end
end

local function ChooseDestination(doer, origin_id, dest_id)
    local origin, dest = GetGrave(origin_id, doer.userid), GetGrave(dest_id, doer.userid)
    if origin == nil or dest == nil or origin == dest then
        SayReason(doer, "DESTROYED")
        return
    end
    local reason = CanStart(doer, origin, dest)
    if reason ~= nil then
        SayReason(doer, reason)
        return
    end
    for _, invite in pairs(invites) do
        if invite.leader == doer then
            return -- already waiting for answers
        end
    end

    local cost = GetSanityCost(origin, dest)
    local waiting, count = {}, 0
    for _, player in ipairs(G.AllPlayers) do
        if player ~= doer and player:IsNear(origin, WR.PASSAGE_INVITE_RANGE)
            and GetBodyBlock(player) == nil and HasSanity(player, cost) then
            waiting[player] = true
            count = count + 1
        end
    end
    if count == 0 then
        StartTrip(doer, origin, dest, {})
        return
    end

    local id = next_invite
    next_invite = next_invite + 1
    invites[id] = {
        leader = doer, origin = origin, dest = dest,
        waiting = waiting, count = count, accepted = {},
        task = G.TheWorld:DoTaskInTime(WR.PASSAGE_INVITE_TIME, function() CloseInvite(id) end),
    }
    SayReason(doer, "WAITING")
    for player in pairs(waiting) do
        SendModRPCToClient(GetClientModRPC(NS, "invite"), player.userid, id, doer:GetDisplayName(), cost)
    end
end

local function AnswerInvite(player, id, accepted)
    local invite = type(id) == "number" and invites[id] or nil
    if invite == nil or not invite.waiting[player] then
        return
    end
    invite.waiting[player] = nil
    invite.count = invite.count - 1
    if accepted == true then
        table.insert(invite.accepted, player)
    end
    if invite.count <= 0 then
        CloseInvite(id)
    end
end

local function SleepGrave(doer, id)
    local grave = GetGrave(id, doer.userid)
    if grave ~= nil and doer:IsNear(grave, WR.PASSAGE_USE_RANGE) then
        WR_FX.SleepGrave(grave)
        grave.components.wr_passage:SetAwake(false)
    end
end

AddModRPCHandler(NS, "choose", ChooseDestination)
AddModRPCHandler(NS, "answer", AnswerInvite)
AddModRPCHandler(NS, "sleep", SleepGrave)

--------------------------------------------------------------------------
-- Screens (client)

AddClientModRPCHandler(NS, "menu", function(encoded)
    if G.ThePlayer == nil or G.ThePlayer.HUD == nil then
        return
    end
    local data = G.json.decode(encoded)
    local function Travel(dest_id) SendModRPCToServer(GetModRPC(NS, "choose"), data.id, dest_id) end
    local function Sleep() SendModRPCToServer(GetModRPC(NS, "sleep"), data.id) end
    local function OpenList()
        local PassageScreen = require("screens/wr_passagescreen")
        G.TheFrontEnd:PushScreen(PassageScreen(data, Travel, Sleep))
    end
    -- The map needs a mouse and somewhere to go.
    if #data.dests == 0 or G.TheInput:ControllerAttached() or G.GetGameModeProperty("no_minimap") then
        OpenList()
    else
        local PassageMapScreen = require("screens/wr_passagemapscreen")
        G.TheFrontEnd:PushScreen(PassageMapScreen(G.ThePlayer, data, Travel, Sleep, OpenList))
    end
end)

AddClientModRPCHandler(NS, "invite", function(id, name, cost)
    if G.ThePlayer == nil or G.ThePlayer.HUD == nil then
        return
    end
    local S = STRINGS.WR_PASSAGE
    local PopupDialogScreen = require("screens/redux/popupdialog")
    local screen
    local function Answer(accepted)
        return function()
            G.TheFrontEnd:PopScreen(screen)
            SendModRPCToServer(GetModRPC(NS, "answer"), id, accepted)
        end
    end
    screen = PopupDialogScreen(S.TITLE, G.subfmt(S.INVITE, { name = name, cost = cost }), {
        { text = S.ACCEPT, cb = Answer(true) },
        { text = S.DECLINE, cb = Answer(false) },
    })
    G.TheFrontEnd:PushScreen(screen)
    screen.inst:DoTaskInTime(WR.PASSAGE_INVITE_TIME, function()
        G.TheFrontEnd:PopScreen(screen)
    end)
end)

--------------------------------------------------------------------------
-- Actions

AddAction("WR_WAKE_GRAVE", STRINGS.WR_PASSAGE.ACTION_WAKE, function(act)
    local grave = act.target
    local passage = grave ~= nil and grave.components.wr_passage or nil
    if passage == nil or passage.awake or act.invobject == nil then
        return false
    elseif passage.owner ~= act.doer.userid or act.doer.components.wr_traveler == nil then
        return false, "NOTYOURS"
    elseif #GetGraves(passage.owner) >= WR.PASSAGE_MAX_GRAVES then
        return false, "FULL"
    end
    act.invobject.components.stackable:Get():Remove()
    WR_FX.WakeGrave(grave)
    passage:SetAwake(true)
    return true
end)

AddAction("WR_TRAVEL", STRINGS.WR_PASSAGE.ACTION_TRAVEL, function(act)
    local grave, doer = act.target, act.doer
    local passage = grave ~= nil and grave.components.wr_passage or nil
    if passage == nil or not passage.awake then
        return false
    elseif passage.owner ~= doer.userid or doer.components.wr_traveler == nil then
        return false, "NOTYOURS"
    end

    local dests = {}
    for _, dest in ipairs(GetGraves(doer.userid)) do
        if dest ~= grave then
            local cost = GetSanityCost(grave, dest)
            local x, _, z = dest.Transform:GetWorldPosition()
            table.insert(dests, {
                id = dest.components.wr_passage.id,
                name = dest.components.wr_passage:GetName(),
                cost = cost,
                ok = HasSanity(doer, cost),
                x = math.floor(x + .5),
                z = math.floor(z + .5),
            })
        end
    end
    SendModRPCToClient(GetClientModRPC(NS, "menu"), doer.userid, G.json.encode({
        id = passage.id,
        reason = GetTravelBlock(doer),
        dests = dests,
    }))
    return true
end)
ACTIONS.WR_TRAVEL.rmb = true

local function IsOwnGrave(target, doer)
    return target._wr_owner ~= nil and target._wr_owner:value() ~= ""
        and target._wr_owner:value() == doer.userid
        and doer:HasTag("ghostlyfriend") and not doer:HasTag("playerghost")
end

AddComponentAction("USEITEM", "wr_gravewaker", function(inst, doer, target, actions)
    if IsOwnGrave(target, doer) and not target._wr_awake:value() then
        table.insert(actions, ACTIONS.WR_WAKE_GRAVE)
    end
end)

AddComponentAction("SCENE", "wr_passage", function(inst, doer, actions, right)
    if right and IsOwnGrave(inst, doer) and inst._wr_awake:value() then
        table.insert(actions, ACTIONS.WR_TRAVEL)
    end
end)

for _, sg in ipairs({ "wilson", "wilson_client" }) do
    AddStategraphActionHandler(sg, G.ActionHandler(ACTIONS.WR_WAKE_GRAVE, "dolongaction"))
    AddStategraphActionHandler(sg, G.ActionHandler(ACTIONS.WR_TRAVEL, "doshortaction"))
end

--------------------------------------------------------------------------
-- Sinking into the ground. Coming out reuses the vanilla town portal exit,
-- for about 2 seconds in total.

local COLLISION = G.COLLISION

AddStategraphState("wilson", G.State{
    name = "wr_passage_enter",
    tags = { "doing", "busy", "nopredict", "nomorph", "nodangle", "nointerrupt" },

    onenter = function(inst, trip)
        inst.sg.statemem.trip = trip
        inst.components.locomotor:Stop()
        inst.Physics:Stop()
        inst.Physics:SetCollisionMask(COLLISION.GROUND)
        inst.components.health:SetInvincible(true) -- the price is already paid
        if inst.components.playercontroller ~= nil then
            inst.components.playercontroller:Enable(false)
        end

        inst.AnimState:PlayAnimation("townportal_enter_pre")
        inst.sg.statemem.fx = SpawnPrefab("townportalsandcoffin_fx")
        inst.sg.statemem.fx.Transform:SetPosition(inst.Transform:GetWorldPosition())
        WR_FX.Dirt(inst.sg.statemem.fx)
        WR_FX.Sink(inst)
    end,

    timeline =
    {
        G.TimeEvent(8 * FRAMES, function(inst)
            inst.DynamicShadow:Enable(false)
        end),
        G.TimeEvent(14 * FRAMES, function(inst)
            inst:ScreenFade(false, .4)
        end),
        G.TimeEvent(18 * FRAMES, function(inst)
            inst:Hide()
        end),
        G.TimeEvent(30 * FRAMES, function(inst)
            Arrive(inst, inst.sg.statemem.trip)
            inst.sg:GoToState("exittownportal_pre")
            WR_FX.Dirt(inst.sg.statemem.fx)
            WR_FX.Emerge(inst)
        end),
    },

    onexit = function(inst)
        inst.sg.statemem.fx:KillFX()
        inst.Physics:SetCollisionMask(
            COLLISION.WORLD, COLLISION.OBSTACLES, COLLISION.SMALLOBSTACLES, COLLISION.CHARACTERS, COLLISION.GIANTS)
        inst.components.health:SetInvincible(false)
        if inst.components.playercontroller ~= nil then
            inst.components.playercontroller:Enable(true)
        end
        inst.DynamicShadow:Enable(true)
        inst:Show()
        inst:ScreenFade(true, .5)
    end,
})
