--------------------------------------------------------------------------
-- The ways back from Hamlet. "Above the Clouds" has no portal to other worlds,
-- and it can't run next to Island Adventures, which has the Worthys.
local G = GLOBAL

-- Each one carries Island Adventures' own number for a Worthy: whoever takes
-- it in that world arrives here, and going back leads to it, or to the Florid
-- Postern without one. The world numbers are in scripts/play-three-worlds.ps1.
local GATES =
{
    { world = "1", id = 997, angle = -G.PI / 4 },                                 -- forest, Skyworthy
    { world = "4001", id = 998, angle = 3 * G.PI / 4, colour = { .5, .8, 1, 1 } }, -- Shipwrecked, Seaworthy
}
local DISTANCE = 7

local gates = {}

local function PlaceGates(world)
    local arrival = G.TheSim:FindFirstEntityWithTag("multiplayer_portal")
    if arrival == nil then
        print("[three_worlds] No Florid Postern here, so no portals back.")
        return
    end
    local pos = arrival:GetPosition()
    for i, v in ipairs(GATES) do
        local offset = G.FindWalkableOffset(pos, v.angle, DISTANCE, 16, true, false) or G.Vector3(i == 1 and 3 or -3, 0, 3)
        local gate = G.SpawnPrefab("migration_portal")
        gate.persists = false -- placed again, in the same spot, every time the world opens
        gate.components.worldmigrator:SetID(v.id)
        gate.components.worldmigrator:SetDestinationWorld(v.world, true)
        if v.colour ~= nil then
            gate.AnimState:SetMultColour(G.unpack(v.colour))
        end
        gate.Transform:SetPosition((pos + offset):Get())
        gates[i] = gate
    end
    print("[three_worlds] Portals back placed.")
end

-- Whenever a world connects, the game turns off every portal that leads to
-- another one, even if that one is up. With three worlds, only the portal to
-- the last to connect would work.
local function RefreshGates()
    for i, v in ipairs(GATES) do
        if gates[i] ~= nil and gates[i]:IsValid() and G.Shard_IsWorldAvailable(v.world) then
            gates[i].components.worldmigrator:ClearDisabledWithReason("MISSINGSHARD")
            gates[i].components.worldmigrator:ValidateAndPushEvents()
        end
    end
end

AddSimPostInit(function()
    if G.TheWorld.ismastersim and G.TheWorld:HasTag("porkland") then
        G.TheWorld:DoTaskInTime(0, PlaceGates)

        local _Shard_UpdateWorldState = G.Shard_UpdateWorldState
        G.Shard_UpdateWorldState = function(...)
            _Shard_UpdateWorldState(...)
            RefreshGates()
        end

        -- The Worthys can cross over (a Seaworthy in the forest also comes
        -- here). Without a pair, an item would wait for one forever.
        local _GetPortal = G.GetMigrationPortalFromMigrationData
        G.GetMigrationPortalFromMigrationData = function(migrationdata, ...)
            local portal = _GetPortal(migrationdata, ...)
            if portal == nil then
                for i, v in ipairs(GATES) do
                    if v.world == migrationdata.worldid and gates[i] ~= nil and gates[i]:IsValid() then
                        return gates[i]
                    end
                end
            end
            return portal
        end
    end
end)

--------------------------------------------------------------------------
-- One shape for the packet the worlds share.
--
-- The master sends the clock, the votes, the order to save and so on through
-- one entity, "shard_network". The game reads its variables in a fixed order,
-- without names, so every world must have the very same ones. Each of the big
-- mods adds its own: Hamlet then read garbage, and a bad clock could crash a
-- world. Here each side also gets the variables only the other one has. They
-- are never used.

