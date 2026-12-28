local Screen = require "widgets/screen"
local Text = require "widgets/text"
local TEMPLATES = require "widgets/redux/templates"
local GetReason = require "wr_passagereason"

local ROW_HEIGHT = 52
local MAX_NAME_LENGTH = 30

local function ShortName(name)
    return name:utf8len() > MAX_NAME_LENGTH and name:utf8sub(1, MAX_NAME_LENGTH).."..." or name
end

-- data: { name, reason, nextreason, cooldown, rate, dests = { { id, name, cost, ok } } }
local PassageScreen = Class(Screen, function(self, data, ontravel, onsleep)
    Screen._ctor(self, "WRPassageScreen")

    local S = STRINGS.WR_PASSAGE
    self.data = data
    local rows = math.max(1, #data.dests)
    local height = 150 + rows * ROW_HEIGHT

    self.black = self:AddChild(TEMPLATES.BackgroundTint())
    self.proot = self:AddChild(TEMPLATES.ScreenRoot())
    -- The window draws itself at 0.7 scale.
    self.window = self.proot:AddChild(TEMPLATES.RectangleWindow(560 / .7, height / .7, S.TITLE))

    local y = height / 2 - 70
    self.subtitle = self.proot:AddChild(Text(CHATFONT, 22, "", UICOLOURS.GREY))
    self.subtitle:SetPosition(0, y)
    y = y - 42

    self.buttons = {}
    for i, dest in ipairs(data.dests) do
        local label = ShortName(dest.name).."  ("..subfmt(data.rate ~= nil and S["COST_"..data.rate] or S.COST, { cost = dest.cost })..")"
        local button = self.proot:AddChild(TEMPLATES.StandardButton(function()
            self:Close()
            ontravel(dest.id)
        end, label, { 500, 48 }))
        button:SetPosition(0, y)
        self.buttons[i] = button
        y = y - ROW_HEIGHT
    end
    if #data.dests == 0 then
        self.empty = self.proot:AddChild(Text(CHATFONT, 24, S.EMPTY, UICOLOURS.WHITE))
        self.empty:SetPosition(0, y)
        y = y - ROW_HEIGHT
    end

    self.sleepbutton = self.proot:AddChild(TEMPLATES.StandardButton(function()
        self:Close()
        onsleep()
    end, S.SLEEP, { 240, 48 }))
    self.sleepbutton:SetPosition(-125, y - 6)

    self.cancelbutton = self.proot:AddChild(TEMPLATES.StandardButton(function() self:Close() end, S.CANCEL, { 240, 48 }))
    self.cancelbutton:SetPosition(125, y - 6)

    self.default_focus = self.cancelbutton
    self:RefreshReason()
end)

function PassageScreen:RefreshReason()
    self.reason = GetReason(self.data)
    self.subtitle:SetString(self.reason or STRINGS.WR_PASSAGE.CHOOSE)
    for i, button in ipairs(self.buttons) do
        if self.reason == nil and self.data.dests[i].ok then
            button:Enable()
        else
            button:Disable()
        end
    end
end

function PassageScreen:OnUpdate(dt)
    if self.reason ~= GetReason(self.data) then
        self:RefreshReason()
    end
end

function PassageScreen:Close()
    TheFrontEnd:PopScreen(self)
end

function PassageScreen:OnControl(control, down)
    if PassageScreen._base.OnControl(self, control, down) then
        return true
    end
    if not down and control == CONTROL_CANCEL then
        self:Close()
        return true
    end
end

return PassageScreen
