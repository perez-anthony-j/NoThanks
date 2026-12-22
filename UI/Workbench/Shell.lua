local addonName, ns = ...
local Workbench, Storage = ns.Workbench, ns.Storage
local Theme, Kit = Workbench.Theme, Workbench.Kit

local FRAME_NAME = "NoThanksWorkbench"
local ART = "Interface\\AddOns\\NoThanks\\Media\\header.tga"
local WIDTH = 784
local HEIGHT = 512
local BASE_SCALE = 1.2
local HEADER = 45
local PAD = 13
local ART_WIDTH = 448
local ART_BOTTOM = 102 / 128
local GRADIENT_START = 0.45
local WORDMARK_LEFT = 16
local WORDMARK_GAP = 22
local TAB_PAD = 13
local COUNT_GAP = 6
local CLOSE_SIZE = 24
local CLOSE_INSET = 10
local ORDER = { "loot", "blacklist", "rules", "log", "options" }
local COUNTS = {
    loot = function() return ns.UI.List.TabTotal("loot") end,
    blacklist = function() return ns.UI.List.TabTotal("blacklist") end,
    rules = function() return #Storage.Rules() end,
    log = function() return #Storage.Log() end,
}

--- Layout sizes shared by the pages, in UI units: the page area's width and height, the gap
--- between a page's columns, and the width of the side panel on Loot, Blacklist and Rules.
Workbench.Metrics = {
    width = WIDTH - 2 - PAD * 2,
    height = HEIGHT - 2 - HEADER - PAD * 2,
    gap = PAD,
    side = 230,
}

local pages, tabs = {}, {}
local frame, body
local current = "loot"

local function leavePage()
    Kit.CloseDialog()
    local leave = pages[current].leave
    if leave then leave() end
end

local function showPage(key)
    current = key
    local page = pages[key]
    if not page.frame then
        page.frame = CreateFrame("Frame", nil, body)
        page.frame:SetAllPoints(body)
        page.build(page.frame)
    end
    for name, other in pairs(pages) do
        if other.frame then other.frame:SetShown(name == key) end
    end
    Workbench.Refresh()
end

local function createTab(header, key)
    local tab = CreateFrame("Button", nil, header)
    tab:SetHeight(HEADER)
    tab.label = Kit.Text(tab, "heading", "secondary")
    tab.label:SetPoint("LEFT", tab, "LEFT", TAB_PAD, 0)
    tab.label:SetText(ns.L["TAB_" .. key:upper()]:upper())
    tab.count = Kit.Text(tab, "label", "muted")
    tab.count:SetPoint("LEFT", tab.label, "RIGHT", COUNT_GAP, 0)
    local underline = tab:CreateTexture(nil, "ARTWORK")
    underline:SetHeight(2)
    underline:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 0, 0)
    underline:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", 0, 0)
    Theme.Bind(underline, "accent")
    local function paint()
        local active = key == current
        underline:SetShown(active)
        Theme.Bind(tab.label, active and "white" or (tab.hover and "text" or "secondary"))
        Theme.Bind(tab.count, active and "accent" or "muted")
    end
    function tab:Refresh()
        local width = TAB_PAD * 2 + math.ceil(self.label:GetStringWidth())
        if COUNTS[key] then
            self.count:SetText(tostring(COUNTS[key]()))
            width = width + COUNT_GAP + math.ceil(self.count:GetStringWidth())
        end
        self:SetWidth(width)
        paint()
    end
    local function leave(self)
        self.hover = false
        paint()
    end
    tab:SetScript("OnEnter", function(self) self.hover = true; paint() end)
    tab:SetScript("OnLeave", leave)
    tab:SetScript("OnHide", leave)
    tab:SetScript("OnClick", function()
        leavePage()
        showPage(key)
    end)
    return tab
end

