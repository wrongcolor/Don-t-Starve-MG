-- Wendy's skill tree: more points than the game gives, up to one for every
-- skill, and the paths of light and of shadow open together, with no boss to
-- beat first. Each is an option of its own. The player still picks the skills. Runs on the server and on every client, which both check.
local G = GLOBAL

-- Abigail wearing both forms. Vanilla never has them at once, so the end of
-- one would undress the other.
AddPrefabPostInit("abigail", function(inst)
    if not G.TheWorld.ismastersim then
        return
    end
    local function Dress()
        if inst:HasDebuff("abigail_murder_buff") then
            inst.AnimState:SetBuild("ghost_abigail_shadow_build")
        elseif inst:HasTag("gestalt") then
            inst.AnimState:SetBuild("ghost_abigail_gestalt_build")
        end
    end
    local _SetToNormal = inst.SetToNormal
    inst.SetToNormal = function(...)
        _SetToNormal(...)
        Dress()
    end
    local debuffable = inst.components.debuffable
    local _ondebuffremoved = debuffable.ondebuffremoved
    debuffable.ondebuffremoved = function(inst, name, ...)
        if _ondebuffremoved ~= nil then
            _ondebuffremoved(inst, name, ...)
        end
        if name == "abigail_murder_buff" then
            inst:DoTaskInTime(0, Dress) -- the buff changes her look on its way out
        end
    end
end)

local EXTRA = GetModConfigData("SKILL_POINTS") or 99
local OPEN = GetModConfigData("SKILL_PATHS") ~= 0
if EXTRA == 0 and not OPEN then
    return
end

local defs = require("prefabs/skilltree_defs")
local SkillTreeData = require("skilltreedata")
local TREE = defs.SKILLTREE_DEFS.wendy

for _, name in ipairs({ "wendy_shadow_lock_1", "wendy_shadow_lock_2", "wendy_lunar_lock_1", "wendy_lunar_lock_2" }) do
    if OPEN and TREE[name] ~= nil then
        TREE[name].lock_open = function() return true end
    end
end

-- Points don't say whose they are, so Wendy's calls are marked.
local wendys = false

local _GetPointsForSkillXP = SkillTreeData.GetPointsForSkillXP
function SkillTreeData:GetPointsForSkillXP(...)
    local points = _GetPointsForSkillXP(self, ...)
    return wendys and math.min(points + EXTRA, defs.SKILLTREE_METAINFO.wendy.TOTAL_SKILLS_COUNT) or points
end

local _GetAvailableSkillPoints = SkillTreeData.GetAvailableSkillPoints
function SkillTreeData:GetAvailableSkillPoints(prefab, ...)
    wendys = prefab == "wendy"
    local points = _GetAvailableSkillPoints(self, prefab, ...)
    wendys = false
    return points
end

local _ValidateCharacterData = SkillTreeData.ValidateCharacterData
function SkillTreeData:ValidateCharacterData(prefab, skills, xp, ...)
    wendys = prefab == "wendy"
    local valid = _ValidateCharacterData(self, prefab, skills, xp or wendys and 0 or nil, ...)
    wendys = false
    return valid
end

--------------------------------------------------------------------------
-- The choices are also saved in the player's profile, shared by every world.
-- Without the mod, the game wipes Wendy's choices if they break its rules. So
-- the profile only ever gets her last choices that follow them. The full tree
-- is kept in the world's own save.

local function FollowsVanilla(self, skills)
    return skills == nil
        or G.GetTableSize(skills) <= _GetPointsForSkillXP(self, self:GetSkillXP("wendy"))
        and not (defs.FN.CountTags("wendy", "shadow_favor", skills) > 0 and defs.FN.CountTags("wendy", "lunar_favor", skills) > 0)
end

local function Remember(self)
    local skills = (self.activatedskills_backup or self.activatedskills).wendy
    if FollowsVanilla(self, skills) then
        self.wr_profile = skills ~= nil and G.shallowcopy(skills) or nil
        return true
    end
    return false
end

local function KeepProfile(name)
    local _fn = SkillTreeData[name]
    SkillTreeData[name] = function(self, ...)
        if Remember(self) then
            return _fn(self, ...)
        end
        local store = self.activatedskills_backup or self.activatedskills
        local skills = store.wendy
        store.wendy = self.wr_profile
        local result = _fn(self, ...)
        store.wendy = skills
        return result
    end
end
KeepProfile("UpdateSaveState")
KeepProfile("Save")

local _Load = SkillTreeData.Load
function SkillTreeData:Load(...)
    _Load(self, ...)
    Remember(self)
end
