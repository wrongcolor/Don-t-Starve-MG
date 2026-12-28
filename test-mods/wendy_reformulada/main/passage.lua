-- Passage of the Dead: Wendy travels between gravestones she built and awoke.
local G = GLOBAL
local ACTIONS = G.ACTIONS
local STRINGS = G.STRINGS
local FRAMES = G.FRAMES
local SpawnPrefab = G.SpawnPrefab

local NS = "wendy_reformulada"

table.insert(PrefabFiles, "wr_passage_glow")
table.insert(PrefabFiles, "wr_passage_abigail")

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
    local cost = (WR.PASSAGE_SANITY_MIN + t * (WR.PASSAGE_SANITY_MAX - WR.PASSAGE_SANITY_MIN)) * WR.PASSAGE_SANITY_MULT
    if IsNight() then
        cost = cost * WR.PASSAGE_NIGHT_MULT
    end
    return math.floor(cost + .5)
end

-- What the menu showed is what the trip costs, even if night falls meanwhile.
local function GetQuotedCost(doer, origin, dest)
    local quote = doer.components.wr_traveler ~= nil and doer.components.wr_traveler.quote or nil
    return quote ~= nil and quote.origin == origin and quote.costs[dest] or GetSanityCost(origin, dest)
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

local function GetTravelBlock(doer, ignore_cooldown)
    local traveler = doer.components.wr_traveler
    return traveler == nil and "NOTYOURS"
        or GetBodyBlock(doer)
        or traveler:WasHurtWithin(WR.PASSAGE_COMBAT_LOCK) and "COMBAT"
        or not ignore_cooldown and traveler:GetCooldown() > 0 and "COOLDOWN"
        or not doer.components.inventory:Has("ghostflower", 1) and "NOFLOWER"
        or nil
end

local function SayReason(player, reason)
    if player.components.talker ~= nil then
        player.components.talker:Say(reason == "COOLDOWN"
            and G.subfmt(STRINGS.WR_PASSAGE.COOLDOWN_TIME, { time = math.ceil(player.components.wr_traveler:GetCooldown()) })
            or STRINGS.WR_PASSAGE.REASONS[reason])
    end
end

--------------------------------------------------------------------------
-- The trip (server)

local function TeleportTo(inst, pos, radius, angle)
    local offset = G.FindWalkableOffset(pos, angle or math.random() * G.TWOPI, radius, 8, true, false) or G.Vector3(0, 0, 0)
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

-- Abigail opens the way: she dies on one gravestone and is reborn on the
-- other. It is only for show, so it costs no bond, health or sanity. If she is
-- resting in her flower, an apparition takes her place.
local function PlaceApparition(trip, pos)
    local fx = SpawnPrefab("wr_passage_abigail")
    fx.Transform:SetPosition(pos:Get())
    if trip.abigail ~= nil and trip.abigail:IsValid() then
        fx:CopyLook(trip.abigail)
    end
    return fx
end

local function KillAbigail(trip)
    local pos = trip.originpos
    local ghostlybond = trip.leader.components.ghostlybond
    trip.abigail = ghostlybond ~= nil and ghostlybond.ghost or nil
    trip.abigail_out = WR_GetAbigail(trip.leader) ~= nil
    if trip.abigail_out then
        trip.abigail.Physics:Teleport(pos:Get())
        trip.abigail.sg:GoToState("wr_passage_death")
    else
        local fx = PlaceApparition(trip, pos)
        WR_FX.AbigailDeath(fx)
        fx:DoTaskInTime(WR_FX.DEATH_FRAMES * FRAMES, fx.Remove)
    end
end

local function RebirthAbigail(trip, pos)
    local abigail = trip.abigail
    if not trip.abigail_out then
        local fx = PlaceApparition(trip, pos)
        WR_FX.AbigailRebirth(fx)
        fx.AnimState:PushAnimation("idle", false)
        fx.AnimState:PushAnimation("dissipate", false)
    elseif abigail:IsValid() and abigail.sg:HasStateTag("wr_passage") then
        abigail.Physics:Teleport(pos:Get())
        -- A strong bond: she comes back scaring whatever waits there.
        abigail.sg:GoToState("wr_passage_rebirth", trip.success
            and trip.leader.components.wr_bond ~= nil
            and trip.leader.components.wr_bond:Get() >= WR.PASSAGE_VANGUARD_BOND)
    end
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
            RebirthAbigail(trip, trip.originpos)
        end
        return
    end

    -- Paid here, not on departure: a trip that fails is free, and the sanity
    -- badge drops where the player can see it.
    if trip.cost > 0 then
        inst.components.sanity:DoDelta(-trip.cost)
    end

    local pos = trip.pos or trip.dest:GetPosition()
    trip.pos = pos
    -- The leader comes out in front of the gravestone, as the camera starts.
    TeleportTo(inst, pos, 1.5, inst == trip.leader and -G.PI / 4 or nil)
    if inst.components.leader ~= nil then
        for follower in pairs(inst.components.leader.followers) do
            if follower ~= trip.abigail and not follower:IsInLimbo() and not (follower.components.follower ~= nil and follower.components.follower.noleashing) then
                TeleportTo(follower, pos, 2)
            end
        end
    end
    inst:SnapCamera()

    if inst == trip.leader then
        RebirthAbigail(trip, pos)
        inst.components.wr_traveler:StartCooldown(WR.PASSAGE_COOLDOWN)
        if trip.fullmoon and math.random() < WR.PASSAGE_GHOST_CHANCE then
            SpawnHostileGhost(pos, inst)
        end
    end
