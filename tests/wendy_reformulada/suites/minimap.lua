-- The travel map next to a minimap mod. A headless server can't open the real
-- map, so the vanilla screen and the "Minimap HUD" widget are stand-ins that
-- treat the map renderer the way the real ones do.
local G = GLOBAL
local function check(name, ok, info) print(string.format("WRTEST %s %s | %s", ok and "PASS" or "FAIL", name, tostring(info))) end
local function run()
    local mini = { on = true, zoom = 0 }
    function mini:IsVisible() return self.on end
    function mini:ToggleVisibility() self.on = not self.on end
    function mini:GetZoom() return self.zoom end
    function mini:Zoom(d) self.zoom = self.zoom + d end
    local Widget = G.require("widgets/widget")
    local MapScreen = G.Class(Widget, function(self, owner)
        Widget._ctor(self, "MapScreen"); self.owner = owner
        self.minimap = self:AddChild(Widget("map")); self.minimap.GetZoom = function() return mini.zoom end
        self.openzoom = mini.zoom; if not mini.on then mini:ToggleVisibility() end
    end)
    function MapScreen:SetZoom(z) mini:Zoom(z - mini.zoom) end
    function MapScreen:OnDestroy() if mini.on then mini:ToggleVisibility() end; self:Kill() end
    local function hud(ups) -- as in the mod: ups > 0 draws now and then, with a task
        local w = Widget("MiniMapWidget"); w.mapscreenzoom, w.minimapzoom, w.task = 1, 0, ups
        w.OnShow = function(s) if ups then s.task = true elseif not mini.on then mini:ToggleVisibility() end; mini:Zoom(s.minimapzoom - mini.zoom) end
        w.OnHide = function(s) if ups then s.task = false elseif mini.on then mini:ToggleVisibility() end; mini:Zoom(s.mapscreenzoom - mini.zoom) end
        return w
    end
    local loaded, world = G.package.loaded, G.TheWorld
    local oldmap, oldmini = loaded["screens/mapscreen"], world.minimap
    loaded["screens/mapscreen"] = MapScreen; world.minimap = { MiniMap = mini }
    local ok, err = G.pcall(function()
        local Screen = G.require("screens/wr_passagemapscreen")
        local function open(widget) return Screen({ HUD = { controls = { minimap_small = widget } } }, { dests = {} }, function() end, function() end, function() end) end
        local w = hud(); local s = open(w)
        check("minimap put away, map drawn", not w.shown and mini.on and s.openzoom == 1, s.openzoom)
        s:SetZoom(7); s:OnDestroy()
        check("minimap back and drawn", w.shown and mini.on and mini.zoom == 0, mini.zoom)
        s = open(w); s:OnDestroy(); check("again", w.shown and mini.on and mini.zoom == 0, mini.zoom)
        mini.on = false; w = hud(true); s = open(w); check("limited updates: stopped", w.task == false, ""); s:OnDestroy(); check("and started again", w.shown and w.task == true, "")
        w:Hide(); s = open(w); s:OnDestroy(); check("one that was hidden stays so", not w.shown, "")
        mini.on = true; w = hud(); s = open(w); w:Kill(); s:OnDestroy(); check("widget gone meanwhile", true, "")
        mini.on = false; s = open(nil); s:OnDestroy(); check("no minimap mod: off, as in vanilla", not mini.on, "")
        mini.on = true; s = open(nil); s:OnDestroy(); check("another minimap: drawn again", mini.on, "")
    end)
    check("no errors", ok, err)
    loaded["screens/mapscreen"] = oldmap; loaded["screens/wr_passagemapscreen"] = nil; world.minimap = oldmini
    print("WRTEST DONE")
end
AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, run) end)