local function buildHeader()
    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
    header:SetHeight(HEADER)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() frame:StartMoving() end)
    header:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
    Kit.Fill(header, "header")
    Kit.Rule(header, "BOTTOM", "hairline")

    local gradient = header:CreateTexture(nil, "BACKGROUND", nil, 1)
    gradient:SetPoint("TOPLEFT", header, "TOPLEFT", math.floor((WIDTH - 2) * GRADIENT_START), 0)
    gradient:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 0)
    gradient:SetColorTexture(1, 1, 1, 1)
    Theme.Register(function(palette)
        local from, to = palette.header, palette.tint
        gradient:SetGradient("HORIZONTAL",
            CreateColor(from[1], from[2], from[3], 1), CreateColor(to[1], to[2], to[3], 1))
    end)

    local art = header:CreateTexture(nil, "BACKGROUND", nil, 2)
    art:SetTexture(ART)
    art:SetTexCoord(0, 1, 0, ART_BOTTOM)
    art:SetSize(ART_WIDTH, HEADER)
    art:SetPoint("TOPRIGHT", header, "TOPRIGHT", 0, 0)

    local wordmark = Kit.Text(header, "wordmark", "text")
    wordmark:SetPoint("LEFT", header, "LEFT", WORDMARK_LEFT, 0)
    wordmark:SetText("NO THANKS")
    local bang = Kit.Text(header, "wordmark", "accent")
    bang:SetPoint("LEFT", wordmark, "RIGHT", 0, 0)
    bang:SetText("!")

    local anchor, gap = bang, WORDMARK_GAP
    for _, key in ipairs(ORDER) do
        local tab = createTab(header, key)
        tab:SetPoint("LEFT", anchor, "RIGHT", gap, 0)
        tabs[key] = tab
        anchor, gap = tab, 0
    end

    local close = Kit.IconButton(header, "close", function() frame:Hide() end, CLOSE_SIZE)
    close:SetPoint("RIGHT", header, "RIGHT", -CLOSE_INSET, 0)
    Kit.Fill(close, "header")
end

local function build()
    frame = CreateFrame("Frame", FRAME_NAME, UIParent)
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetPoint("CENTER")
    frame:SetScale(BASE_SCALE * Storage.account.windowScale)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:Hide()
    Kit.Fill(frame, "ground")
    Kit.Edge(frame, "frame")
    tinsert(UISpecialFrames, FRAME_NAME)

    buildHeader()
    body = CreateFrame("Frame", nil, frame)
    body:SetPoint("TOPLEFT", frame, "TOPLEFT", 1 + PAD, -(1 + HEADER + PAD))
    body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -(1 + PAD), 1 + PAD)

    frame:SetScript("OnShow", function()
        if frame:GetScale() ~= BASE_SCALE * Storage.account.windowScale then
            Workbench.SetScale(Storage.account.windowScale)
        end
        showPage(current)
    end)
end

--- Registers a page. A page file calls this once when it loads.
--- @param key string "loot", "blacklist", "rules", "log" or "options"
--- @param page table { build = fun(parent), refresh = fun(), leave = fun()|nil }. build runs
---   once, the first time the page is shown; parent fills the area under the header inside its
---   padding, see Workbench.Metrics for its size. refresh runs after build, and then on every
---   Workbench.Refresh while the page is the visible one. leave runs on the current page each
---   time the player clicks a tab, including the tab already showing, and each time
---   Workbench.Open is called. It does not run when the window is closed, or shown again by
---   Workbench.Toggle. It can run before build.
function Workbench.RegisterPage(key, page)
    pages[key] = page
end

--- Updates the tab counts and the visible page. Does nothing while the window is closed.
--- Pages call this after changing saved data.
function Workbench.Refresh()
    if not frame or not frame:IsShown() then return end
    for _, key in ipairs(ORDER) do tabs[key]:Refresh() end
    pages[current].refresh()
end

--- Shows the window if it is hidden and hides it if it is shown.
function Workbench.Toggle()
    if not frame then build() end
    frame:SetShown(not frame:IsShown())
end

--- Shows the window on the given tab, after running the current page's leave.
--- @param tab string "loot", "blacklist", "rules", "log" or "options"
function Workbench.Open(tab)
    if not frame then build() end
    leavePage()
    if frame:IsShown() then
        showPage(tab)
    else
        current = tab
        frame:Show()
    end
end

--- Hides the window.
function Workbench.Hide()
    if frame then frame:Hide() end
end

--- Saves the window scale and applies it, keeping the window's centre where it is. The window
--- applies the saved scale this way each time it is shown. The frame is drawn at 1.2 times the
--- saved scale, so 100% is 941 by 614 screen units.
--- @param value number scale, 1 is 100%
function Workbench.SetScale(value)
    Storage.account.windowScale = value
    if not frame then return end
    local x, y = frame:GetCenter()
    local previous, scale = frame:GetScale(), BASE_SCALE * value
    frame:SetScale(scale)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * previous / scale, y * previous / scale)
end