local ISLAND_ADVENTURES =
{
    { "net_bool", "shard_clock_tropical._mooniswaxing" },
    { "net_bool", "shard_seasons_tropical._endlessdaysinseason" },
    { "net_byte", "shard_seasons_tropical._remainingdaysinseason" },
    { "net_byte", "shard_seasons_tropical._totaldaysinseason" },
    { "net_byte", "shard_seasons_tropical.lengths[1]" },
    { "net_byte", "shard_seasons_tropical.lengths[2]" },
    { "net_byte", "shard_seasons_tropical.lengths[3]" },
    { "net_byte", "shard_seasons_tropical.lengths[4]" },
    { "net_float", "shard_clock_tropical._remainingtimeinphase" },
    { "net_float", "shard_clock_tropical._totaltimeinphase" },
    { "net_shortint", "shard_volcanomanager._appeasesegs" },
    { "net_smallbyte", "shard_clock_tropical.segs[1]" },
    { "net_smallbyte", "shard_clock_tropical.segs[2]" },
    { "net_smallbyte", "shard_clock_tropical.segs[3]" },
    { "net_tinybyte", "shard_clock_tropical._moonphase" },
    { "net_tinybyte", "shard_clock_tropical._phase" },
    { "net_tinybyte", "shard_seasons_tropical._season" },
    { "net_tinybyte", "tropicaldaywalkernetwork.location" },
    { "net_ushortint", "shard_clock_tropical._cycles" },
    { "net_ushortint", "shard_seasons_tropical._elapseddaysinseason" },
}
local ABOVE_THE_CLOUDS =
{
    { "net_bool", "shard_aporkalypse._active" },
    { "net_bool", "shard_aporkalypse._activefiesta" },
    { "net_bool", "shard_aporkalypse._isnear" },
    { "net_bool", "shard_clock_plateau._mooniswaxing" },
    { "net_bool", "shard_seasons_plateau._endlessdaysinseason" },
    { "net_byte", "shard_seasons_plateau._remainingdaysinseason" },
    { "net_byte", "shard_seasons_plateau._totaldaysinseason" },
    { "net_byte", "shard_seasons_plateau.lengths[1]" },
    { "net_byte", "shard_seasons_plateau.lengths[2]" },
    { "net_byte", "shard_seasons_plateau.lengths[3]" },
    { "net_byte", "shard_seasons_plateau.lengths[4]" },
    { "net_float", "shard_aporkalypse._timeuntilaporkalypse" },
    { "net_float", "shard_clock_plateau._remainingtimeinphase" },
    { "net_float", "shard_clock_plateau._totaltimeinphase" },
    { "net_shortint", "shard_aporkalypse._rewindmult" },
    { "net_smallbyte", "shard_clock_plateau.segs[1]" },
    { "net_smallbyte", "shard_clock_plateau.segs[2]" },
    { "net_smallbyte", "shard_clock_plateau.segs[3]" },
    { "net_tinybyte", "shard_clock_plateau._moonphase" },
    { "net_tinybyte", "shard_clock_plateau._phase" },
    { "net_tinybyte", "shard_seasons_plateau._season" },
    { "net_ushortint", "shard_clock_plateau._cycles" },
    { "net_ushortint", "shard_seasons_plateau._elapseddaysinseason" },
}

AddPrefabPostInit("shard_network", function(inst)
    inst.wr_unused = {}
    for i, v in ipairs(G.TheWorld:HasTag("porkland") and ISLAND_ADVENTURES or ABOVE_THE_CLOUDS) do
        inst.wr_unused[i] = G[v[1]](inst.GUID, v[2])
    end
end)

-- Right after connecting, a calendar the master has not filled in yet arrives
-- as zeros, and there is no phase or season number 0. Wait for the next one.
local function IsValid(event, data)
    if event:find("^secondary_clockupdate") then
        return data.phase >= 1 and data.phase <= 3
    elseif event:find("^secondary_seasonsupdate") then
        return data.season >= 1 and data.season <= 4
    end
    return true
end