end

local function CanStart(doer, origin, dest, cost)
    if not (origin:IsValid() and dest:IsValid()
        and origin.components.wr_passage.awake and dest.components.wr_passage.awake) then
        return "DESTROYED"
    elseif not doer:IsNear(origin, WR.PASSAGE_USE_RANGE) then
        return "TOOFAR"
    end
    return GetTravelBlock(doer)
        or not HasSanity(doer, cost) and "NOSANITY"
        or nil
end

local function StartTrip(doer, origin, dest, guests, cost)
    local reason = CanStart(doer, origin, dest, cost)
    if reason ~= nil then
        SayReason(doer, reason)
        return
    end

    local trip = {
        leader = doer, dest = dest, cost = cost,
        originpos = origin:GetPosition(),
        fullmoon = cost == 0, -- the only free trips
    }

    doer.components.inventory:ConsumeByName("ghostflower", 1)
    local travelers = { doer }
    for _, guest in ipairs(guests) do
        if guest:IsValid() and guest:IsNear(origin, WR.PASSAGE_INVITE_RANGE)
            and GetBodyBlock(guest) == nil and HasSanity(guest, cost) then
            table.insert(travelers, guest)
        end
    end
    KillAbigail(trip)
    for _, traveler in ipairs(travelers) do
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
            StartTrip(invite.leader, invite.origin, invite.dest, invite.accepted, invite.cost)
        end
    end
end

