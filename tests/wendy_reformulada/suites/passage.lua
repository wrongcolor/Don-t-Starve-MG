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
    reset(); s0 = san.current; local t0 = Now()
    local ab, st, ax = gb.ghost, {}, {}; local hp0, lv0 = ab.components.health.currenthealth, gb.bondlevel
    rpc("choose", w, ia, ib); local arrived, out
    check("abigail dies on the origin grave", ab.sg.currentstate.name == "wr_passage_death" and ab:IsNear(a, 0.5), ab.sg.currentstate.name .. " " .. dist(ab, a))
    check("not charged yet", san.current == s0, san.current)
    check("invincible in transit", w.components.health:IsInvincible(), w.sg.currentstate.name)
    while Now() - t0 < 6 and not out do
        if not arrived and w:IsNear(b, 5) then arrived = Now() - t0 end
        if arrived and w.sg.currentstate.name == "wr_passage_exit" and w.sg.timeinstate > .55 and not out then st.visible = ab.entity:IsVisible(); st.near = dist(ab, b); out = Now() - t0 end
        Sleep(0)
    end
    check("abigail reborn on the other before wendy is out", st.visible and st.near < 1, tostring(st.visible) .. " " .. tostring(st.near))
    check("arrives ~2.4s", out and math.abs(out - 2.4) < 0.35, tostring(arrived) .. " / " .. tostring(out))
    check("still protected while rising", w.components.health:IsInvincible() and ab.sg.currentstate.name == "wr_passage_rebirth", ab.sg.currentstate.name); Sleep(3)
    check("paid once", flowers() == 4 and math.abs(s0 - san.current - costb) < 0.01, (s0 - san.current) .. " / " .. costb)
    check("abigail came", gb.ghost:IsNear(b, 6), dist(gb.ghost, b))
    Sleep(1); check("abigail unharmed", gb.summoned and gb.bondlevel == lv0 and ab.components.health.currenthealth >= hp0 and not ab.components.health:IsInvincible() and not ab.sg:HasStateTag("dissipate") and ab.entity:IsVisible() and ab.components.aura.active ~= false, ab.sg.currentstate.name .. " aura " .. tostring(ab.components.aura.active))
    check("back to normal", not w.components.health:IsInvincible() and w.entity:IsVisible() and not w.sg:HasStateTag("busy"), w.sg.currentstate.name)
    check("on land", map:IsPassableAtPoint(w.Transform:GetWorldPosition()), "")
    check("cooldown 15, from arrival", tr:GetCooldown() > 8 and tr:GetCooldown() < 15, tr:GetCooldown())
    rpc("choose", w, ib, ia); Sleep(0.2); check("cooldown blocks", flowers() == 4 and w:IsNear(b, 6), "")
    local rec = w:GetSaveRecord(); check("cooldown saved", rec.data.wr_traveler ~= nil and rec.data.wr_traveler.cooldown > 5, "")

    -- destination destroyed in transit
    goto_(a); reset(); rpc("choose", w, ia, ic); Sleep(0.5); local inmid = flowers(); c:Remove(); Sleep(5)
    check("destroyed: back, flower refunded", inmid == 3 and flowers() == 4 and w:IsNear(a, 6) and tr:GetCooldown() == 0, inmid .. " " .. flowers())
    check("destroyed: no sanity, abigail back", san:GetPercent() > .99 and ab.entity:IsVisible() and ab:IsNear(a, 6) and not ab.sg:HasStateTag("dissipate"), san.current .. " " .. ab.sg.currentstate.name)
    check("visible after fail", w.entity:IsVisible() and not w.components.health:IsInvincible(), "")

    -- allies
    local o = player("wilson", "TEST2", ox + 7, oz + 4); Sleep(0.5); o.components.sanity:SetPercent(1)
    goto_(a); reset(); sent = {}; local o0 = o.components.sanity.current; s0 = san.current
    rpc("choose", w, ia, ib); Sleep(0.3)
    check("waits for answer", w:IsNear(a, 6) and flowers() == 4 and sent[1] and sent[1].user == "TEST2", sent[1] and sent[1].args[2])
    rpc("answer", o, sent[1].args[1], true); Sleep(5.5)
    check("both travel", w:IsNear(b, 6) and o:IsNear(b, 6), dist(o, b))
    check("each pays sanity, one flower", flowers() == 3 and math.abs(o0 - o.components.sanity.current - costb) < 0.01 and math.abs(s0 - san.current - costb) < 0.01, "")
    o.Physics:Teleport(ox + 7, 0, oz + 4); goto_(a); reset(); o0 = o.components.sanity.current; sent = {}
    rpc("choose", w, ia, ib); Sleep(0.2); rpc("answer", o, sent[1].args[1], false); Sleep(5.5)
    check("declined stays free", w:IsNear(b, 6) and o:IsNear(a, 8) and o.components.sanity.current == o0, "")
    goto_(a); reset(); rpc("choose", w, ia, ib); Sleep(5.5); check("still waiting", w:IsNear(a, 6), ""); Sleep(6)
    check("timeout goes alone", w:IsNear(b, 6) and o:IsNear(a, 8), "")
    o:Remove(); give(5)

    -- night / full moon
    local function cost() sent = {}; G.BufferedAction(w, a, ACT.WR_TRAVEL):Do(); return G.json.decode(sent[1].args[1]).dests[1].cost end
    G.TheWorld:PushEvent("ms_setmoonphase", { moonphase = "new", iswaxing = true }); phase("night"); w.components.health:SetInvincible(false)
    w.components.grue:AddImmunity("test"); check("night half", math.abs(cost() - expect(a, b) / 2) <= 0.51, cost())
    G.TheWorld:PushEvent("ms_setmoonphase", { moonphase = "full", iswaxing = true }); Sleep(0.5); check("full moon free", cost() == 0, cost())
    local _r = math.random
    local function trip(roll) cost(); goto_(a); reset(); local g = {}; for _, v in pairs(G.Ents) do if v.prefab == "ghost" then g[v] = true end end
        math.random = function(...) if select("#", ...) == 0 then return roll end return _r(...) end
        rpc("choose", w, ia, ib); Sleep(2.1); math.random = _r; Sleep(4)
        for _, v in pairs(G.Ents) do if v.prefab == "ghost" and not g[v] then return v end end end
    s0 = 200; local gh = trip(0.1); check("ghost appears", gh ~= nil and gh:IsNear(b, 12), gh)
    check("ghost hunts wendy", gh and gh.components.combat.target == w, gh and gh.components.combat.target); check("free trip", san:GetPercent() > 0.9, san.current); if gh then gh:Remove() end
    check("no ghost on bad roll", trip(0.9) == nil, ""); phase("day")

    -- save, move, sleep
    rec = a:GetSaveRecord(); local copy = G.SpawnSaveRecord(rec); local pc = copy.components.wr_passage
    check("save/load", pc.owner == "TEST" and pc.awake and pc:GetName() == "Casa" and copy._wr_awake:value() and pc.id ~= ia, pc.id); copy:Remove()
    goto_(a); rpc("sleep", w, ia); check("sleep", not a.components.wr_passage.awake and a.components.wr_passage.glow == nil, "")
    check("rewake", wake(a), "")
    local urn = Spawn("graveurn"); G.BufferedAction(w, a, ACT.GRAVEDIG, urn):Do(); Sleep(0.1)
    check("dug leaves network", not (a:IsValid() and a.components.wr_passage.awake), "")
    urn = G.SpawnSaveRecord(urn:GetSaveRecord()); urn.components.deployable.ondeploy(urn, G.Vector3(ox - 6, 0, oz), w); Sleep(0.1)
    local moved = G.TheSim:FindEntities(ox - 6, 0, oz, 0.5, { "grave" })[1]
    check("moved: asleep, same name", moved and moved.components.wr_passage.owner == nil and not moved.components.wr_passage.awake and moved.components.wr_passage:GetName() == "Casa", moved)
    check("moved can wake", moved and wake(moved), "")
    -- flowers in the basket
    inv:ConsumeByName("ghostflower", 999); local basket = Spawn("elixir_container"); inv:GiveItem(basket)
    local function inside() local _, k = basket.components.container:Has("ghostflower", 1); return k end
    local function reason() sent = {}; G.BufferedAction(w, moved, ACT.WR_TRAVEL):Do(); return G.json.decode(sent[1].args[1]).reason end
    local function togo() w.components.health:SetInvincible(false); goto_(moved); reset(); local r = reason(); rpc("choose", w, moved.components.wr_passage.id, ib); Sleep(5.5); return r end
    goto_(moved); reset(); check("empty basket: no flower", flowers() == 0 and reason() == "NOFLOWER", reason())
    local fb = Spawn("ghostflower"); fb.components.stackable:SetStackSize(3); basket.components.container:GiveItem(fb)
    local r = togo(); check("a flower from the basket", r == nil and w:IsNear(b, 6) and inside() == 2 and flowers() == 0, tostring(r) .. " " .. inside())
    inv.ignorespoverflow = true; give(1); inv.ignorespoverflow = nil; r = togo(); check("the loose one goes first", w:IsNear(b, 6) and inside() == 2 and flowers() == 0, inside() .. " " .. flowers())
    local pack = Spawn("backpack"); inv:Equip(pack); pack.components.container:GiveItem(inv:RemoveItem(basket)); r = togo()
    check("the basket in the backpack too", basket.components.inventoryitem.owner == pack and w:IsNear(b, 6) and inside() == 1, tostring(basket.components.inventoryitem.owner) .. " " .. inside())
    r = togo(); check("down to the last one", w:IsNear(b, 6) and inside() == 0, inside()); inv:Unequip(G.EQUIPSLOTS.BODY); pack:Remove(); give(5)
    -- a natural one, moved with the urn
    nat = Spawn("gravestone"); nat.Transform:SetPosition(ox + 9, 0, oz); urn = Spawn("graveurn"); G.BufferedAction(w, nat, ACT.GRAVEDIG, urn):Do(); Sleep(0.1)
    urn.components.deployable.ondeploy(urn, G.Vector3(ox - 6, 0, oz + 6), w); Sleep(0.1); nat = G.TheSim:FindEntities(ox - 6, 0, oz + 6, 0.5, { "grave" })[1]
    acts = {}; Spawn("ghostflower"):CollectActions("USEITEM", w, nat, acts); check("moved natural one can wake", acts[1] == ACT.WR_WAKE_GRAVE and wake(nat), nat); nat:Remove()
    -- saved by an older version: built, never awake
    copy = Spawn("gravestone"); copy.components.wr_passage:OnLoad({ owner = "SOMEONE" }); copy.Transform:SetPosition(ox + 9, 0, oz); check("older save", wake(copy) and copy.components.wr_passage.owner == "TEST", ""); copy:Remove()
    -- second Wendy: her own network
    local w2 = player("wendy", "TEST3", ox + 3, oz + 3); Sleep(0.5)
    local other = Spawn("gravestone"); other.Transform:SetPosition(ox + 9, 0, oz - 3)
    check("she wakes hers", G.BufferedAction(w2, other, ACT.WR_WAKE_GRAVE, Spawn("ghostflower")):Do() and other.components.wr_passage.owner == "TEST3", "")
    acts = {}; other:CollectActions("SCENE", w, acts, true); Spawn("ghostflower"):CollectActions("USEITEM", w, other, acts); n = 0; for _, v in ipairs(acts) do if v == ACT.WR_TRAVEL or v == ACT.WR_WAKE_GRAVE then n = n + 1 end end
    check("cannot take another's awake one", n == 0 and not wake(other) and other.components.wr_passage.owner == "TEST3", n)
    goto_(moved); reset(); sent = {}; G.BufferedAction(w, moved, ACT.WR_TRAVEL):Do()
    local seen = false; for _, v in ipairs(G.json.decode(sent[1].args[1]).dests) do seen = seen or v.id == other.components.wr_passage.id end
    check("not listed for the first", not seen, sent[1].args[1])
    rpc("choose", w, moved.components.wr_passage.id, other.components.wr_passage.id); Sleep(3)
    check("cannot travel to another's", w:IsNear(moved, 6), "")
    rpc("sleep", w, other.components.wr_passage.id); check("cannot sleep another's", other.components.wr_passage.awake, "")
    print("WRTEST DONE")
end
AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, function() G.StartThread(run) end) end)
