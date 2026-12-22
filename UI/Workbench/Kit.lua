local addonName, ns = ...
local Workbench = ns.Workbench
local Theme, Kit = Workbench.Theme, Workbench.Kit

local FONT_PATH = "Interface\\AddOns\\NoThanks\\Media\\Fonts\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local LENS = "Interface\\Common\\UI-Searchbox-Icon"
local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local WINDOW_NAME = Workbench.FRAME_NAME
local DIALOG_NAME = "NoThanksWorkbenchDialog"
local SORT_ROWS = 4
local SORT_GAP = 5
local TOAST_HOLD = 5.5
local TOAST_GAP = 8
local TOAST_WIDTH = 300
local TOAST_BADGE = 20
local TOAST_CLOSE = 20
local TOAST_BAR = 2
local TOAST_FADE = 0.5
local TOAST_PAD = 12
local TOAST_HEIGHT = 50
local TOAST_INSET = 16
local TOAST_LEVEL = 60

local FONTS = {
    body = { "Barlow-Regular", 11 },
    small = { "Barlow-Regular", 10 },
    medium = { "Barlow-Medium", 11 },
    strong = { "Barlow-Medium", 12 },
    label = { "BarlowCondensed-SemiBold", 11 },
    heading = { "BarlowCondensed-SemiBold", 14 },
    title = { "BarlowCondensed-SemiBold", 18 },
    button = { "BarlowCondensed-Bold", 13 },
    wordmark = { "BarlowCondensed-Bold", 19 },
}

local GAME_FONT_LOCALES = { ruRU = true, koKR = true, zhCN = true, zhTW = true }

local CONTROL = 24
local DISABLED_ALPHA = 0.4
local EDGES = {
    { "TOPLEFT", "TOPRIGHT", 0 },
    { "BOTTOMLEFT", "BOTTOMRIGHT", 0 },
    { "TOPLEFT", "BOTTOMLEFT", 1 },
    { "TOPRIGHT", "BOTTOMRIGHT", 1 },
}
local GLYPHS = {
    up = { { -3, -1.5, 0, 1.5 }, { 0, 1.5, 3, -1.5 } },
    down = { { -3, 1.5, 0, -1.5 }, { 0, -1.5, 3, 1.5 } },
    close = { { -3, -3, 3, 3 }, { -3, 3, 3, -3 } },
    check = { { -4, 0, -1.5, -3 }, { -1.5, -3, 4, 3 } },
}
local GLYPH_THICKNESS = 1.5
local BUTTON_STYLES = {
    primary = { fill = "accent", ink = "onAccent", font = "button", caps = true, glow = 0.15 },
    outline = { edge = "accent", ink = "accent", font = "button", caps = true, glow = 0.06 },
    accent = { edge = "accent", ink = "accent", font = "body", glow = 0.06 },
    plain = { edge = "hairline", ink = "text", font = "body", glow = 0.06 },
    danger = { edge = "badEdge", ink = "bad", font = "body", glow = 0.06 },
    link = { ink = "secondary", lit = "accent", font = "body", glow = 0 },
    solid = { fill = "accent", ink = "onAccent", font = "body", glow = 0.15 },
}
local BUTTON_PAD = 11
local ICON_BUTTON = 21
local SWITCH_WIDTH = 27
local SWITCH_HEIGHT = 14
local SWITCH_KNOB = 10
local CHECK = 12
local SEGMENT_PAD = 10
local LARGE_SWATCH = 20
local DROP_ROWS = 10
local DROP_ROW = 20
local SCROLL_WIDTH = 6
local SCROLL_THUMB = 18
local SCROLL_GUTTER = 10
local WHEEL_STEP = 28
local FIELD_INSET = 8
local SEARCH_INSET = 24
local SLIDER_VALUE = 42
local SLIDER_THUMB = 11
local ROW_HEIGHT = 29
local HEADER_HEIGHT = 26
local CELL_PAD = 10
local CHECK_SPAN = 24
local ICON_GAP = 8
local CARD_HEADING = 27
local CARD_PAD = 11
local SETTING_MIN = 38
local SETTING_GAP = 13
local STAT_HEIGHT = 27
local DIALOG_WIDTH = 360
local DIALOG_PAD = 16
local DIALOG_GAP = 8
local DIALOG_FOOT = 16
local DIALOG_LEVEL = 100
local DIALOG_VARIANTS = { primary = "solid", danger = "danger" }
local SCRIM_ALPHA = 0.8
local MINUTE_SPAN = 60
local HOUR_SPAN = 60 * 60
local DAY_SPAN = 24 * 60 * 60
local ITEM_DELAY = 0.3
local TOOLTIP_ROOM = 320
local TOOLTIP_GAP = 4

local Coins = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString)
    or GetCoinTextureString or ns.Money

--- Sizes of the kit's own widgets, in UI units, for a page that lays its content out against
--- them: the height of a button, field, dropdown or segmented group; the width of the scroll bar
--- gutter on the right of a Kit.Scroller and a Kit.Table; the inset of a card's heading and of a
--- Kit.SettingRow from the card's sides; and the padding on each side of a Kit.Table cell.
Kit.Metrics = {
    control = CONTROL,
    gutter = SCROLL_GUTTER,
    cardPad = CARD_PAD,
    cellPad = CELL_PAD,
}

local fonts = { item = GameFontHighlightSmall, itemLarge = GameFontHighlightLarge }
local gameFont = GAME_FONT_LOCALES[GetLocale()]
for style, spec in pairs(FONTS) do
    local font = CreateFont("NoThanksWorkbenchFont_" .. style)
    font:SetFont(gameFont and STANDARD_TEXT_FONT or FONT_PATH .. spec[1] .. ".ttf", spec[2], "")
    fonts[style] = font
end

--- Keeps frame.hover true while the mouse is over a frame and calls paint each time it changes.
--- The flag also clears when the frame is hidden. This sets the frame's OnEnter, OnLeave and
--- OnHide scripts, so call it before Kit.Tooltip.
--- @param frame table frame that receives mouse events
--- @param paint fun() redraws the widget from frame.hover
function Kit.Hoverable(frame, paint)
    frame:SetScript("OnEnter", function(self)
        self.hover = true
        paint()
    end)
    local function leave(self)
        self.hover = false
        paint()
    end
    frame:SetScript("OnLeave", leave)
    frame:SetScript("OnHide", leave)
end

local function tinted(frame, layer)
    local texture = frame:CreateTexture(nil, layer)
    texture:SetTexture(WHITE)
    texture.tinted = true
    return texture
end

