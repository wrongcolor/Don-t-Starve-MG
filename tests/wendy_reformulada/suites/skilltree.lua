-- Wendy's whole skill tree, and the profile it must not spoil.
local G = GLOBAL
local Sleep, Spawn = G.Sleep, G.SpawnPrefab
local function check(name, ok, info) print(string.format("WRTEST %s %s | %s", ok and "PASS" or "FAIL", name, tostring(info))) end
local defs = G.require("prefabs/skilltree_defs")
local TREE, TOTAL = defs.SKILLTREE_DEFS.wendy, defs.SKILLTREE_METAINFO.wendy.TOTAL_SKILLS_COUNT
local function size(t) return t and G.GetTableSize(t) or 0 end
-- Picks everything it can, in whatever order the tree allows, like a player.
local function pickall(activate, active)
    for _ = 1, 12 do for name, def in pairs(TREE) do if def.rpc_id and not active(name) then activate(name) end end end
end
local function run()
    local portal; for _, v in pairs(G.Ents) do if v.prefab == "multiplayer_portal" then portal = v end end
    local x, _, z = portal.Transform:GetWorldPosition(); x = x + 8
    local function player(prefab, id) local w = Spawn(prefab); w.userid = id; w.entity:SetCanSleep(false); w.Transform:SetPosition(x, 0, z); w.components.hunger:Pause(); w.components.grue:AddImmunity("t"); Sleep(.5); return w end
    local w = player("wendy", "TEST"); local up = w.components.skilltreeupdater
    check("fits the 32 the engine sends", TOTAL <= 32, TOTAL)
    check("a point for each, with no insight at all", up:GetSkillXP() == 0 and up:GetAvailableSkillPoints() == TOTAL, up:GetAvailableSkillPoints())
    up:ActivateSkill("wendy_shadow_2", nil, true); check("still in order", not up:IsActivated("wendy_shadow_2"), "")
    pickall(function(n) up:ActivateSkill(n, nil, true) end, function(n) return up:IsActivated(n) end)
    check("every skill taken, none left", size(up:GetActivatedSkills()) == TOTAL and up:GetAvailableSkillPoints() == 0, size(up:GetActivatedSkills()) .. "/" .. TOTAL)
    check("light and shadow together", w:HasTag("player_shadow_aligned") and w:HasTag("player_lunar_aligned") and up:IsActivated("wendy_shadow_3") and up:IsActivated("wendy_lunar_3"), "")
    check("both elixirs can be brewed", w.components.builder:KnowsRecipe("ghostlyelixir_shadow") and w.components.builder:KnowsRecipe("ghostlyelixir_lunar"), "")
    local names = up:GetNamesFromSkillSelection(up:GetPlayerSkillSelection()); check("the list survives the network format", size(names) == TOTAL, size(names))

    -- both forms on Abigail
    local gb = w.components.ghostlybond; gb:Summon(Spawn("abigail_flower")); local a = gb.ghost; a.entity:SetCanSleep(false); Sleep(.2); a.sg:GoToState("idle"); a:SetBrain(nil)
    check("abigail has both alignments", a:HasTag("shadow_aligned") and a:HasTag("lunar_aligned"), "")
    a:SetToGestalt(); a:DoShadowBurstBuff(1); check("shadow over the lunar form", a.AnimState:GetBuild() == "ghost_abigail_shadow_build", a.AnimState:GetBuild())
    a:RemoveDebuff("abigail_murder_buff"); Sleep(.2); check("back to the lunar look", a.AnimState:GetBuild() == "ghost_abigail_gestalt_build", a.AnimState:GetBuild())
    a:DoShadowBurstBuff(1); a:SetToNormal(); check("shadow stays when the lunar form ends", a.AnimState:GetBuild() == "ghost_abigail_shadow_build", a.AnimState:GetBuild())
    a:RemoveDebuff("abigail_murder_buff"); Sleep(.2); check("then her own look", a.AnimState:GetBuild() == "ghost_abigail_build", a.AnimState:GetBuild())

    -- kept in the world's save
    local saved = up:OnSave(); local w2 = player("wendy", "TEST2"); local up2 = w2.components.skilltreeupdater; up2:OnLoad(saved); up2:SendFromSkillTreeBlob(w2)
    check("loaded with the world", size(up2:GetActivatedSkills()) == TOTAL and w2:HasTag("player_lunar_aligned") and w2:HasTag("player_shadow_aligned"), size(up2:GetActivatedSkills()))

    -- others keep the game's rules
    local o = player("wilson", "TEST3"); local ou = o.components.skilltreeupdater; check("wilson: no free points", ou:GetAvailableSkillPoints() == 0, ou:GetAvailableSkillPoints())
    ou:AddSkillXP(160, nil, true); check("wilson: 15 at most", ou:GetAvailableSkillPoints() == 15, ou:GetAvailableSkillPoints())

    -- the profile, with the disk replaced by a variable
    local disk; local sim = G.TheSim
    G.TheSim = G.setmetatable({ SetPersistentString = function(_, name, str) if name == "skilltree" then disk = G.json.decode(str) end end }, { __index = function(_, key) return function(_, ...) return sim[key](sim, ...) end end })
    local ok, err = G.pcall(function()
        local tree = G.require("skilltreedata")(); tree.save_enabled = true; tree.skillxp.wendy = 160; tree.skillxp.wilson = 160
        tree:ActivateSkill("wendy_sisturn_1", "wendy"); check("profile: a normal choice is saved", disk.activatedskills.wendy.wendy_sisturn_1 == true, "")
        pickall(function(n) tree:ActivateSkill(n, "wendy") end, function(n) return tree:IsActivated(n, "wendy") end)
        local kept = disk.activatedskills.wendy
        check("profile: full tree in play", size(tree.activatedskills.wendy) == TOTAL, size(tree.activatedskills.wendy))
        check("profile: what is saved follows the game's rules", size(kept) >= 1 and size(kept) <= 15 and not ((kept.wendy_shadow_1) and (kept.wendy_lunar_1)), size(kept))
        check("profile: insight untouched", disk.skillxp.wendy == 160, disk.skillxp.wendy)
        tree:ActivateSkill("wilson_torch_1", "wilson"); check("profile: wilson saved, wendy kept", disk.activatedskills.wilson.wilson_torch_1 == true and size(disk.activatedskills.wendy) == size(kept), "")
        tree:RespecSkills("wendy"); check("profile: starting over works", disk.activatedskills.wendy == nil and tree:GetAvailableSkillPoints("wendy") == TOTAL, "")
    end)
    G.TheSim = sim; check("profile: no errors", ok, err)
    print("WRTEST DONE")
end
AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, function() G.StartThread(run) end) end)
