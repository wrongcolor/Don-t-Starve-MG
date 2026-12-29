-- The vanilla map with a flower on every awake gravestone: click one to
-- travel. Dragging and zooming still work. It keeps the name "MapScreen", so
-- the HUD treats it (and the M key closes it) like the regular map.
local MapScreen = require "screens/mapscreen"
local Text = require "widgets/text"
local UIAnim = require "widgets/uianim"
local Widget = require "widgets/widget"
local TEMPLATES = require "widgets/redux/templates"
local GetReason = require "wr_passagereason"

local AIM_RADIUS = 36       -- pixels on a 720p screen
local MARKER_SCALE = .5
local MAX_ZOOM = 20         -- same as the vanilla clamp
local MAX_NAME_LENGTH = 30

local function ShortName(name)
    return name:utf8len() > MAX_NAME_LENGTH and name:utf8sub(1, MAX_NAME_LENGTH).."..." or name
end

-- data: { reason, nextreason, cooldown, rate, dests = { { id, name, cost, ok, x, z } } }
local PassageMapScreen = Class(MapScreen, function(self, owner, data, ontravel, onsleep, onlist)
    -- Closing any map stops the minimap from being drawn. The "Minimap HUD" mod
    -- only starts it again around the regular map key, so do here what it does
    -- there: hide its widget now (which also puts its zoom away), show it later.
    local minimap = TheWorld.minimap.MiniMap
    self.wasdrawn = minimap:IsVisible()
    local controls = owner.HUD ~= nil and owner.HUD.controls or nil
    local widget = controls ~= nil and controls.minimap_small or nil
    if widget ~= nil and widget.shown then
        self.minimaphud = widget
        widget:Hide()
    end

    MapScreen._ctor(self, owner)

    local S = STRINGS.WR_PASSAGE
    self.data = data
    self.ontravel = ontravel
    self.oldzoom = self.minimap:GetZoom()

    local markerroot = self.minimap:AddChild(Widget("wr_markers"))
    markerroot:SetHAnchor(ANCHOR_MIDDLE)
    markerroot:SetVAnchor(ANCHOR_MIDDLE)
    self.markers = {}
    for i, dest in ipairs(data.dests) do
        local marker = markerroot:AddChild(Widget("wr_marker"))
        marker.dest = dest
        marker.flower = marker:AddChild(UIAnim())
        marker.flower:SetScale(MARKER_SCALE)
        local anim = marker.flower:GetAnimState()
        anim:SetBank("roseglasses_minimap_indicator")
        anim:SetBuild("roseglasses_minimap_indicator")
        anim:PlayAnimation("idle", true)
        marker.label = marker:AddChild(Text(CHATFONT_OUTLINE, 20, ShortName(dest.name).."\n"..dest.cost, UICOLOURS.WHITE))
        marker.label:SetPosition(0, -44)
        self.markers[i] = marker
    end

    self.root = self:AddChild(TEMPLATES.ScreenRoot())
    self.title = self.root:AddChild(Text(HEADERFONT, 34, S.TITLE, UICOLOURS.GOLD_SELECTED))
    self.title:SetPosition(0, 325)
    self.subtitle = self.root:AddChild(Text(CHATFONT_OUTLINE, 24, "", UICOLOURS.WHITE))
    self.subtitle:SetPosition(0, 290)

    local function AddButton(x, text, fn)
        local button = self.root:AddChild(TEMPLATES.StandardButton(function()
            self:Close()
            if fn ~= nil then
                fn()
            end
        end, text, { 230, 48 }))
        button:SetPosition(x, -325)
        return button
    end
    self.sleepbutton = AddButton(-240, S.SLEEP, onsleep)
    self.listbutton = AddButton(0, S.LIST, onlist)
    self.cancelbutton = AddButton(240, S.CANCEL)

    self:RefreshReason()
end)

function PassageMapScreen:RefreshReason()
    self.reason = GetReason(self.data)
    for _, marker in ipairs(self.markers) do
        marker.enabled = self.reason == nil and marker.dest.ok
        local shade = marker.enabled and 1 or .45
        marker.flower:GetAnimState():SetMultColour(shade, shade, marker.enabled and 1 or .5, 1)
    end
    self:SetAimed(self.aimed)
end

function PassageMapScreen:Close()
    TheFrontEnd:PopScreen(self)
end