local function rounded(frame, texture, size, point)
    local mask = frame:CreateMaskTexture()
    mask:SetTexture(ROUND, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetSize(size, size)
    mask:SetPoint(point, texture, point)
    texture:AddMaskTexture(mask)
end

local function glyph(frame, name, point, x, y)
    local lines = {}
    for index, spec in ipairs(GLYPHS[name]) do
        local line = frame:CreateLine(nil, "OVERLAY")
        line:SetThickness(GLYPH_THICKNESS)
        line:SetStartPoint(point, frame, x + spec[1], y + spec[2])
        line:SetEndPoint(point, frame, x + spec[3], y + spec[4])
        lines[index] = line
    end
    return lines
end

local function ink(regions, role, alpha)
    for _, region in ipairs(regions) do Theme.Bind(region, role, alpha) end
end

local function dim(frame)
    frame:SetAlpha(frame:IsEnabled() and 1 or DISABLED_ALPHA)
end

--- Creates a font string in one of the Workbench fonts, left-aligned, on one line, colored by role.
--- Styles: body (Barlow 11), small (Barlow 10), medium (Barlow Medium 11), strong (Barlow Medium
--- 12), label (Barlow Condensed SemiBold 11), heading (14), title (18), button (Barlow Condensed
--- Bold 13), wordmark (19), item and itemLarge (the game font).
--- Barlow has Latin letters only. Use item or itemLarge for item names, rule labels and names the
--- player typed. On Russian, Korean and Chinese clients every Barlow style uses the game's
--- standard font at the same size.
--- Condensed styles are meant for upper-case text; pass the text already upper-cased.
--- Give the string a width, or two horizontal anchors, when it sits beside another widget. Call
--- SetWordWrap(true) on it for a paragraph. Recolor it with Theme.Bind or Theme.Quality.
--- @param parent table frame that owns the string
--- @param style string|nil font style, default "body"
--- @param role string|nil color role, default "text"
--- @return table fontString
function Kit.Text(parent, style, role)
    local text = parent:CreateFontString(nil, "OVERLAY")
    text:SetFontObject(fonts[style or "body"])
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    Theme.Bind(text, role or "text")
    return text
end

--- Covers a frame with a flat color.
--- @param frame table frame to cover
--- @param role string color role
--- @param alpha number|nil overrides the role's own alpha
--- @param layer string|nil draw layer, default "BACKGROUND"
--- @return table texture
function Kit.Fill(frame, role, alpha, layer)
    local texture = frame:CreateTexture(nil, layer or "BACKGROUND")
    texture:SetAllPoints(frame)
    Theme.Bind(texture, role, alpha)
    return texture
end

--- Draws a border inside a frame's edges.
--- @param frame table frame to outline
--- @param role string|nil color role, default "hairline"
--- @param alpha number|nil overrides the role's own alpha
--- @param thickness number|nil default 1
--- @return table edge with edge:Set(role, alpha) and edge:SetQuality(quality)
function Kit.Edge(frame, role, alpha, thickness)
    thickness = thickness or 1
    local textures = {}
    for index, spec in ipairs(EDGES) do
        local texture = frame:CreateTexture(nil, "BORDER")
        texture:SetPoint(spec[1], frame, spec[1], 0, -spec[3] * thickness)
        texture:SetPoint(spec[2], frame, spec[2], 0, spec[3] * thickness)
        if spec[3] == 1 then texture:SetWidth(thickness) else texture:SetHeight(thickness) end
        textures[index] = texture
    end
    local edge = {}
    function edge:Set(newRole, newAlpha)
        ink(textures, newRole, newAlpha)
    end
    function edge:SetQuality(quality)
        for _, texture in ipairs(textures) do Theme.Quality(texture, quality) end
    end
    edge:Set(role or "hairline", alpha)
    return edge
end

--- Draws a horizontal line along the top or bottom of a frame.
--- @param frame table frame to draw on
--- @param side string "TOP" or "BOTTOM"
--- @param role string|nil color role, default "hairline"
--- @param alpha number|nil overrides the role's own alpha
--- @return table texture
function Kit.Rule(frame, side, role, alpha)
    local texture = frame:CreateTexture(nil, "BORDER")
    texture:SetPoint(side .. "LEFT", frame, side .. "LEFT", 0, 0)
    texture:SetPoint(side .. "RIGHT", frame, side .. "RIGHT", 0, 0)
    texture:SetHeight(1)
    Theme.Bind(texture, role or "hairline", alpha)
    return texture
end

--- Shows a tooltip while the mouse is over a frame. The frame must receive mouse events.
--- Attach it after the widget is created; it hooks the scripts the widget already has.
--- @param frame table frame to hook
--- @param source string|fun(frame: table): string|nil, ... the title, or a function returning the
---   title and any number of further lines. A nil title shows no tooltip.
--- @param anchor string|nil GameTooltip anchor, default "ANCHOR_TOP"
function Kit.Tooltip(frame, source, anchor)
    frame:HookScript("OnEnter", function(self)
        local lines = { source }
        if type(source) == "function" then lines = { source(self) } end
        if not lines[1] then return end
        GameTooltip:SetOwner(self, anchor or "ANCHOR_TOP")
        GameTooltip:SetText(lines[1], 1, 1, 1, 1, true)
        local r, g, b = Theme.Color("secondary")
        for index = 2, #lines do GameTooltip:AddLine(lines[index], r, g, b, true) end
        GameTooltip:Show()
    end)
    local function hide(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end
    frame:HookScript("OnLeave", hide)
    frame:HookScript("OnHide", hide)
end

local placement = {}

local function placeComparisons()
    if not GameTooltip:IsShown() or GameTooltip:GetOwner() ~= placement.owner then return end
    local near, far, gap = "TOPLEFT", "TOPRIGHT", TOOLTIP_GAP
    if placement.leftward then near, far, gap = far, near, -gap end
    local previous = GameTooltip
    for _, compare in ipairs({ ShoppingTooltip1, ShoppingTooltip2 }) do
        if compare:IsShown() then
            compare:ClearAllPoints()
            compare:SetPoint(near, previous, far, gap, 0)
            previous = compare
        end
    end
end

if GameTooltip_ShowCompareItem then
    hooksecurefunc("GameTooltip_ShowCompareItem", placeComparisons)
end
if TooltipComparisonManager and TooltipComparisonManager.AnchorShoppingTooltips then
    hooksecurefunc(TooltipComparisonManager, "AnchorShoppingTooltips", placeComparisons)
end

--- Shows an item's game tooltip beside the Workbench window instead of over it: the tooltip's
--- top left corner sits 4 to the right of the window's top right corner. When the screen has
--- less than 320 free to the right of the window and more free to its left, the tooltip goes on
--- the left, its top right corner against the window's top left corner. Item comparison
--- tooltips line up beyond it, away from the window. The caller may add
--- lines, then calls GameTooltip:Show(). Hide it while GameTooltip:IsOwned(owner).
--- @param owner table the hovered frame
--- @param link string item link, or "item:" and the item's ID
function Kit.ItemTooltip(owner, link)
    local window = _G[WINDOW_NAME]
    local scale = GameTooltip:GetEffectiveScale()
    local unit = window:GetEffectiveScale() / scale
    local left = window:GetLeft() * unit
    local right = UIParent:GetRight() * UIParent:GetEffectiveScale() / scale
        - window:GetRight() * unit
    placement.owner = owner
    placement.leftward = right < TOOLTIP_ROOM and left > right
    GameTooltip:SetOwner(owner, "ANCHOR_NONE")
    if placement.leftward then
        GameTooltip:SetPoint("TOPRIGHT", window, "TOPLEFT", -TOOLTIP_GAP, 0)
    else
        GameTooltip:SetPoint("TOPLEFT", window, "TOPRIGHT", TOOLTIP_GAP, 0)
    end
    GameTooltip:SetHyperlink(link)
    placeComparisons()
end

--- Refreshes the window when the game delivers data for an item a page drew without its name.
--- Each refresh, the page calls watch:Reset() and then watch:Await(itemID) for every item whose
--- name ns.ItemInfo did not return. When the data for an awaited item arrives, the window
--- refreshes once, 0.3 seconds later, if the page is visible. An item is awaited once: after its
--- data has arrived, Await ignores it, so an item the game cannot resolve does not keep the page
--- refreshing.
--- @param frame table the page's frame
--- @return table watch with watch:Reset() and watch:Await(itemID)
function Kit.ItemWatch(frame)
    local waiting, retried, queued = {}, {}, false
    local watch = CreateFrame("Frame")
    watch:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    watch:SetScript("OnEvent", function(_, _, itemID)
        if not waiting[itemID] then return end
        waiting[itemID] = nil
        retried[itemID] = true
        if queued then return end
        queued = true
        C_Timer.After(ITEM_DELAY, function()
            queued = false
            if frame:IsVisible() then Workbench.Refresh() end
        end)
    end)
    function watch:Reset()
        wipe(waiting)
    end
    function watch:Await(itemID)
        if not retried[itemID] then waiting[itemID] = true end
    end
    return watch
end

--- Formats a count with the singular or plural form of a phrase.
--- @param key string catalog key prefix; key .. "_ONE" is the text for 1 and key .. "_MANY" is
---   the format for any other count
--- @param count number
--- @return string text
function Kit.Count(key, count)
    if count == 1 then return ns.L[key .. "_ONE"] end
    return string.format(ns.L[key .. "_MANY"], count)
end

--- Formats an amount of copper the way the price columns show it.
--- @param copper number|nil amount; nil means the price is not known
--- @return string text coins, or the "No sell price" / "No data" label
--- @return string role "text" for a price, "muted" for a label
function Kit.Money(copper)
    if type(copper) ~= "number" then return ns.L.PRICE_UNKNOWN, "muted" end
    if copper <= 0 then return ns.L.PRICE_NONE, "muted" end
    return Coins(copper), "text"
end

--- Names what was done with an item, the way the log shows it.
--- @param action string "destroy", "flag" or "skip"
--- @return string text "Destroyed", "Flagged" or "Skipped"
--- @return string role color role of the text
function Kit.Outcome(action)
    if action == "destroy" then return ns.L.RULE_ACTION_DESTROY, "bad" end
    if action == "flag" then return ns.L.RULE_ACTION_FLAG, "secondary" end
    return ns.L.RULE_ACTION_SKIP, "text"
end

--- Formats a timestamp as the time elapsed since then ("just now", "5m ago", "3h ago", "2d ago").
--- @param at number value of time() when the event happened
--- @return string text
function Kit.Ago(at)
    local span = time() - at
    if span < MINUTE_SPAN then return ns.L.AGO_NOW end
    if span < HOUR_SPAN then
        return string.format(ns.L.AGO_MINUTES, math.floor(span / MINUTE_SPAN))
    end
    if span < DAY_SPAN then
        return string.format(ns.L.AGO_HOURS, math.floor(span / HOUR_SPAN))
    end
    return string.format(ns.L.AGO_DAYS, math.floor(span / DAY_SPAN))
end

--- Creates a text button, 24 high.
--- Variants: "primary" (accent fill, upper-case condensed label), "outline" (accent border,
--- upper-case condensed label), "accent" (accent border, body font), "plain" (hairline border),
--- "danger" (red border and label), "link" (no border, secondary text that turns accent on hover),
--- "solid" (accent fill, body font; the main button of a Kit.Dialog, where it sits beside a
--- "plain" button).
--- The button sizes itself to its label unless a width is given. Call SetHeight(29) for the large
--- side-panel size. A disabled button still fires OnEnter, so Kit.Tooltip can explain why.
--- @param parent table
--- @param label string
--- @param onClick fun(self: table, mouseButton: string)
--- @param variant string|nil default "plain"
--- @param width number|nil fixed width; nil fits the label
--- @return table button with button:SetText(text), button:SetEnabled(enabled) and button.label
function Kit.Button(parent, label, onClick, variant, width)
    local style = BUTTON_STYLES[variant or "plain"]
    local button = CreateFrame("Button", nil, parent)
    button:SetHeight(CONTROL)
    button:SetMotionScriptsWhileDisabled(true)
    if style.fill then Kit.Fill(button, style.fill) end
    if style.edge then Kit.Edge(button, style.edge) end
    local glow = Kit.Fill(button, "white", style.glow, "ARTWORK")
    button.label = Kit.Text(button, style.font, style.ink)
    button.label:SetPoint("CENTER")
    button.label:SetJustifyH("CENTER")
    if width then
        button:SetWidth(width)
        button.label:SetWidth(width - BUTTON_PAD)
    end
    local function paint()
        local lit = button.hover == true and button:IsEnabled()
        glow:SetShown(lit)
        if style.lit then Theme.Bind(button.label, lit and style.lit or style.ink) end
        dim(button)
    end
    function button:SetText(value)
        self.label:SetText(style.caps and value:upper() or value)
        if not width then
            self:SetWidth(math.ceil(self.label:GetStringWidth()) + BUTTON_PAD * 2)
        end
    end
    function button:SetEnabled(enabled)
        if enabled then self:Enable() else self:Disable() end
        paint()
    end
    Kit.Hoverable(button, paint)
    button:SetScript("OnClick", onClick)
    button:SetText(label)
    paint()
    return button
end

--- Creates a square button that shows a drawn icon instead of a label.
--- @param parent table
--- @param icon string "up", "down" or "close"
--- @param onClick fun(self: table, mouseButton: string)
--- @param size number|nil side length, default 21
--- @return table button with button:SetEnabled(enabled)
function Kit.IconButton(parent, icon, onClick, size)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(size or ICON_BUTTON, size or ICON_BUTTON)
    button:SetMotionScriptsWhileDisabled(true)
    Kit.Edge(button, "hairline")
    local glow = Kit.Fill(button, "hover", nil, "ARTWORK")
    local lines = glyph(button, icon, "CENTER", 0, 0)
    local function paint()
        local lit = button.hover == true and button:IsEnabled()
        glow:SetShown(lit)
        ink(lines, lit and "white" or "secondary")
        dim(button)
    end
    function button:SetEnabled(enabled)
        if enabled then self:Enable() else self:Disable() end
        paint()
    end
    Kit.Hoverable(button, paint)
    button:SetScript("OnClick", onClick)
    paint()
    return button
end

--- Creates a pill toggle, 27 by 14. It has no label; put it in a Kit.SettingRow or add Kit.Tooltip.
--- @param parent table
--- @param getter fun(): boolean current state
--- @param setter fun(on: boolean) called with the new state on click
--- @return table button with button:Refresh() and button:SetEnabled(enabled)
function Kit.Switch(parent, getter, setter)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(SWITCH_WIDTH, SWITCH_HEIGHT)
    local half = SWITCH_HEIGHT / 2
    local left = tinted(button, "ARTWORK")
    left:SetSize(half, SWITCH_HEIGHT)
    left:SetPoint("LEFT", button, "LEFT", 0, 0)
    rounded(button, left, SWITCH_HEIGHT, "LEFT")
    local right = tinted(button, "ARTWORK")
    right:SetSize(half, SWITCH_HEIGHT)
    right:SetPoint("RIGHT", button, "RIGHT", 0, 0)
    rounded(button, right, SWITCH_HEIGHT, "RIGHT")
    local middle = tinted(button, "ARTWORK")
    middle:SetPoint("TOPLEFT", left, "TOPRIGHT", 0, 0)
    middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT", 0, 0)
    local pill = { left, middle, right }
    local knob = tinted(button, "OVERLAY")
    knob:SetSize(SWITCH_KNOB, SWITCH_KNOB)
    rounded(button, knob, SWITCH_KNOB, "CENTER")
    function button:Refresh()
        knob:ClearAllPoints()
        if getter() then
            ink(pill, "accent")
            knob:SetPoint("RIGHT", self, "RIGHT", -2, 0)
            Theme.Bind(knob, "white")
        else
            ink(pill, "track")
            knob:SetPoint("LEFT", self, "LEFT", 2, 0)
            Theme.Bind(knob, "secondary")
        end
        dim(self)
    end
    function button:SetEnabled(enabled)
        if enabled then self:Enable() else self:Disable() end
        self:Refresh()
    end
    button:SetScript("OnClick", function(self)
        setter(not getter())
        self:Refresh()
    end)
    button:Refresh()
    return button
end

--- Creates a square checkbox. It does not change any state itself; onClick does that, then the
--- owner calls check:Refresh().
--- @param parent table
--- @param getter fun(): boolean whether the box is ticked
--- @param onClick fun(self: table)
--- @return table button with button:Refresh()
function Kit.Check(parent, getter, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(CHECK, CHECK)
    Kit.Fill(button, "header")
    local edge = Kit.Edge(button, "hairline")
    local mark = button:CreateTexture(nil, "ARTWORK")
    mark:SetPoint("TOPLEFT", button, "TOPLEFT", 3, -3)
    mark:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -3, 3)
    Theme.Bind(mark, "accent")
    function button:Refresh()
        mark:SetShown(getter() and true or false)
    end
    Kit.Hoverable(button, function() edge:Set(button.hover and "accent" or "hairline") end)
    button:SetScript("OnClick", onClick)
    button:Refresh()
    return button
end

--- Creates a row of mutually exclusive segments, 24 high. The group's width is the sum of its
--- segments and is final when this returns.
--- @param parent table
--- @param choices table list of { value = any, label = string }
--- @param getter fun(): any the current value
--- @param setter fun(value: any) called when a segment is clicked
--- @param segmentWidth number|nil the same width for every segment; nil fits each label
--- @param tooltip string|nil shown over every segment
--- @return table frame with frame:Refresh()
function Kit.Segmented(parent, choices, getter, setter, segmentWidth, tooltip)
    local group = CreateFrame("Frame", nil, parent)
    group:SetHeight(CONTROL)
    Kit.Edge(group, "hairline")
    local segments = {}
    local function paint()
        local current = getter()
        for _, segment in ipairs(segments) do
            local on = current == segment.value
            segment.wash:SetShown(on)
            Theme.Bind(segment.label, on and "white" or (segment.hover and "text" or "secondary"))
        end
    end
    local x = 1
    for index, choice in ipairs(choices) do
        local segment = CreateFrame("Button", nil, group)
        segment.value = choice.value
        segment.label = Kit.Text(segment, "body", "secondary")
        segment.label:SetText(choice.label)
        segment.label:SetPoint("CENTER")
        local width = segmentWidth or math.ceil(segment.label:GetStringWidth()) + SEGMENT_PAD * 2
        segment:SetSize(width, CONTROL - 2)
        segment:SetPoint("TOPLEFT", group, "TOPLEFT", x, -1)
        x = x + width
        segment.wash = Kit.Fill(segment, "wash")
        Kit.Hoverable(segment, paint)
        segment:SetScript("OnClick", function(self)
            setter(self.value)
            paint()
        end)
        if tooltip then Kit.Tooltip(segment, tooltip) end
        segments[index] = segment
    end
    group:SetWidth(x + 1)
    function group:Refresh()
        paint()
    end
    paint()
    return group
end

--- Creates a scroll bar, 6 wide. The caller anchors its top and bottom; it hides itself when
--- everything fits. Dragging the thumb keeps the grab point; a click on the track jumps there
--- and continues as a drag.
--- @param parent table
--- @param onScroll fun(fraction: number) called with 0 at the top and 1 at the bottom
--- @return table frame with frame:Paint(visible, total, position), all three in the same unit
---   (rows or pixels): how much is visible, how much exists, and how far it is scrolled.
function Kit.ScrollBar(parent, onScroll)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetWidth(SCROLL_WIDTH)
    bar:EnableMouse(true)
    Kit.Fill(bar, "white", 0.05)
    local thumb = bar:CreateTexture(nil, "OVERLAY")
    thumb:SetWidth(SCROLL_WIDTH)
    Theme.Bind(thumb, "accent", 0.6)
    bar:Hide()

    local height, top, grab = 0, 0, 0
    local function cursorDepth()
        local _, y = GetCursorPosition()
        return bar:GetTop() - y / bar:GetEffectiveScale()
    end
    local function follow()
        if not IsMouseButtonDown("LeftButton") then
            bar:SetScript("OnUpdate", nil)
            return
        end
        onScroll(math.max(0, math.min(1, (cursorDepth() - grab) / (bar:GetHeight() - height))))
    end
    bar:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        grab = cursorDepth() - top
        if grab < 0 or grab > height then
            grab = height / 2
            follow()
        end
        bar:SetScript("OnUpdate", follow)
    end)
    function bar:Paint(visible, total, position)
        if total <= visible then
            self:Hide()
            return
        end
        local span = self:GetHeight()
        height = math.max(SCROLL_THUMB, math.floor(span * visible / total))
        top = (span - height) * position / (total - visible)
        thumb:SetHeight(height)
        thumb:SetPoint("TOPRIGHT", self, "TOPRIGHT", 0, -math.floor(top))
        self:Show()
    end
    return bar
end

--- Creates a dropdown, 24 high. Its list opens on UIParent above everything else, matches the
--- button's scale, scrolls past ten rows and closes when the button is hidden.
--- @param parent table
--- @param width number
--- @param choices table|fun(): table list of { value = any, label = string }, or a function
---   returning one; a function is called every time the list opens or the button refreshes
--- @param getter fun(): any the current value
--- @param setter fun(value: any) called when a row is chosen
--- @return table button with button:Refresh(), button:SetEnabled(enabled) and button.label
function Kit.Dropdown(parent, width, choices, getter, setter)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, CONTROL)
    Kit.Fill(button, "header")
    local edge = Kit.Edge(button, "hairline")
    button.label = Kit.Text(button, "body", "text")
    button.label:SetPoint("LEFT", button, "LEFT", FIELD_INSET, 0)
    button.label:SetPoint("RIGHT", button, "RIGHT", -20, 0)
    ink(glyph(button, "down", "RIGHT", -11, 0), "secondary")

    local shield = CreateFrame("Button", nil, UIParent)
    shield:SetAllPoints(UIParent)
    shield:SetFrameStrata("FULLSCREEN_DIALOG")
    shield:RegisterForClicks("AnyUp")
    shield:Hide()

    local panel = CreateFrame("Frame", nil, UIParent)
    panel:SetSize(width, DROP_ROW + 2)
    panel:SetFrameStrata("FULLSCREEN_DIALOG")
    panel:SetFrameLevel(shield:GetFrameLevel() + 10)
    panel:EnableMouse(true)
    panel:EnableMouseWheel(true)
    Kit.Fill(panel, "header")
    Kit.Edge(panel, "frame")
    panel:Hide()
    panel:SetScript("OnHide", function()
        shield:Hide()
        button:Refresh()
    end)
    local function close() panel:Hide() end
    shield:SetScript("OnClick", close)

    local function options()
        if type(choices) == "function" then return choices() end
        return choices
    end

    local rows, list, offset = {}, {}, 0
    local function dropRow(index)
        local row = rows[index]
        if row then return row end
        row = CreateFrame("Button", nil, panel)
        row:SetHeight(DROP_ROW)
        row:SetPoint("TOPLEFT", panel, "TOPLEFT", 1, -(index - 1) * DROP_ROW - 1)
        row:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -1, -(index - 1) * DROP_ROW - 1)
        row.glow = Kit.Fill(row, "hover")
        row.label = Kit.Text(row, "body", "text")
        row.label:SetPoint("LEFT", row, "LEFT", FIELD_INSET, 0)
        row.label:SetPoint("RIGHT", row, "RIGHT", -SCROLL_GUTTER, 0)
        function row:Refresh()
            self.glow:SetShown(self.hover and true or false)
            Theme.Bind(self.label, self.chosen and "accent" or (self.hover and "white" or "text"))
        end
        Kit.Hoverable(row, function() row:Refresh() end)
        row:SetScript("OnClick", function(self)
            close()
            setter(self.value)
            button:Refresh()
        end)
        rows[index] = row
        return row
    end

    local bar
    local function paint()
        local total = #list
        local shown = math.min(total, DROP_ROWS)
        offset = math.max(0, math.min(offset, total - shown))
        local current = getter()
        for index = 1, shown do
            local choice = list[index + offset]
            local row = dropRow(index)
            row.value = choice.value
            row.chosen = choice.value == current
            row.label:SetText(choice.label)
            row:Refresh()
            row:Show()
        end
        for index = shown + 1, #rows do rows[index]:Hide() end
        panel:SetHeight(shown * DROP_ROW + 2)
        bar:Paint(shown, total, offset)
    end
    bar = Kit.ScrollBar(panel, function(fraction)
        local target = math.floor(fraction * (#list - DROP_ROWS) + 0.5)
        if target == offset then return end
        offset = target
        paint()
    end)
    bar:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -2, -2)
    bar:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -2, 2)
    bar:SetFrameLevel(panel:GetFrameLevel() + 5)
    panel:SetScript("OnMouseWheel", function(_, delta)
        offset = offset - delta
        paint()
    end)

    local function open()
        list = options()
        offset = 0
        local current = getter()
        for index, choice in ipairs(list) do
            if choice.value == current then offset = math.max(0, index - DROP_ROWS) end
        end
        panel:SetSize(button:GetWidth(), math.min(#list, DROP_ROWS) * DROP_ROW + 2)
        panel:SetScale(button:GetEffectiveScale() / UIParent:GetEffectiveScale())
        panel:ClearAllPoints()
        if button:GetBottom() < panel:GetHeight() then
            panel:SetPoint("BOTTOMLEFT", button, "TOPLEFT", 0, 2)
        else
            panel:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -2)
        end
        shield:Show()
        panel:Show()
        paint()
    end

    function button:Refresh()
        local current, text = getter(), ""
        for _, choice in ipairs(options()) do
            if choice.value == current then text = choice.label end
        end
        self.label:SetText(text)
        local lit = self:IsEnabled() and (self.hover or panel:IsShown())
        edge:Set(lit and "accent" or "hairline")
        dim(self)
    end
    function button:SetEnabled(enabled)
        if enabled then self:Enable() else self:Disable() end
        self:Refresh()
    end
    Kit.Hoverable(button, function() button:Refresh() end)
    button:HookScript("OnHide", close)
    button:SetScript("OnClick", function(self)
        if panel:IsShown() then close() else open() end
        self:Refresh()
    end)
    button:Refresh()
    return button
end

local function field(parent, width, placeholder, onChange, reject, search)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetSize(width, CONTROL)
    box:EnableMouse(true)
    box:SetAutoFocus(false)
    box:SetFontObject(fonts.item)
    Theme.Bind(box, "text")
    local left = search and SEARCH_INSET or FIELD_INSET
    local right = CONTROL - 2
    box:SetTextInsets(left, right, 0, 0)
    box:SetMaxLetters(48)
    Kit.Fill(box, "header")
    local edge = Kit.Edge(box, "hairline")

    local hint = Kit.Text(box, "body", "muted")
    hint:SetPoint("LEFT", box, "LEFT", left, 0)
    hint:SetPoint("RIGHT", box, "RIGHT", -right, 0)
    hint:SetText(placeholder or "")

    if search then
        local lens = box:CreateTexture(nil, "OVERLAY")
        lens:SetTexture(LENS)
        lens:SetSize(11, 11)
        lens:SetPoint("LEFT", box, "LEFT", FIELD_INSET, -1)
        lens.tinted = true
        Theme.Bind(lens, "muted")
    end
    local clear = CreateFrame("Button", nil, box)
    clear:SetSize(CONTROL - 6, CONTROL - 6)
    clear:SetPoint("RIGHT", box, "RIGHT", -3, 0)
    local cross = glyph(clear, "close", "CENTER", 0, 0)
    Kit.Hoverable(clear, function() ink(cross, clear.hover and "white" or "muted") end)
    ink(cross, "muted")
    clear:SetScript("OnClick", function()
        box:SetText("")
        box:ClearFocus()
        onChange()
    end)

    local function paint()
        local typed = box:GetText() ~= ""
        hint:SetShown(not typed)
        clear:SetShown(typed)
        edge:Set(box.fault and "bad" or (box.focused and "accent" or "hairline"))
    end
    function box:SetFault(fault)
        self.fault = fault
        paint()
    end
    box:SetScript("OnEditFocusGained", function(self) self.focused = true; paint() end)
    box:SetScript("OnEditFocusLost", function(self) self.focused = false; paint() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEscapePressed", function(self)
        if search then self:SetText("") end
        self:ClearFocus()
        if search then onChange() end
    end)
    box:SetScript("OnTextChanged", function(self, userInput)
        if userInput and reject then
            local text = self:GetText()
            local clean = text:gsub(reject, "")
            if clean ~= text then
                local position = self:GetCursorPosition() - (#text - #clean)
                self:SetText(clean)
                self:SetCursorPosition(position > 0 and position or 0)
            end
        end
        paint()
        if userInput then onChange() end
    end)
    paint()
    return box
end

--- Creates a one-line text or number field, 24 high, with a placeholder and a clear button
--- that shows while the field has text. Escape releases focus and keeps the text. The text is
--- drawn in the game font.
--- It is an EditBox: use GetText, SetText, SetNumeric, SetMaxLetters (48 by default) and
--- SetJustifyH directly. Setting the text from code does not call onChange.
--- @param parent table
--- @param width number
--- @param placeholder string|nil shown while the field is empty
--- @param onChange fun() called after the player changes or clears the text
--- @param reject string|nil Lua pattern of characters removed as they are typed
--- @return table editBox with editBox:SetFault(fault); a truthy fault draws a red border and is
---   kept in editBox.fault
function Kit.Input(parent, width, placeholder, onChange, reject)
    return field(parent, width, placeholder, onChange, reject, false)
end

--- Creates a search field: a Kit.Input with a magnifier. Escape empties it, releases focus and
--- calls onChange.
--- @param parent table
--- @param width number
--- @param placeholder string|nil shown while the field is empty
--- @param onChange fun() called after the player changes or clears the text
--- @return table editBox, see Kit.Input
function Kit.Search(parent, width, placeholder, onChange)
    return field(parent, width, placeholder, onChange, nil, true)
end

--- Creates a multi-line text box for export and import strings. It wraps, scrolls with the
--- wheel and follows the cursor. Enter leaves the box instead of adding a line.
--- @param parent table
--- @param width number
--- @param height number
--- @param onEscape fun() called when Escape is pressed, after focus is released
--- @return table frame with frame:SetText(text) (editable), frame:SetLocked(text) (read-only:
---   shows the text selected and restores it if the player types), frame:GetText(),
---   frame:SetFocus() and frame.box (the EditBox)
function Kit.TextArea(parent, width, height, onEscape)
    local area = CreateFrame("Frame", nil, parent)
    area:SetSize(width, height)
    area:EnableMouse(true)
    area:EnableMouseWheel(true)
    Kit.Fill(area, "header")
    local edge = Kit.Edge(area, "hairline")
    local view = CreateFrame("ScrollFrame", nil, area)
    view:SetPoint("TOPLEFT", area, "TOPLEFT", FIELD_INSET, -6)
    view:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", -FIELD_INSET, 6)
    local box = CreateFrame("EditBox", nil, view)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetFontObject(fonts.body)
    box:SetWidth(width - FIELD_INSET * 2)
    Theme.Bind(box, "text")
    view:SetScrollChild(box)
    area.box = box

    local locked
    function area:SetText(text)
        locked = nil
        box:SetText(text)
    end
    function area:SetLocked(text)
        locked = text
        box:SetText(text)
        box:SetFocus()
        box:HighlightText()
    end
    function area:GetText()
        return box:GetText()
    end
    function area:SetFocus()
        box:SetFocus()
    end
    area:SetScript("OnMouseDown", function() box:SetFocus() end)
    area:SetScript("OnMouseWheel", function(_, delta)
        local limit = math.max(0, box:GetHeight() - view:GetHeight())
        view:SetVerticalScroll(
            math.max(0, math.min(limit, view:GetVerticalScroll() - delta * WHEEL_STEP)))
    end)
    box:SetScript("OnCursorChanged", function(_, _, y, _, cursorHeight)
        local top, span = view:GetVerticalScroll(), view:GetHeight()
        if -y < top then
            view:SetVerticalScroll(-y)
        elseif cursorHeight - y > top + span then
            view:SetVerticalScroll(cursorHeight - y - span)
        end
    end)
    box:SetScript("OnEditFocusGained", function() edge:Set("accent") end)
    box:SetScript("OnEditFocusLost", function() edge:Set("hairline") end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        onEscape()
    end)
    box:SetScript("OnTextChanged", function(self, userInput)
        if not userInput or not locked then return end
        self:SetText(locked)
        self:HighlightText()
    end)
    return area
end

--- Creates a percentage slider with its value shown in a box to the right, 24 high.
--- The value box updates while dragging; setter runs once, when the mouse is released.
--- @param parent table
--- @param width number total width, including the 42-wide value box
--- @param min number lowest value, as a fraction (0.8 is 80%)
--- @param max number highest value
--- @param step number step between values
--- @param getter fun(): number the current value
--- @param setter fun(value: number) called with the value rounded to a step
--- @return table frame with frame:Refresh()
function Kit.Slider(parent, width, min, max, step, getter, setter)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(width, CONTROL)
    local well = CreateFrame("Frame", nil, row)
    well:SetSize(SLIDER_VALUE, CONTROL - 2)
    well:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    Kit.Fill(well, "header")
    Kit.Edge(well, "hairline")
    local value = Kit.Text(well, "body", "text")
    value:SetPoint("CENTER")
    value:SetWidth(SLIDER_VALUE - 4)
    value:SetJustifyH("CENTER")

    local slider = CreateFrame("Slider", nil, row)
    slider:SetHeight(SLIDER_THUMB + 4)
    slider:SetPoint("LEFT", row, "LEFT", 0, 0)
    slider:SetPoint("RIGHT", well, "LEFT", -10, 0)
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(min, max)
    slider:SetValueStep(step)
    local groove = slider:CreateTexture(nil, "BACKGROUND")
    groove:SetHeight(3)
    groove:SetPoint("LEFT", slider, "LEFT", 0, 0)
    groove:SetPoint("RIGHT", slider, "RIGHT", 0, 0)
    Theme.Bind(groove, "track")
    local thumb = tinted(slider, "OVERLAY")
    slider:SetThumbTexture(thumb)
    thumb:SetSize(SLIDER_THUMB, SLIDER_THUMB)
    rounded(slider, thumb, SLIDER_THUMB, "CENTER")
    Theme.Bind(thumb, "white")
    local filled = slider:CreateTexture(nil, "BORDER")
    filled:SetHeight(3)
    filled:SetPoint("LEFT", slider, "LEFT", 0, 0)
    filled:SetPoint("RIGHT", thumb, "CENTER", 0, 0)
    Theme.Bind(filled, "accent")

    local function quantise(raw)
        return math.floor(raw / step + 0.5) * step
    end
    local function show(amount)
        value:SetText(string.format("%d%%", math.floor(amount * 100 + 0.5)))
    end
    slider:SetScript("OnValueChanged", function(_, raw) show(quantise(raw)) end)
    slider:SetScript("OnMouseUp", function(self) setter(quantise(self:GetValue())) end)
    function row:Refresh()
        slider:SetValue(getter())
        show(getter())
    end
    row:Refresh()
    return row
end

--- Creates a quality filter square in the game's color for that quality, with the quality's
--- name as its tooltip. Sizes of 20 and above get the heavier border of the rule editor.
--- @param parent table
--- @param quality number item quality
--- @param size number side length: 14 in a toolbar, 24 in the rule editor
--- @param getter fun(): boolean whether the quality is selected
--- @param onClick fun(quality: number)
--- @return table button with button:Refresh()
function Kit.Swatch(parent, quality, size, getter, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(size, size)
    local large = size >= LARGE_SWATCH
    local fill = button:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints(button)
    local edge = Kit.Edge(button, "white", 0, large and 2 or 1)
    function button:Refresh()
        local on = getter() and true or false
        Theme.Quality(fill, quality, on and 1 or 0.35)
        edge:Set("white", on and (large and 1 or 0.4) or 0)
    end
    button:SetScript("OnClick", function() onClick(quality) end)
    Kit.Tooltip(button, function()
        return _G["ITEM_QUALITY" .. quality .. "_DESC"] or tostring(quality)
    end)
    button:Refresh()
    return button
end

--- Creates a square item icon with a border in the item's quality color.
--- @param parent table
--- @param size number side length: 18 in a table row, 38 in a side panel, 16 in a short list
--- @return table frame with frame:SetItem(itemID, quality); a nil itemID shows a question mark
function Kit.Icon(parent, size)
    local icon = CreateFrame("Frame", nil, parent)
    icon:SetSize(size, size)
    Kit.Fill(icon, "well")
    local texture = icon:CreateTexture(nil, "ARTWORK")
    texture:SetPoint("TOPLEFT", icon, "TOPLEFT", 1, -1)
    texture:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -1, 1)
    texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local edge = Kit.Edge(icon, "hairline")
    function icon:SetItem(itemID, quality)
        texture:SetTexture((itemID and ns.ItemIcon(itemID)) or UNKNOWN_ICON)
        edge:SetQuality(quality)
    end
    return icon
end

--- Creates a clipped, vertically scrolling area for content taller than its frame, with wheel
--- scrolling and a scroll bar. Parent content to scroller.canvas and anchor it from the canvas's
--- top. Once the scroller has been laid out, the canvas is as wide as the scroller minus a
--- 10-wide bar gutter; until then it is 1 wide.
--- @param parent table
--- @return table frame with frame.canvas, frame:SetContentHeight(height),
---   frame:ScrollTo(offset) (pixels from the top) and frame:Offset()
function Kit.Scroller(parent)
    local scroller = CreateFrame("Frame", nil, parent)
    scroller:EnableMouseWheel(true)
    local view = CreateFrame("ScrollFrame", nil, scroller)
    view:SetPoint("TOPLEFT", scroller, "TOPLEFT", 0, 0)
    view:SetPoint("BOTTOMRIGHT", scroller, "BOTTOMRIGHT", -SCROLL_GUTTER, 0)
    local canvas = CreateFrame("Frame", nil, view)
    canvas:SetSize(1, 1)
    view:SetScrollChild(canvas)
    scroller.canvas = canvas

    local offset, span = 0, 1
    local bar
    local function paint()
        local viewport = view:GetHeight()
        offset = math.max(0, math.min(offset, span - viewport))
        view:SetVerticalScroll(offset)
        bar:Paint(viewport, span, offset)
    end
    bar = Kit.ScrollBar(scroller, function(fraction)
        local target = math.floor(fraction * (span - view:GetHeight()) + 0.5)
        if target == offset then return end
        offset = target
        paint()
    end)
    bar:SetPoint("TOPRIGHT", scroller, "TOPRIGHT", 0, 0)
    bar:SetPoint("BOTTOMRIGHT", scroller, "BOTTOMRIGHT", 0, 0)
    function scroller:SetContentHeight(height)
        span = math.max(1, height)
        canvas:SetHeight(span)
        paint()
    end
    function scroller:ScrollTo(target)
        offset = target
        paint()
    end
    function scroller:Offset()
        return offset
    end
    scroller:SetScript("OnMouseWheel", function(_, delta)
        offset = offset - delta * WHEEL_STEP
        paint()
    end)
    view:SetScript("OnSizeChanged", function(_, viewWidth)
        canvas:SetWidth(viewWidth)
        paint()
    end)
    return scroller
end

local function sortArrow(parent)
    local arrow = CreateFrame("Frame", nil, parent)
    arrow:SetSize(SORT_ROWS * 2 - 1, SORT_ROWS)
    arrow:Hide()
    local bars = {}
    for row = 1, SORT_ROWS do
        bars[row] = arrow:CreateTexture(nil, "OVERLAY")
        bars[row]:SetSize(row * 2 - 1, 1)
        Theme.Bind(bars[row], "accent")
    end
    function arrow:Point(descending)
        for row, bar in ipairs(bars) do
            bar:ClearAllPoints()
            if descending then
                bar:SetPoint("BOTTOM", self, "BOTTOM", 0, row - 1)
            else
                bar:SetPoint("TOP", self, "TOP", 0, 1 - row)
            end
        end
    end
    return arrow
end

--- Creates a table: a header row over virtualized rows, with zebra striping, a wash on the
--- selected row, wheel scrolling and a scroll bar. Anchor or size the returned frame; it shows
--- as many rows as fit its height. A row whose data has a `link` shows that item's tooltip on
--- hover, placed beside the window by Kit.ItemTooltip. The wash is hidden while two or more rows
--- are ticked.
---
--- config fields:
---   columns    list of column definitions, see below (required)
---   check      true adds a checkbox column on the left for bulk actions
---   empty      text shown in the middle when there are no rows
---   onSelect   fun(data) a left click selects the row, washes it and calls this
---   onClick    fun(data, mouseButton): boolean called first on any left or right click; return
---              true to stop the click from selecting the row (the quick-click modifier)
---   onCheck    fun() called after a checkbox changes
---   onSort     fun(index) called after a click on the header of a sortable column
---
--- Column fields:
---   label    header text, shown upper-case
---   width    fraction of the table's width; the fractions should add up to 1
---   align    "LEFT" (default) or "RIGHT"
---   kind     "item": icon with quality border and the name in its quality color, read from
---            data.itemID, data.name and data.quality.
---            "money": value(data) returns copper (or nil for unknown), shown through Kit.Money,
---            or a string such as the "BoP" label, shown muted.
---            "text" (default): value(data) returns the text and optionally a color role.
---   value    fun(data): any, see kind
---   role     color role for a "text" cell when value returns none, default "text"
---   style    font style for a "text" cell, see Kit.Text, default "body"
---   tooltip  Kit.Tooltip source for the header cell
---   sortable true makes the header clickable; it brightens under the mouse
---
--- Row data is any table. Selection and checkboxes identify a row by data.key, so those
--- features need a stable `key` on every row.
--- @param parent table
--- @param config table
--- @return table frame with
---   frame:SetRows(list) (shows the list),
---   frame:Select(key) and frame:Selected() (the washed row; nil for none),
---   frame:Checked() (list of ticked keys), frame:ToggleChecked(key) and frame:ClearChecked(),
---   frame:ScrollTo(index) (puts that row at the top),
---   frame:SetSort(index, descending) (marks that column's header with an arrow, pointing down
---   when descending; a nil index marks none; the caller orders the rows),
---   frame:SetEmptyText(text)
function Kit.Table(parent, config)
    local columns = config.columns
    local checkSpan = config.check and CHECK_SPAN or 0
    local tbl = CreateFrame("Frame", nil, parent)
    tbl:EnableMouseWheel(true)
    Kit.Fill(tbl, "panel")
    Kit.Edge(tbl, "hairline")

    local rows, data, lefts, spans = {}, {}, {}, {}
    local checked, selected = {}, nil
    local offset, visible = 0, 0
    local several = false
    local bar, render

    local empty = Kit.Text(tbl, "body", "muted")
    empty:SetPoint("LEFT", tbl, "LEFT", 30, 0)
    empty:SetPoint("RIGHT", tbl, "RIGHT", -30, 0)
    empty:SetJustifyH("CENTER")
    empty:SetWordWrap(true)
    empty:SetText(config.empty or "")
    empty:Hide()

    local header = CreateFrame("Frame", nil, tbl)
    local sorted
    local function paintHeader(index)
        local cell = header.cells[index]
        local lit = index == sorted or cell.hotspot.hover
        Theme.Bind(cell.text, lit and "text" or "muted")
    end
    header:SetPoint("TOPLEFT", tbl, "TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", tbl, "TOPRIGHT", -SCROLL_GUTTER, -1)
    header:SetHeight(HEADER_HEIGHT)
    Kit.Rule(header, "BOTTOM", "hairline")
    header.cells = {}
    for index, column in ipairs(columns) do
        local cell = { text = Kit.Text(header, "label", "muted") }
        cell.text:SetJustifyH(column.align or "LEFT")
        cell.text:SetText((column.label or ""):upper())
        if column.tooltip or column.sortable then
            cell.hotspot = CreateFrame("Button", nil, header)
        end
        if column.sortable then
            cell.arrow = sortArrow(header)
            local reach = cell.text:GetStringWidth() + SORT_GAP
            if column.align == "RIGHT" then
                cell.arrow:SetPoint("RIGHT", cell.text, "RIGHT", -reach, 0)
            else
                cell.arrow:SetPoint("LEFT", cell.text, "LEFT", reach, 0)
            end
            Kit.Hoverable(cell.hotspot, function() paintHeader(index) end)
            cell.hotspot:SetScript("OnClick", function() config.onSort(index) end)
        end
        if column.tooltip then Kit.Tooltip(cell.hotspot, column.tooltip) end
        header.cells[index] = cell
    end

    function tbl:SetSort(index, descending)
        sorted = index
        for position, cell in ipairs(header.cells) do
            if cell.arrow then
                cell.arrow:SetShown(position == index)
                cell.arrow:Point(descending)
                paintHeader(position)
            end
        end
    end

    local function placeCells(container, cells)
        for index in ipairs(columns) do
            local cell, left, span = cells[index], lefts[index] + CELL_PAD, spans[index] - CELL_PAD * 2
            if cell.icon then
                local used = cell.icon:GetWidth() + ICON_GAP
                cell.icon:ClearAllPoints()
                cell.icon:SetPoint("LEFT", container, "LEFT", left, 0)
                left, span = left + used, span - used
            end
            cell.text:ClearAllPoints()
            cell.text:SetPoint("LEFT", container, "LEFT", left, 0)
            cell.text:SetWidth(span)
            if cell.hotspot then
                cell.hotspot:ClearAllPoints()
                cell.hotspot:SetPoint("TOPLEFT", container, "TOPLEFT", lefts[index], 0)
                cell.hotspot:SetSize(spans[index], HEADER_HEIGHT)
            end
        end
    end

    local function update(row, entry)
        row.data = entry
        for index, column in ipairs(columns) do
            local cell = row.cells[index]
            if column.kind == "item" then
                cell.icon:SetItem(entry.itemID, entry.quality)
                cell.text:SetText(entry.name or ("item:" .. tostring(entry.itemID)))
                Theme.Quality(cell.text, entry.quality)
            elseif column.kind == "money" then
                local value = column.value(entry)
                if type(value) == "string" then
                    cell.text:SetText(value)
                    Theme.Bind(cell.text, "muted")
                else
                    local text, role = Kit.Money(value)
                    cell.text:SetText(text)
                    Theme.Bind(cell.text, role)
                end
            else
                local text, role = column.value(entry)
                cell.text:SetText(text or "")
                Theme.Bind(cell.text, role or column.role or "text")
            end
        end
        row.wash:SetShown(selected ~= nil and entry.key == selected and not several)
        if row.check then row.check:Refresh() end
    end

    local function enter(row)
        row.hover = true
        row.glow:Show()
        if row.data.link then
            Kit.ItemTooltip(row, row.data.link)
            GameTooltip:Show()
        elseif GameTooltip:IsOwned(row) then
            GameTooltip:Hide()
        end
    end

    local function calm(row)
        row.hover = false
        row.glow:Hide()
        if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
    end

    function render()
        local total = #data
        local first = next(checked)
        several = first ~= nil and next(checked, first) ~= nil
        offset = math.max(0, math.min(offset, total - visible))
        for slot = 1, visible do
            local row, entry = rows[slot], data[slot + offset]
            if entry then
                local moved = row.hover and row.data.link ~= entry.link
                update(row, entry)
                if moved then enter(row) end
            end
            row:SetShown(entry ~= nil)
        end
        for slot = visible + 1, #rows do rows[slot]:Hide() end
        bar:Paint(visible, total, offset)
        empty:SetShown(total == 0)
    end

    local function createRow(slot)
        local row = CreateFrame("Button", nil, tbl)
        local y = -1 - HEADER_HEIGHT - (slot - 1) * ROW_HEIGHT
        row:SetHeight(ROW_HEIGHT)
        row:SetPoint("TOPLEFT", tbl, "TOPLEFT", 1, y)
        row:SetPoint("TOPRIGHT", tbl, "TOPRIGHT", -SCROLL_GUTTER, y)
        if slot % 2 == 0 then Kit.Fill(row, "zebra") end
        row.wash = Kit.Fill(row, "wash", nil, "BORDER")
        row.glow = Kit.Fill(row, "hover", nil, "BORDER")
        row.glow:Hide()
        row.cells = {}
        for index, column in ipairs(columns) do
            local cell = {}
            if column.kind == "item" then
                cell.icon = Kit.Icon(row, ROW_HEIGHT - 11)
                cell.text = Kit.Text(row, "item")
            else
                cell.text = Kit.Text(row, column.style, column.role)
            end
            cell.text:SetJustifyH(column.align or "LEFT")
            row.cells[index] = cell
        end
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row:SetScript("OnClick", function(self, button)
            if config.onClick and config.onClick(self.data, button) then return end
            if button ~= "LeftButton" or not config.onSelect then return end
            selected = self.data.key
            render()
            config.onSelect(self.data)
        end)
        row:SetScript("OnEnter", enter)
        row:SetScript("OnLeave", calm)
        row:SetScript("OnHide", calm)
        if config.check then
            row.check = Kit.Check(row,
                function() return row.data ~= nil and checked[row.data.key] end,
                function()
                    local key = row.data.key
                    checked[key] = not checked[key] or nil
                    render()
                    if config.onCheck then config.onCheck() end
                end)
            row.check:SetPoint("LEFT", row, "LEFT", CELL_PAD, 0)
            row:SetScript("OnLeave", function(self)
                if not self.check:IsMouseOver() then calm(self) end
            end)
            row.check:HookScript("OnLeave", function()
                if not row:IsMouseOver() then calm(row) end
            end)
        end
        placeCells(row, row.cells)
        return row
    end

    local function fit()
        local width, height = tbl:GetSize()
        if width == 0 then return end
        local inner = width - 1 - SCROLL_GUTTER - checkSpan
        local x = checkSpan
        for index, column in ipairs(columns) do
            lefts[index] = x
            spans[index] = math.floor(inner * column.width)
            x = x + spans[index]
        end
        placeCells(header, header.cells)
        for _, row in ipairs(rows) do placeCells(row, row.cells) end
        visible = math.max(0, math.floor((height - HEADER_HEIGHT - 2) / ROW_HEIGHT))
        for slot = #rows + 1, visible do rows[slot] = createRow(slot) end
    end

    bar = Kit.ScrollBar(tbl, function(fraction)
        local target = math.floor(fraction * (#data - visible) + 0.5)
        if target == offset then return end
        offset = target
        render()
    end)
    bar:SetPoint("TOPRIGHT", tbl, "TOPRIGHT", -2, -HEADER_HEIGHT - 3)
    bar:SetPoint("BOTTOMRIGHT", tbl, "BOTTOMRIGHT", -2, 3)

    function tbl:SetRows(list)
        data = list
        if visible == 0 then fit() end
        render()
    end
    function tbl:Select(key)
        selected = key
        render()
    end
    function tbl:Selected()
        return selected
    end
    function tbl:Checked()
        local keys = {}
        for key in pairs(checked) do keys[#keys + 1] = key end
        return keys
    end
    function tbl:ToggleChecked(key)
        checked[key] = not checked[key] or nil
        render()
    end
    function tbl:ClearChecked()
        checked = {}
        render()
    end
    function tbl:ScrollTo(index)
        offset = index - 1
        render()
    end
    function tbl:SetEmptyText(text)
        empty:SetText(text)
    end
    tbl:SetScript("OnMouseWheel", function(_, delta)
        offset = offset - delta
        render()
    end)
    tbl:SetScript("OnSizeChanged", function()
        fit()
        render()
    end)
    return tbl
end

--- Creates a panel with a hairline border and, when a title is given, a heading band with the
--- title in upper-case condensed accent text. A card can stack rows: each row added sits under
--- the previous one with a hairline between them, and the card's height follows its rows.
--- Without rows, size the card yourself and build inside card.body.
--- @param parent table
--- @param title string|nil heading text; nil gives a plain panel, such as a side panel
--- @param width number|nil sets the card's width; rows that wrap text need it before they are made
--- @return table frame with frame.body (the area under the heading, inside the border),
---   frame.edge (see Kit.Edge, for an accent border on an open card), frame.title (font string,
---   when a title was given), frame:Add(row) (row is a frame parented to frame.body with its
---   height set) and frame:Layout() (restacks after a row is shown, hidden or changes height)
function Kit.Card(parent, title, width)
    local card = CreateFrame("Frame", nil, parent)
    if width then card:SetWidth(width) end
    Kit.Fill(card, "panel")
    card.edge = Kit.Edge(card, "hairline")
    local top = 1
    if title then
        local band = CreateFrame("Frame", nil, card)
        band:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
        band:SetPoint("TOPRIGHT", card, "TOPRIGHT", -1, -1)
        band:SetHeight(CARD_HEADING)
        Kit.Fill(band, "header")
        Kit.Rule(band, "BOTTOM", "hairline")
        card.title = Kit.Text(band, "heading", "accent")
        card.title:SetPoint("LEFT", band, "LEFT", CARD_PAD, 0)
        card.title:SetPoint("RIGHT", band, "RIGHT", -CARD_PAD, 0)
        card.title:SetText(title:upper())
        top = top + CARD_HEADING
    end
    card.body = CreateFrame("Frame", nil, card)
    card.body:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -top)
    card.body:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -1, 1)

    local rows, dividers = {}, {}
    function card:Layout()
        local y = 0
        for index, row in ipairs(rows) do
            if row:IsShown() then
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", self.body, "TOPLEFT", 0, -y)
                row:SetPoint("TOPRIGHT", self.body, "TOPRIGHT", 0, -y)
                dividers[index]:SetShown(y > 0)
                y = y + row:GetHeight()
            end
        end
        self:SetHeight(top + y + 1)
    end
    function card:Add(row)
        rows[#rows + 1] = row
        dividers[#rows] = Kit.Rule(row, "TOP", "hairline")
        self:Layout()
    end
    return card
end

--- Creates the row every setting uses: the label, with optional help text under it, on the
--- left and one control on the right. The label wraps when the control leaves it too little
--- room. The row is at least 38 high and grows with its label and help text.
--- Parent it to card.body and pass it to card:Add.
--- @param parent table
--- @param width number the row's width: the card's width minus 2 for its border
--- @param label string names the setting
--- @param help string|nil secondary text under the label; it wraps
--- @param control table|nil frame placed at the right edge; its width must be final. It is
---   reparented to the row.
--- @return table frame with frame.label, frame.help, frame.control, frame:SetHelp(text), which
---   replaces the help text and resizes the row, and frame:Fit(), which measures the label and
---   help text again and resizes the row. The row is measured once when it is made, before it
---   has a place in a card; call Fit on every row when the page refreshes. Call card:Layout()
---   after either.
function Kit.SettingRow(parent, width, label, help, control)
    local row = CreateFrame("Frame", nil, parent)
    row:SetWidth(width)
    local textWidth = width - CARD_PAD * 2
    if control then
        control:SetParent(row)
        control:ClearAllPoints()
        control:SetPoint("RIGHT", row, "RIGHT", -CARD_PAD, 0)
        textWidth = textWidth - control:GetWidth() - SETTING_GAP
    end
    row.control = control
    row.label = Kit.Text(row, "body", "text")
    row.label:SetWidth(textWidth)
    row.label:SetWordWrap(true)
    row.label:SetText(label)
    row.help = Kit.Text(row, "small", "secondary")
    row.help:SetWidth(textWidth)
    row.help:SetWordWrap(true)
    row.help:SetSpacing(2)
    row.help:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -2)
    function row:Fit()
        local block = math.ceil(self.label:GetStringHeight())
        if help then block = block + 2 + math.ceil(self.help:GetStringHeight()) end
        self:SetHeight(math.max(SETTING_MIN, block + 12))
        self.label:ClearAllPoints()
        self.label:SetPoint("TOPLEFT", self, "TOPLEFT", CARD_PAD,
            -math.floor((self:GetHeight() - block) / 2))
    end
    function row:SetHelp(text)
        help = text
        self.help:SetText(text or "")
        self:Fit()
    end
    row:SetHelp(help)
    return row
end

--- Creates a side-panel fact: a secondary label on the left, a value on the right and a hairline
--- under them, 27 high. Anchor its left and right edges.
--- @param parent table
--- @param label string
--- @return table frame with frame.label, frame.value and frame:SetValue(text, role); role
---   defaults to "text"
function Kit.Stat(parent, label)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(STAT_HEIGHT)
    Kit.Rule(row, "BOTTOM", "hairline")
    row.label = Kit.Text(row, "body", "secondary")
    row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.label:SetPoint("RIGHT", row, "CENTER", 0, 0)
    row.label:SetText(label)
    row.value = Kit.Text(row, "body", "text")
    row.value:SetPoint("LEFT", row, "CENTER", 0, 0)
    row.value:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    row.value:SetJustifyH("RIGHT")
    function row:SetValue(text, role)
        self.value:SetText(text)
        Theme.Bind(self.value, role or "text")
    end
    return row
end

local dialog

local function escapeCloses(from, to)
    for index, name in ipairs(UISpecialFrames) do
        if name == from then UISpecialFrames[index] = to end
    end
end

local function buildDialog()
    dialog = CreateFrame("Frame", DIALOG_NAME, _G[WINDOW_NAME])
    dialog:SetAllPoints()
    dialog:EnableMouse(true)
    dialog:EnableMouseWheel(true)
    dialog:Hide()
    Kit.Fill(dialog, "header", SCRIM_ALPHA)
    dialog:SetScript("OnMouseWheel", function() end)
    dialog:SetScript("OnShow", function() escapeCloses(WINDOW_NAME, DIALOG_NAME) end)
    dialog:SetScript("OnHide", function(self)
        escapeCloses(DIALOG_NAME, WINDOW_NAME)
        self:Hide()
    end)

    local panel = CreateFrame("Frame", nil, dialog)
    panel:SetWidth(DIALOG_WIDTH)
    panel:SetPoint("CENTER")
    panel:EnableMouse(true)
    Kit.Fill(panel, "panel")
    Kit.Edge(panel, "frame")
    local rule = Kit.Rule(panel, "TOP", "accent")
    rule:SetHeight(2)
    rule:SetDrawLayer("BORDER", 1)
    dialog.panel = panel

    local textWidth = DIALOG_WIDTH - DIALOG_PAD * 2
    dialog.heading = Kit.Text(panel, "heading", "accent")
    dialog.heading:SetPoint("TOPLEFT", panel, "TOPLEFT", DIALOG_PAD, -DIALOG_PAD)
    dialog.heading:SetWidth(textWidth)
    dialog.body = Kit.Text(panel, "body", "secondary")
    dialog.body:SetPoint("TOPLEFT", dialog.heading, "BOTTOMLEFT", 0, -DIALOG_GAP)
    dialog.body:SetWidth(textWidth)
    dialog.body:SetWordWrap(true)
    dialog.body:SetSpacing(2)

    local function choose(callback)
        return function()
            local run = dialog.config[callback]
            dialog:Hide()
            if run then run() end
        end
    end
    dialog.mains = {}
    for variant, style in pairs(DIALOG_VARIANTS) do
        local main = Kit.Button(panel, "", choose("onConfirm"), style)
        main:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -DIALOG_PAD, DIALOG_PAD)
        dialog.mains[variant] = main
    end
    dialog.other = Kit.Button(panel, "", choose("onDismiss"))
end

--- Shows the Workbench's confirmation dialog: a panel centered over the window with a heading, a
--- wrapping body line and two buttons, the main one on the right. The rest of the window is
--- dimmed and takes no clicks or wheel input until the dialog closes. There is one dialog; it
--- can only be shown while the window is.
--- A click on either button closes the dialog and then runs that button's callback. Escape
--- closes the dialog, runs neither callback and leaves the window open. The dialog also closes
--- when the window is hidden, and through Kit.CloseDialog.
---
--- config fields:
---   heading    short title, shown upper-case
---   body       one sentence or two in secondary text
---   confirm    label of the main button
---   variant    look of the main button: "primary" (accent fill) or "danger" (red border and
---              label). Both use the body font, like the other button.
---   onConfirm  fun() called after a click on the main button
---   enabled    false disables the main button; default true
---   dismiss    label of the other button, which uses the "plain" variant
---   onDismiss  fun()|nil called after a click on the other button
--- @param config table
function Kit.Dialog(config)
    if not dialog then buildDialog() end
    dialog.config = config
    dialog.heading:SetText(config.heading:upper())
    dialog.body:SetText(config.body)
    for variant, button in pairs(dialog.mains) do button:SetShown(variant == config.variant) end
    local main = dialog.mains[config.variant]
    main:SetText(config.confirm)
    main:SetEnabled(config.enabled ~= false)
    dialog.other:SetText(config.dismiss)
    dialog.other:ClearAllPoints()
    dialog.other:SetPoint("RIGHT", main, "LEFT", -DIALOG_GAP, 0)
    dialog.panel:SetHeight(DIALOG_PAD * 2 + math.ceil(dialog.heading:GetStringHeight())
        + DIALOG_GAP + math.ceil(dialog.body:GetStringHeight()) + DIALOG_FOOT + CONTROL)

    local focus = GetCurrentKeyBoardFocus()
    local owner = focus
    while owner and owner ~= dialog:GetParent() do owner = owner:GetParent() end
    if owner then focus:ClearFocus() end

    dialog:SetFrameStrata("FULLSCREEN_DIALOG")
    dialog:SetFrameLevel(DIALOG_LEVEL)
    dialog:Show()
end

--- Closes the confirmation dialog, if it is open, without running either button's callback.
function Kit.CloseDialog()
    if dialog then dialog:Hide() end
end

local toast

local function buildToast()
    local window = _G[WINDOW_NAME]
    toast = CreateFrame("Frame", nil, window)
    toast:SetFrameLevel(window:GetFrameLevel() + TOAST_LEVEL)
    toast:SetSize(TOAST_WIDTH, TOAST_HEIGHT)
    toast:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -TOAST_INSET, TOAST_INSET)
    toast:EnableMouse(true)
    Kit.Fill(toast, "tint")
    Kit.Edge(toast, "hairline")

    local badge = CreateFrame("Frame", nil, toast)
    badge:SetSize(TOAST_BADGE, TOAST_BADGE)
    badge:SetPoint("LEFT", toast, "LEFT", TOAST_PAD, 1)
    local disc = tinted(badge, "ARTWORK")
    disc:SetAllPoints(badge)
    rounded(badge, disc, TOAST_BADGE, "CENTER")
    Theme.Bind(disc, "accent")
    ink(glyph(badge, "check", "CENTER", 0, 0), "onAccent")

    local close = Kit.IconButton(toast, "close", function() toast:Hide() end, TOAST_CLOSE)
    close:SetPoint("RIGHT", toast, "RIGHT", -TOAST_GAP, 1)
    toast.undo = Kit.Button(toast, ns.L.UNDO, function()
        local run = toast.onUndo
        toast:Hide()
        run()
    end, "outline")
    toast.undo:SetPoint("RIGHT", close, "LEFT", -TOAST_GAP, 0)

    toast.title = Kit.Text(toast, "medium", "text")
    toast.title:SetPoint("BOTTOMLEFT", badge, "RIGHT", TOAST_GAP + 2, 2)
    toast.title:SetWordWrap(false)
    toast.detail = Kit.Text(toast, "small", "secondary")
    toast.detail:SetPoint("TOPLEFT", badge, "RIGHT", TOAST_GAP + 2, -1)
    toast.detail:SetWordWrap(false)

    local track = toast:CreateTexture(nil, "BORDER")
    track:SetPoint("BOTTOMLEFT", toast, "BOTTOMLEFT", 1, 1)
    track:SetPoint("BOTTOMRIGHT", toast, "BOTTOMRIGHT", -1, 1)
    track:SetHeight(TOAST_BAR)
    Theme.Bind(track, "track")
    local bar = toast:CreateTexture(nil, "ARTWORK")
    bar:SetPoint("BOTTOMLEFT", toast, "BOTTOMLEFT", 1, 1)
    bar:SetHeight(TOAST_BAR)
    Theme.Bind(bar, "accent")
    toast.bar = bar

    toast:SetScript("OnHide", function(self) self:Hide() end)
    toast:SetScript("OnUpdate", function(self, elapsed)
        if self:IsMouseOver() then
            self.age = math.min(self.age, TOAST_HOLD)
            self:SetAlpha(1)
            return
        end
        self.age = self.age + elapsed
        if self.age >= TOAST_HOLD + TOAST_FADE then
            self:Hide()
            return
        end
        local left = math.max(0, 1 - self.age / TOAST_HOLD)
        bar:SetWidth(math.max(0.01, (TOAST_WIDTH - 2) * left))
        if self.age > TOAST_HOLD then
            self:SetAlpha(1 - (self.age - TOAST_HOLD) / TOAST_FADE)
        end
    end)
end

--- Shows a notice in a box in the bottom right corner of the Workbench window, over the page: a
--- check mark, a title with a line of detail under it, an optional "Undo" button and a close
--- button. A bar along the bottom runs down over 5.5 seconds, then the box fades out over half
--- a second. The countdown waits while the mouse is over the box. A second call replaces the
--- notice and restarts the countdown. It hides with the window.
--- A click on "Undo" hides the box and calls onUndo.
--- @param title string
--- @param detail string
--- @param onUndo fun()|nil nil leaves out the "Undo" button
function Kit.Toast(title, detail, onUndo)
    if not toast then buildToast() end
    toast.onUndo = onUndo
    toast.undo:SetShown(onUndo ~= nil)
    local room = TOAST_WIDTH - TOAST_PAD - TOAST_BADGE - TOAST_GAP * 4 - TOAST_CLOSE - 2
    if onUndo then room = room - toast.undo:GetWidth() - TOAST_GAP end
    toast.title:SetWidth(room)
    toast.detail:SetWidth(room)
    toast.title:SetText(title)
    toast.detail:SetText(detail)
    toast.bar:SetWidth(TOAST_WIDTH - 2)
    toast.age = 0
    toast:SetAlpha(1)
    toast:Show()
end
