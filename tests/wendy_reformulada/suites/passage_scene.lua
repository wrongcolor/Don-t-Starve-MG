local G = GLOBAL
local select = G.select
local Sleep, Spawn, Now, ACT = G.Sleep, G.SpawnPrefab, G.GetTime, G.ACTIONS
local function check(name, ok, info) print(string.format("WRTEST %s %s | %s", ok and "PASS" or "FAIL", name, tostring(info))) end
local NS = "wendy_reformulada"
local function run()
    local sent = {}
    local _send = G.SendModRPCToClient
    G.SendModRPCToClient = function(id, user, ...) table.insert(sent, { id = id.id, user = user, args = { ... } }) end
    local rpc = function(n, ...) G.GetModRPCHandler(NS, n)(...) end
    local map = G.TheWorld.Map
    local portal; for _, v in pairs(G.Ents) do if v.prefab == "multiplayer_portal" or (v.prefab == "cave_exit" and not portal) then portal = v end end
    local ox, _, oz = portal.Transform:GetWorldPosition()
    local function land(dist) -- a point about `dist` away
        for d = dist, 60, -10 do for a = 0, 350, 10 do
            local x, z = ox + d * math.cos(math.rad(a)), oz + d * math.sin(math.rad(a))
            if map:IsPassableAtPoint(x, 0, z) and map:IsPassableAtPoint(x + 4, 0, z) and map:IsPassableAtPoint(x, 0, z + 4) and map:IsPassableAtPoint(x - 4, 0, z) and map:IsPassableAtPoint(x, 0, z - 4) then return x, z end
        end end
    end
    local function player(prefab, id, x, z)
        local p = Spawn(prefab); p.userid = id; p.entity:SetCanSleep(false); p.Transform:SetPosition(x, 0, z)
        p.components.hunger:Pause(); p.components.sanity.rate_modifier = 0; p.components.temperature:SetTemp(30) if p.components.grue then p.components.grue:AddImmunity("harness") end
        return p
    end
    local function phase(p) G.TheWorld:PushEvent("ms_setphase", p); Sleep(0.3) end
    phase("day")
    local w = player("wendy", "TEST", ox + 3, oz); Sleep(1)
    print("WRTEST INFO cave=" .. tostring(G.TheWorld:HasTag("cave"))); w:ListenForEvent("death", function(_, d) print("WRTEST INFO wendy died: " .. tostring(d and d.cause)) end)
    local inv, san, tr = w.components.inventory, w.components.sanity, w.components.wr_traveler
    local function flowers() local _, n = inv:Has("ghostflower", 1); return n end
    local function give(n) for _ = 1, n do inv:GiveItem(Spawn("ghostflower")) end end
    local function build(name, x, z)
        local p = Spawn("wendy_recipe_gravestone"); p.Transform:SetPosition(x, 0, z); p:PushEvent("onbuilt", { builder = w })
        p.components.writeable:Write(w, name); Sleep(0.1)
        for _, v in ipairs(G.TheSim:FindEntities(x, 0, z, 0.5, { "grave" })) do return v end
    end
    local function wake(g) local f = Spawn("ghostflower"); return G.BufferedAction(w, g, ACT.WR_WAKE_GRAVE, f):Do() end
    local function reset() tr.readytime = nil; tr.lasthurt = nil; san:SetPercent(1); w:ForceFacePoint(0,0,0) end
    local function goto_(g) local x, _, z = g.Transform:GetWorldPosition(); w.Physics:Teleport(x + 1.5, 0, z) end

    local a = build("Casa", ox + 6, oz + 2)
    local fx, fz = land(900); local b = build("Longe", fx, fz)
    local nx, nz = land(120); local c = build("Perto", nx, nz)
    check("graves built, nobody's yet", a and b and c and a.components.wr_passage.owner == nil and a._wr_owner:value() == "", a and a.components.wr_passage:GetName())
    local nat = Spawn("gravestone"); nat.Transform:SetPosition(ox + 9, 0, oz)
    local acts = {}; Spawn("ghostflower"):CollectActions("USEITEM", w, nat, acts); check("wake offered on a natural one", acts[1] == ACT.WR_WAKE_GRAVE, #acts)
    acts = {}; Spawn("ghostflower"):CollectActions("USEITEM", w, a, acts); check("wake offered", acts[1] == ACT.WR_WAKE_GRAVE, #acts)
    local ok, why = wake(nat); check("natural one awakes", ok and nat.components.wr_passage.awake and nat._wr_owner:value() == "TEST", why); nat:Remove()
    acts = {}; local other_ = player("wilson", "TEST9", ox + 3, oz + 3); Spawn("ghostflower"):CollectActions("USEITEM", other_, a, acts); check("only for a Wendy", #acts == 0, #acts); other_:Remove()
    check("fail line", G.GetActionFailString(w, "WR_WAKE_GRAVE", "FULL") == G.STRINGS.WR_PASSAGE.REASONS.FULL, G.GetActionFailString(w, "WR_WAKE_GRAVE", "FULL"))
    acts = {}; a:CollectActions("SCENE", w, acts, true); local n = 0; for _, v in ipairs(acts) do if v == ACT.WR_TRAVEL then n = n + 1 end end
    check("no travel while asleep", n == 0, n)
    check("wake 3", wake(a) and wake(b) and wake(c), "")
    acts = {}; a:CollectActions("SCENE", w, acts, true); n = 0; for _, v in ipairs(acts) do if v == ACT.WR_TRAVEL then n = n + 1 end end
    check("travel offered", n == 1, n)
    check("glow", a.components.wr_passage.glow ~= nil and a.components.wr_passage.glow:IsValid(), "")
    local extra = {}; for i = 1, 4 do extra[i] = build("X" .. i, ox + 6, oz - 4 - 3 * i); ok, why = wake(extra[i]) end
    check("7th refused", not ok and why == "FULL", why)
    extra[1]:Remove(); check("removal frees a slot", wake(extra[4]), "")
    for i = 2, 4 do extra[i]:Remove() end

    local ia, ib, ic = a.components.wr_passage.id, b.components.wr_passage.id, c.components.wr_passage.id
    local function dist(p, q) return math.sqrt(p:GetDistanceSqToInst(q)) end
    local function expect(p, q) return 3.75 + 6.25 * math.max(0, math.min(1, (dist(p, q) - 100) / 700)) end
    goto_(a); reset(); sent = {}
    check("menu action", G.BufferedAction(w, a, ACT.WR_TRAVEL):Do(), "")
    local d = G.json.decode(sent[1].args[1])
    check("menu data", d.id == ia and #d.dests == 2 and d.reason == "NOFLOWER" and sent[1].user == "TEST", sent[1].args[1])
    check("cost by distance", math.abs(d.dests[1].cost - expect(a, b)) <= 0.51 and math.abs(d.dests[2].cost - expect(a, c)) <= 0.51, dist(a, b) .. " / " .. dist(a, c))
    local costb, costc = d.dests[1].cost, d.dests[2].cost
    local ok1, err1 = G.pcall(function()
        local S = G.require("screens/wr_passagescreen"); local s = S(d, function() end, function() end); s:Kill()
        d.reason = nil; d.dests = {}; s = S(d, function() end, function() end); s:Kill()
    end); check("screen builds", ok1, err1)

    local s0 = san.current
    rpc("choose", w, ia, ib); Sleep(0.2); check("no flower: nothing", san.current == s0 and w:IsNear(a, 6), san.current)
    give(5); san:SetPercent(0.02); s0 = san.current
    rpc("choose", w, ia, ib); Sleep(0.2); check("no sanity: nothing", san.current == s0 and flowers() == 5, s0)
    reset(); w.components.health:DoDelta(-1, false, "test"); rpc("choose", w, ia, ib); Sleep(0.2); check("combat lock", flowers() == 5, "")
    reset(); rpc("choose", w, "x", ib); rpc("choose", w, ia, nil); rpc("choose", w, ia, ia); rpc("answer", w, 99, true); check("bad rpc ignored", flowers() == 5, "")

    -- real trip, with Abigail out
    local gb = w.components.ghostlybond; local fl = Spawn("abigail_flower"); gb:Summon(fl); gb.ghost.entity:SetCanSleep(false); Sleep(1); gb.ghost.sg:GoToState("idle")
    local ab = gb.ghost
    phase("day")
    -- Wendy gone mid-trip: Abigail does not stay hidden
    ab.sg:GoToState("wr_passage_death"); Sleep(1.8); local hid = not ab.entity:IsVisible(); Sleep(6.5); check("abigail recovers alone", hid and ab.entity:IsVisible() and not ab.sg:HasStateTag("dissipate"), ab.sg.currentstate.name)
    -- in her flower: an apparition
    gb:Recall(false); Sleep(1); ab.sg:GoToState("dissipated"); check("she is in the flower", gb.notsummoned, "")
    local function fxs() local n, at = 0; for _, v in pairs(G.Ents) do if v.prefab == "wr_passage_abigail" then n = n + 1; at = v end end return n, at end
    goto_(a); reset(); s0 = san.current; rpc("choose", w, ia, ib); local n1, f1 = fxs(); check("apparition dies on the origin", n1 == 1 and f1:IsNear(a, .5), n1); Sleep(2)
    local at_b = false; for _, v in pairs(G.Ents) do if v.prefab == "wr_passage_abigail" and v:IsNear(b, .5) then at_b = true end end; check("apparition reborn", at_b, ""); Sleep(6)
    check("apparition gone, still in flower, same price", fxs() == 0 and gb.notsummoned and math.abs(s0 - san.current - costb) < .01, s0 - san.current)
    gb:Summon(fl); Sleep(1); ab.sg:GoToState("idle"); gb:SummonComplete()
    -- natural trip: nothing frozen, what is lost over 10 s
    goto_(a); reset(); san.rate_modifier = 1; s0 = san.current; rpc("choose", w, ia, ib); local tr_ = {}; for i = 1, 10 do Sleep(1); tr_[i] = string.format("%.1f", s0 - san.current) end; san.rate_modifier = 0
    print("WRTEST INFO natural trip, price " .. costb .. ", lost each second: " .. table.concat(tr_, " ")); check("charged the price on arrival", math.abs(G.tonumber(tr_[3]) - costb) < 1, tr_[3])
    -- the price shown holds if night falls with the map open
    goto_(a); reset(); sent = {}; G.BufferedAction(w, a, ACT.WR_TRAVEL):Do(); local shown = G.json.decode(sent[1].args[1]); phase("night"); s0 = san.current; rpc("choose", w, ia, ib); Sleep(5.5)
    check("pays what was shown", shown.rate == nil and math.abs(s0 - san.current - shown.dests[1].cost) < .01, shown.dests[1].cost .. " " .. (s0 - san.current)); phase("day")
    print("WRTEST DONE")
end
AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, function() G.StartThread(run) end) end)