AddPrefabPostInit("world", function(inst)
    local _PushEvent = inst.PushEvent
    inst.PushEvent = function(self, event, data, ...)
        if type(event) == "string" and event:find("^secondary_") and type(data) == "table" and not IsValid(event, data) then
            print("[three_worlds] Ignored an empty "..event)
            return
        end
        return _PushEvent(self, event, data, ...)
    end
end)

--------------------------------------------------------------------------
-- Hamlet keeps its own calendar.
--
-- Its clock, seasons and Aporkalypse wait for a master world that is Hamlet
-- too. Here the master is the forest, so it would be the first morning
-- forever. They only look at "ismastershard" while being made, so it says
-- true just then. The forest still gives the time: see below.

local function IsHamlet()
    local world = G.TheWorld
    return world ~= nil and world.ismastersim and not world.ismastershard and world:HasTag("porkland")
end

for _, name in ipairs({ "clock", "seasons" }) do
    AddComponentPostInit(name, function() -- the vanilla part is done, the one of Hamlet comes next
        if IsHamlet() then
            G.TheWorld.wr_making = true
            G.TheWorld.ismastershard = true
        end
    end)
end

local _AddComponent = G.EntityScript.AddComponent
G.EntityScript.AddComponent = function(self, name, ...)
    if name == "aporkalypse" and IsHamlet() then
        G.TheWorld.wr_making = true
        G.TheWorld.ismastershard = true
    end
    local component = _AddComponent(self, name, ...)
    if G.TheWorld ~= nil and G.TheWorld.wr_making then
        G.TheWorld.wr_making = nil
        G.TheWorld.ismastershard = false
    end
    return component
end

-- Seconds since the first morning.
local function GetTotalTime(cycles, phase, segs, remaining)
    local time = cycles * 16
    for i = 1, phase do
        time = time + segs[i]
    end
    return time * G.TUNING.SEG_TIME - remaining
end

local PHASES = { "day", "dusk", "night" }

-- Catches up with the forest: seconds after loading, whole days if this world
-- is newer. It never goes back.
local function FollowForest(world, data)
    local clock = world.net ~= nil and world.net.components.clock or nil
    if clock == nil or clock.OnUpdate_plateau == nil then
        return
    end
    local own = clock:OnSave()
    local segs, phase = {}, 1
    for i, name in ipairs(PHASES) do
        segs[i] = own.segsplateau[name]
        if own.phaseplateau == name then
            phase = i
        end
    end
    local behind = GetTotalTime(data.cycles, data.phase, data.segs, data.remainingtimeinphase)
        - GetTotalTime(own.cyclesplateau, phase, segs, own.remainingtimeinphaseplateau)
    if behind > .5 then
        clock:OnUpdate_plateau(behind)
    end
end

AddSimPostInit(function()
    if IsHamlet() then
        G.TheWorld:ListenForEvent("secondary_clockupdate", FollowForest)
    end
end)

--------------------------------------------------------------------------
-- Shipwrecked to Hamlet.
--
-- Island Adventures tells each world what the others are, so its portals can
-- offer them, but it isn't there to speak for Hamlet: only the master knew.
-- Tell Shipwrecked too. This also leaves the volcano closed. It has no world
-- here, and the game would link it to whichever one connected last.

local HAMLET = "6001" -- see scripts/play-three-worlds.ps1

AddSimPostInit(function()
    local world = G.TheWorld
    if not world.ismastersim or world.ismastershard or world:HasTag("porkland")
        or G.rawget(G, "Shard_UpdateDimensionalState") == nil then
        return
    end
    local _Shard_UpdateWorldState = G.Shard_UpdateWorldState
    G.Shard_UpdateWorldState = function(world_id, state, ...)
        _Shard_UpdateWorldState(world_id, state, ...)
        if G.Shard_IsWorldAvailable(HAMLET) then
            G.Shard_UpdateDimensionalState(G.CONSTANT_DIMENSIONS.PORKLAND, HAMLET)
        end
    end
end)
