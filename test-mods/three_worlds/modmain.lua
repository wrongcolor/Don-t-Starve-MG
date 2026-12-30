--------------------------------------------------------------------------
-- The way back from Hamlet. "Above the Clouds" has no portal to other worlds,
-- and it can't run next to Island Adventures, which has the Skyworthy.
local G = GLOBAL

local FOREST = "1"          -- the master world is always number 1
local SKYWORTHY_ID = 997    -- Island Adventures' own number for the Skyworthy:
                            -- whoever takes it arrives here, and going back
                            -- leads to it, or to the Florid Postern without one
local DISTANCE = 7

local function PlaceGate(world)
    local arrival = G.TheSim:FindFirstEntityWithTag("multiplayer_portal")
    if arrival == nil then
        print("[three_worlds] No Florid Postern here, so no portal back.")
        return
    end
    local pos = arrival:GetPosition()
    local offset = G.FindWalkableOffset(pos, -G.PI / 4, DISTANCE, 16, true, false) or G.Vector3(3, 0, 3)

    local gate = G.SpawnPrefab("migration_portal")
    gate.persists = false -- placed again, in the same spot, every time the world opens
    gate.components.worldmigrator:SetID(SKYWORTHY_ID)
    gate.components.worldmigrator:SetDestinationWorld(FOREST, true)
    gate.Transform:SetPosition((pos + offset):Get())
    print("[three_worlds] Portal back to the forest placed.")
end

AddSimPostInit(function()
    if G.TheWorld.ismastersim and G.TheWorld:HasTag("porkland") then
        G.TheWorld:DoTaskInTime(0, PlaceGate)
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