local function ChooseDestination(doer, origin_id, dest_id)
    local origin, dest = GetGrave(origin_id, doer.userid), GetGrave(dest_id, doer.userid)
    if origin == nil or dest == nil or origin == dest then
        SayReason(doer, "DESTROYED")
        return
    end
    local cost = GetQuotedCost(doer, origin, dest)
    local reason = CanStart(doer, origin, dest, cost)
    if reason ~= nil then
        SayReason(doer, reason)
        return
    end
    for _, invite in pairs(invites) do
        if invite.leader == doer then
            return -- already waiting for answers
        end
    end

    local waiting, count = {}, 0
    for _, player in ipairs(G.AllPlayers) do
        if player ~= doer and player:IsNear(origin, WR.PASSAGE_INVITE_RANGE)
            and GetBodyBlock(player) == nil and HasSanity(player, cost) then
            waiting[player] = true
            count = count + 1
        end
    end
    if count == 0 then
        StartTrip(doer, origin, dest, {}, cost)
        return
    end

    local id = next_invite
    next_invite = next_invite + 1
    invites[id] = {
        leader = doer, origin = origin, dest = dest, cost = cost,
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
    local quote = { origin = grave, costs = {} }
    for _, dest in ipairs(GetGraves(doer.userid)) do
        if dest ~= grave then
            local cost = GetSanityCost(grave, dest)
            quote.costs[dest] = cost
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
    doer.components.wr_traveler.quote = quote
    SendModRPCToClient(GetClientModRPC(NS, "menu"), doer.userid, G.json.encode({
        id = passage.id,
        reason = GetTravelBlock(doer),
        nextreason = GetTravelBlock(doer, true), -- once the rest is over
        cooldown = doer.components.wr_traveler:GetCooldown(),
        rate = IsFullMoon() and "FULLMOON" or IsNight() and "NIGHT" or nil,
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
-- The scene. It is cut from the vanilla rebirth at Wendy's own grave: in the
-- ghost's half of it Abigail grieves, melts into the ground and comes back
-- with her eyes closed; in Wendy's half the earth breaks and she rises.

local CAMERA_DISTANCE = 16
local LEAVE_TIME = 56           -- frames, of which the last 10 are dark
local WENDY_FIRST_FRAME = 56    -- the ground breaks at 72
local WENDY_SPEED = 1.35

-- Abigail. Her vanilla "dissipate" state would count as recalling her.

local DEATH_TIMEOUT = 6 -- in case Wendy never arrives (disconnected)

local function LockAbigail(inst)
    inst.Physics:Stop()
    inst.components.locomotor:Stop()
    inst.components.health:SetInvincible(true)
    inst.components.aura:Enable(false)
    inst.AnimState:SetFinalOffset(1) -- in front of the gravestone
end

local function UnlockAbigail(inst)
    inst:Show()
    inst.components.health:SetInvincible(false)
    if not inst:HasTag("gestalt") then
        inst.components.aura:Enable(true)
    end
    inst.AnimState:SetFinalOffset(0)
end

AddStategraphState("abigail", G.State{
    name = "wr_passage_death",
    tags = { "busy", "noattack", "nointerrupt", "dissipate", "nocommand", "wr_passage" },

    onenter = function(inst)
        LockAbigail(inst)
        WR_FX.AbigailDeath(inst)
        inst.sg:SetTimeout(DEATH_TIMEOUT)
    end,

    timeline =
    {
        G.TimeEvent(WR_FX.DEATH_FRAMES * FRAMES, function(inst)
            inst:Hide()
        end),
    },

    ontimeout = function(inst)
        inst.sg:GoToState("wr_passage_rebirth")
    end,

    onexit = UnlockAbigail,
})

AddStategraphState("abigail", G.State{
    name = "wr_passage_rebirth",
    tags = { "busy", "noattack", "nointerrupt", "nocommand" },

    onenter = function(inst, scare)
        LockAbigail(inst)
        inst.sg.statemem.scare = scare
        WR_FX.AbigailRebirth(inst)
        inst.sg:SetTimeout(WR_FX.REBIRTH_FRAMES * FRAMES)
    end,

    ontimeout = function(inst)
        inst.sg:GoToState(inst.sg.statemem.scare and "scare" or "idle")
    end,

    onexit = UnlockAbigail,
})

-- The travelers.

local COLLISION = G.COLLISION

local function LockTraveler(inst)
    inst.components.locomotor:Stop()
    inst.Physics:Stop()
    inst.Physics:SetCollisionMask(COLLISION.GROUND)
    inst.components.health:SetInvincible(true)
    if inst.components.playercontroller ~= nil then
        inst.components.playercontroller:Enable(false)
    end
    inst:SetCameraDistance(CAMERA_DISTANCE)
end

local function UnlockTraveler(inst)
    inst.Physics:SetCollisionMask(
        COLLISION.WORLD, COLLISION.OBSTACLES, COLLISION.SMALLOBSTACLES, COLLISION.CHARACTERS, COLLISION.GIANTS)
    inst.components.health:SetInvincible(false)
    if inst.components.playercontroller ~= nil then
        inst.components.playercontroller:Enable(true)
    end
    inst:SetCameraDistance()
    inst:ScreenFade(true, .5)
end

AddStategraphState("wilson", G.State{
    name = "wr_passage_enter",
    tags = { "doing", "busy", "nopredict", "nomorph", "nodangle", "nointerrupt" },

    onenter = function(inst, trip)
        inst.sg.statemem.trip = trip
        LockTraveler(inst)
        inst:ForceFacePoint(trip.originpos:Get())
        inst.AnimState:PlayAnimation("wendy_channel") -- eyes closed, hands together
        inst.SoundEmitter:PlaySound("dontstarve/characters/wendy/wisper", "wr_whisper")
    end,

    timeline =
    {
        G.TimeEvent((LEAVE_TIME - 10) * FRAMES, function(inst)
            inst:ScreenFade(false, .25)
        end),
        G.TimeEvent(LEAVE_TIME * FRAMES, function(inst)
            WR_FX.Leave(inst)
            Arrive(inst, inst.sg.statemem.trip)
            inst.sg:GoToState("wr_passage_exit")
        end),
    },

    onexit = function(inst)
        inst.SoundEmitter:KillSound("wr_whisper")
        UnlockTraveler(inst)
    end,
})

AddStategraphState("wilson", G.State{
    name = "wr_passage_exit",
    tags = { "doing", "busy", "nopredict", "nomorph", "nodangle", "nointerrupt" },

    onenter = function(inst)
        LockTraveler(inst)
        inst.DynamicShadow:Enable(false)
        inst.AnimState:OverrideSymbol("wormmovefx", "mole_build", "wormmovefx")
        inst.AnimState:AddOverrideBuild("wendy_resurrect")
        inst.AnimState:PlayAnimation("wendy_resurrect")
        inst.AnimState:SetFrame(WENDY_FIRST_FRAME)
        inst.AnimState:SetDeltaTimeMultiplier(WENDY_SPEED)
        inst.SoundEmitter:PlaySound("meta5/abigail/abigail_wendy_revive_f50")
        inst.sg:SetTimeout((172 - WENDY_FIRST_FRAME) / WENDY_SPEED * FRAMES)
    end,

    timeline =
    {
        G.TimeEvent((78 - WENDY_FIRST_FRAME) / WENDY_SPEED * FRAMES, function(inst)
            inst.DynamicShadow:Enable(true)
        end),
    },

    ontimeout = function(inst)
        inst.sg:GoToState("idle")
    end,

    onexit = function(inst)
        inst.AnimState:SetDeltaTimeMultiplier(1)
        inst.AnimState:ClearOverrideBuild("wendy_resurrect")
        inst.AnimState:ClearOverrideSymbol("wormmovefx")
        inst.DynamicShadow:Enable(true)
        UnlockTraveler(inst)
    end,
})