function PassageMapScreen:SetAimed(marker)
    local S = STRINGS.WR_PASSAGE
    local old = self.aimed
    self.aimed = marker
    if old ~= nil and old ~= marker then
        old.label:SetSize(20)
        old.flower:GetAnimState():PlayAnimation("proximity_pst")
        old.flower:GetAnimState():PushAnimation("idle", true)
    end
    if marker ~= nil and old ~= marker then
        marker:MoveToFront()
        marker.label:SetSize(26)
        marker.flower:GetAnimState():PlayAnimation("proximity_pre")
        marker.flower:GetAnimState():PushAnimation("proximity_loop", true)
        TheFrontEnd:GetSound():PlaySound("dontstarve/HUD/click_mouseover")
    end

    local reason = self.reason
        or marker ~= nil and not marker.dest.ok and S.REASONS.NOSANITY
        or nil
    self.subtitle:SetString(marker ~= nil
        and ShortName(marker.dest.name).."  ("..subfmt(self.data.rate ~= nil and S["COST_"..self.data.rate] or S.COST, { cost = marker.dest.cost })..")"..(reason ~= nil and "  -  "..reason or "")
        or reason or S.CHOOSE)
end

function PassageMapScreen:UpdateMarkers()
    local w, h = TheSim:GetScreenSize()
    local scale = h / RESOLUTION_Y
    local cx, cy = self:GetCursorPosition()
    local closest, closestdsq = nil, AIM_RADIUS * AIM_RADIUS * scale * scale
    for _, marker in ipairs(self.markers) do
        local x, y = self.minimap:WorldPosToMapPos(marker.dest.x, marker.dest.z, 0)
        marker:SetPosition(x * w * .5, y * h * .5)
        marker:SetScale(scale)
        local dsq = distsq(x * w * .5, y * h * .5, cx * w * .5, cy * h * .5)
        if dsq < closestdsq then
            closest, closestdsq = marker, dsq
        end
    end
    if closest ~= self.aimed then
        self:SetAimed(closest)
    end
end

-- Zooms out until every gravestone is on the screen.
function PassageMapScreen:FitMarkers()
    for zoom = math.floor(self.minimap:GetZoom()) + 1, MAX_ZOOM do
        local fits = true
        for _, marker in ipairs(self.markers) do
            local x, y = self.minimap:WorldPosToMapPos(marker.dest.x, marker.dest.z, 0)
            if math.abs(x) > .85 or math.abs(y) > .7 then
                fits = false
                break
            end
        end
        if fits then
            return
        end
        self:SetZoom(zoom)
    end
end

function PassageMapScreen:OnBecomeActive()
    PassageMapScreen._base.OnBecomeActive(self)
    -- The hover text would show whatever action was under the mouse before.
    self.hover.forcehide = true
    self.hover:Hide()
    if not self.fitted then
        self.fitted = true
        self:FitMarkers()
    end
end

function PassageMapScreen:OnDestroy()
    self:SetZoom(self.oldzoom)
    PassageMapScreen._base.OnDestroy(self)

    local minimap = TheWorld.minimap.MiniMap
    if self.minimaphud ~= nil then
        if self.minimaphud.inst:IsValid() then
            self.minimaphud:Show()
        end
    elseif self.wasdrawn and not minimap:IsVisible() then -- some other minimap
        minimap:ToggleVisibility()
    end
end

-- No blinking, couriers or other map actions here.
function PassageMapScreen:UpdateMapActions()
    return nil, nil
end

function PassageMapScreen:OnUpdate(dt)
    PassageMapScreen._base.OnUpdate(self, dt)
    self:UpdateMarkers()
    if self.reason ~= GetReason(self.data) then
        self:RefreshReason()
    end
end

function PassageMapScreen:Choose(marker)
    if marker.enabled then
        TheFrontEnd:GetSound():PlaySound("dontstarve/HUD/click_move")
        self:Close()
        self.ontravel(marker.dest.id)
    else
        TheFrontEnd:GetSound():PlaySound("dontstarve/HUD/click_negative")
    end
end

function PassageMapScreen:OnControl(control, down)
    if MapScreen._base.OnControl(self, control, down) then -- the buttons
        return true
    end
    if control == CONTROL_ACCEPT then
        if down and self.aimed ~= nil then
            self:SetHandleLmbUp(true) -- dropped by the map if this becomes a drag
            return true
        elseif not down and self.handle_LMB_up then
            self:SetHandleLmbUp(false)
            if self.aimed ~= nil then
                self:Choose(self.aimed)
            end
            return true
        end
    end
    return PassageMapScreen._base.OnControl(self, control, down)
end

return PassageMapScreen
