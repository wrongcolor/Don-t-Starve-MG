-- Decorated gravestones: their flowers, unlimited stacks, and the ghosts that follow Wendy.
local G = GLOBAL
local Sleep, Spawn, Now = G.Sleep, G.SpawnPrefab, G.GetTime
local function check(name, ok, info) print(string.format("WRTEST %s %s | %s", ok and "PASS" or "FAIL", name, tostring(info))) end
local function near(a, b, e) return math.abs(a - b) <= (e or 0.01) end
local function all(p) local t = {}; for _, v in pairs(G.Ents) do if v.prefab == p and v:IsValid() then table.insert(t, v) end end return t end
local function run()
    local portal = all("multiplayer_portal")[1]; local ox, _, oz = portal.Transform:GetWorldPosition(); ox = ox + 8; G.TheWorld:PushEvent("ms_setclocksegs", { day = 16, dusk = 0, night = 0 }); G.TheWorld:PushEvent("ms_setphase", "day"); Sleep(.3)
    local w = Spawn("wendy"); w.userid = "TEST"; w.entity:SetCanSleep(false); w.Transform:SetPosition(ox, 0, oz)
    w.components.hunger:Pause(); w.components.grue:AddImmunity("t"); w.components.temperature:SetTemp(30); Sleep(1); w.components.health:SetInvincible(false)
    local said; w.components.talker.Say = function(_, t) said = t end
    local inv = w.components.inventory

    -- stacks
    local f = Spawn("ghostflower"); f.components.stackable:SetStackSize(30); inv:GiveItem(f); local g2 = Spawn("ghostflower"); g2.components.stackable:SetStackSize(100); inv:GiveItem(g2)
    local st = f.components.stackable; local slots = inv:FindItems(function(i) return i.prefab == "ghostflower" end)
    check("130 in one slot", #slots == 1 and st:StackSize() == 130 and not st:IsFull() and not st:IsOverStacked(), #slots .. " " .. st:StackSize())
    check("clients agree", f.replica.stackable:MaxSize() == math.huge and not f.replica.stackable:IsOverStacked() and f.replica.stackable:StackSize() == 130, f.replica.stackable:MaxSize())
    local chest = Spawn("treasurechest"); inv:RemoveItem(f, true); chest.components.container:GiveItem(f); chest.components.container:EnableInfiniteStackSize(true); chest.components.container:EnableInfiniteStackSize(false); local out = chest.components.container:RemoveItem(f, true)
    check("through a chest", out == f and st:StackSize() == 130 and st.maxsize == math.huge, st:StackSize()); chest:Remove()
    local copy = G.SpawnSaveRecord(f:GetSaveRecord()); check("saved and loaded", copy.components.stackable:StackSize() == 130 and copy.components.stackable.maxsize == math.huge, copy.components.stackable:StackSize()); copy:Remove(); f:Remove()
    local p = Spawn("petals"); check("other items keep their limit", p.components.stackable.maxsize == 40 and p.replica.stackable:OriginalMaxSize() == 40, p.components.stackable.maxsize)

    -- a flower every 5 minutes
    local grave = Spawn("gravestone"); grave.Transform:SetPosition(ox + 4, 0, oz + 4); local up, timer = grave.components.upgradeable, grave.components.timer
    check("plain grave: nothing", not timer:TimerExists("wr_ghostflower"), "")
    for _ = 1, 3 do up:Upgrade(Spawn("petals"), w) end
    check("decorated: 5 min", near(timer:GetTimeLeft("wr_ghostflower") or 0, 300, 1), timer:GetTimeLeft("wr_ghostflower"))
    local function ripen() timer:SetTimeLeft("wr_ghostflower", .05); Sleep(.2) end
    ripen(); local fl = all("ghostflower"); check("a flower", #fl == 1 and fl[1]:IsNear(grave, 2) and fl[1].components.stackable:StackSize() == 1, #fl); check("and the next is coming", near(timer:GetTimeLeft("wr_ghostflower"), 300, 1), "")
    ripen(); fl = all("ghostflower"); check("they pile up", #fl == 1 and fl[1].components.stackable:StackSize() == 2, #fl)
    inv:GiveItem(fl[1]); ripen(); check("picked up: a new one", #all("ghostflower") == 2, #all("ghostflower"))
    timer:SetTimeLeft("wr_ghostflower", 100); local gc = G.SpawnSaveRecord(grave:GetSaveRecord()); check("time saved", near(gc.components.timer:GetTimeLeft("wr_ghostflower") or 0, 100, 1), gc.components.timer:GetTimeLeft("wr_ghostflower")); gc:Remove()
    timer:StopTimer("wr_ghostflower"); gc = G.SpawnSaveRecord(grave:GetSaveRecord()); check("decorated in an old save", near(gc.components.timer:GetTimeLeft("wr_ghostflower") or 0, 300, 1), ""); gc:Remove(); grave.components.timer:StartTimer("wr_ghostflower", 300)

    -- the ghost
    local gb = w.components.ghostlybond; gb:SetBondLevel(3); local fr = w.components.wr_ghostfriends
    local function ghost() local g = Spawn("graveguard_ghost"); g.entity:SetCanSleep(false); g:LinkToHome(grave); g.Transform:SetPosition(ox + 2, 0, oz + 2); return g end
    local ACT = G.ACTIONS.WR_BEFRIEND
    local gh = ghost(); local acts = {};
    p:CollectActions("USEITEM", w, gh, acts); local offered = false; for _, x in ipairs(acts) do offered = offered or x == ACT end
    check("the petal is offered", offered, #acts)
    p.components.stackable:SetStackSize(10); inv:GiveItem(p)
    local ok, why = G.BufferedAction(w, gh, ACT, p):Do(); check("sleeping grave: refused", not ok and why == "NOTBLESSED" and p.components.stackable:StackSize() == 10 and gh:IsValid(), why)
    grave.components.wr_passage:SetOwner("TEST"); grave.components.wr_passage:SetAwake(true)
    ok, why = G.BufferedAction(w, gh, ACT, p):Do(); local f1 = all("wr_ghostfriend")[1]
    check("awake grave: it joins for one petal", ok and f1 and not gh:IsValid() and p.components.stackable:StackSize() == 9 and fr:Count() == 1, why); f1.entity:SetCanSleep(false)
    check("abigail's life", f1.components.health.maxhealth == G.TUNING.ABIGAIL_HEALTH_LEVEL3 and f1.components.health:GetPercent() == 1, f1.components.health.maxhealth)
    check("abigail's damage", f1.components.combat.defaultdamage == G.TUNING.ABIGAIL_DAMAGE.day and f1.components.aura.radius == gb.ghost.components.aura.radius and f1.components.aura.tickperiod == gb.ghost.components.aura.tickperiod, f1.components.combat.defaultdamage)
    f1.components.health:SetPercent(.5); gb:SetBondLevel(2); check("follows her bond level", f1.components.health.maxhealth == G.TUNING.ABIGAIL_HEALTH_LEVEL2 and near(f1.components.health:GetPercent(), .5), f1.components.health.maxhealth); gb:SetBondLevel(3)
    w.Physics:Teleport(ox + 20, 0, oz); Sleep(5); check("follows wendy", f1:IsNear(w, 7), math.sqrt(f1:GetDistanceSqToInst(w))); w.Physics:Teleport(ox, 0, oz); Sleep(5)

    -- fights beside her
    local function foe(dx, dz) local s = Spawn("spider"); s:SetBrain(nil); s.entity:SetCanSleep(false); if s.components.sleeper then s:RemoveComponent("sleeper") end; s.components.health:SetMaxHealth(5000); s.components.health.regen = nil
        s.components.combat:SetRetargetFunction(nil); s.components.combat:SetKeepTargetFunction(function() return true end); s.Transform:SetPosition(ox + dx, 0, oz + dz); return s end
    local s1 = foe(3, -3); f1.Physics:Teleport(ox + 2, 0, oz - 2); Sleep(2.5); check("idle monster left alone", s1.components.health.currenthealth == 5000, s1.components.health.currenthealth)
    s1.components.combat:SetTarget(w); s1.Transform:SetPosition(ox + 8, 0, oz); Sleep(4.2); local lost = 5000 - s1.components.health.currenthealth; check("goes for who targets her, 20 a second", lost >= 40 and lost <= 100 and near(lost % 20, 0, .1), lost)
    s1.components.combat:SetTarget(nil); f1.components.combat:SetTarget(nil); f1.components.combat.lastattacker = nil; Sleep(.5); local l0 = s1.components.health.currenthealth; w.components.combat:SetTarget(s1); Sleep(2.5); check("and for what she attacks", s1.components.health.currenthealth < l0, l0 - s1.components.health.currenthealth); w.components.combat:SetTarget(nil)
    local x = Spawn("wilson"); x.userid = "T2"; x.entity:SetCanSleep(false); f1.Physics:Teleport(ox, 0, oz); x.Transform:SetPosition(ox + 1, 0, oz); local xh = x.components.health.currenthealth; Sleep(2.5); check("never players", not f1:IsFoe(x) and not f1:IsFoe(w) and x.components.health.currenthealth >= xh - 1, ""); x:Remove(); s1:Remove()

    -- up to three
    for _ = 1, 2 do G.BufferedAction(w, ghost(), ACT, p):Do() end; gh = ghost(); ok, why = G.BufferedAction(w, gh, ACT, p):Do(); check("three at most", not ok and why == "FULL" and fr:Count() == 3 and gh:IsValid(), fr:Count()); gh:Remove()
    f1.components.health:SetPercent(.3); f1.components.health:StopRegen()
    -- they leave and come back with her
    local rec = w:GetSaveRecord(); w:Remove(); Sleep(.1); check("they leave with her", #all("wr_ghostfriend") == 0, #all("wr_ghostfriend"))
    local w2 = Spawn("wendy"); w2.userid = "TEST"; w2.entity:SetCanSleep(false); w2.Transform:SetPosition(ox, 0, oz); w2:SetPersistData(rec.data, {}); fr = w2.components.wr_ghostfriends
    check("counted before they show up, saved too", fr:Count() == 3 and #fr:OnSave().friends == 3, fr:Count()); Sleep(1); local fs = all("wr_ghostfriend"); local low = 0; for _, v in ipairs(fs) do if near(v.components.health:GetPercent(), .3, .02) then low = low + 1 end end
    check("and come back with her, wounds and all", #fs == 3 and fr:Count() == 3 and low == 1 and fs[1].components.follower:GetLeader() == w2 and fs[1].components.health.maxhealth == G.TUNING.ABIGAIL_HEALTH_LEVEL3, #fs .. " " .. low)
    fs[1].entity:SetCanSleep(false); fs[1].components.health:Kill(); Sleep(.5); check("one can die", fr:Count() == 2 or (fr:OnSave() and #fr:OnSave().friends == 2), fr:Count())

    -- from the game's own ghosts
    w2.components.skilltreeupdater.IsActivated = function() return true end; G.TheWorld.components.worldoverseer.RecordPlayerJoined = function() end; G.TheWorld:PushEvent("ms_playerjoined", w2); w2.Transform:SetPosition(ox + 3, 0, oz + 3); Sleep(3); gh = all("graveguard_ghost")[1]; check("the grave's own ghost knows its grave", gh and gh.wr_grave == grave, gh)
    -- petals gone
    timer:SetTimeLeft("petal_decay", .05); Sleep(.2); check("petals gone: no more flowers", not timer:TimerExists("wr_ghostflower") and up.stage == 1, "")
    print("WRTEST DONE")
end
AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, function() G.StartThread(run) end) end)
