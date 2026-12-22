local addonName, ns = ...
local Workbench, Storage = ns.Workbench, ns.Storage
local Theme, Kit = Workbench.Theme, Workbench.Kit
local Panel = Workbench.Profiles

local MODIFIERS = {
    { value = "SHIFT", label = "SHIFT" },
    { value = "CTRL", label = "CTRL" },
    { value = "ALT", label = "ALT" },
}
local DESTROY_QUALITIES = {
    { value = 0, label = ITEM_QUALITY0_DESC },
    { value = 1, label = ITEM_QUALITY1_DESC },
    { value = 2, label = ITEM_QUALITY2_DESC },
    { value = 3, label = ITEM_QUALITY3_DESC },
}
local QUICKADDS = {
    { value = "SHIFT", label = "Shift" },
    { value = "CTRL", label = "Ctrl" },
    { value = "RIGHT", label = "Right" },
}
local ANNOUNCES = {
    { value = "CHAT", label = "Chat" },
    { value = "ERROR", label = "Top of screen" },
    { value = "NONE", label = "Off" },
}
local SAMPLE_LINKS = 3
local SCROLL_GUTTER = 10
local CARD_GAP = 10
local CARD_PAD = 11
local CONTROL = 24
local CONTROL_GAP = 8
local DROPDOWN = 160
local SLIDER = 172
local SCALE_MIN = 0.8
local SCALE_MAX = 1.5
local SCALE_STEP = 0.05
local CARD_WIDTH = math.floor((Workbench.Metrics.width - SCROLL_GUTTER - Workbench.Metrics.gap) / 2)

local scroller, review, source, sourceRow, quickRow, profiles, transfer
local columns = { {}, {} }
local controls = {}

local function section(column, title)
    local card = Kit.Card(scroller.canvas, title, CARD_WIDTH)
    card.rows, card.settings, card.open = {}, {}, true
    local toggle = CreateFrame("Button", nil, card.title:GetParent())
    toggle:SetAllPoints(card.title:GetParent())
    local glow = Kit.Fill(toggle, "hover", nil, "ARTWORK")
    local mark = Kit.Text(toggle, "heading", "accent")
    mark:SetPoint("RIGHT", toggle, "RIGHT", -CARD_PAD, 0)
    local function paint()
        local role = toggle.hover and "white" or "accent"
        glow:SetShown(toggle.hover and true or false)
        Theme.Bind(card.title, role)
        Theme.Bind(mark, role)
        mark:SetText(card.open and "-" or "+")
    end
    local function leave(self)
        self.hover = false
        paint()
    end
    toggle:SetScript("OnEnter", function(self)
        self.hover = true
        paint()
    end)
    toggle:SetScript("OnLeave", leave)
    toggle:SetScript("OnHide", leave)
    toggle:SetScript("OnClick", function()
        card.open = not card.open
        for _, row in ipairs(card.rows) do row:SetShown(card.open) end
        paint()
        Workbench.Refresh()
    end)
    paint()
    column[#column + 1] = card
    return card
end

local function add(card, row)
    card.rows[#card.rows + 1] = row
    card:Add(row)
    return row
end

local function setting(card, label, help, control)
    controls[#controls + 1] = control
    local row = add(card, Kit.SettingRow(card.body, CARD_WIDTH - 2, label, help, control))
    card.settings[#card.settings + 1] = row
    return row
end

local function quickAddHelp()
    return string.format(ns.L.SETTING_QUICKADD_HELP,
        ns.L["QUICKADD_" .. Storage.account.quickAddBinding])
end

local function sourceChoices()
    local found = ns.Prices.Sources()
    local list = { {
        value = "auto",
        label = found[1] and string.format(ns.L.PRICE_SOURCE_AUTO_NAMED, found[1].label)
            or ns.L.PRICE_SOURCE_AUTO,
    } }
    for _, entry in ipairs(found) do
        list[#list + 1] = { value = entry.key, label = entry.label }
    end
    return list
end

local function buildAnnounce(parent)
    local group = CreateFrame("Frame", nil, parent)
    local test
    local destination = Kit.Segmented(group, ANNOUNCES,
        function() return Storage.account.announce end,
        function(value)
            Storage.account.announce = value
            test:SetEnabled(value ~= "NONE")
        end,
        nil, ns.L.SETTING_ANNOUNCE)
    destination:SetPoint("LEFT", group, "LEFT", 0, 0)
    test = Kit.Button(group, ns.L.SETTING_ANNOUNCE_TEST, function()
        local links = {}
        for key in pairs(Storage.Blacklist()) do
            links[#links + 1] = ns.ItemLink(key)
            if #links == SAMPLE_LINKS then break end
        end
        local sample = links[1] and table.concat(links, ", ") or ns.L.SETTING_ANNOUNCE_SAMPLE
        ns.Announce(string.format(ns.L.LEFT_BEHIND, sample))
    end)
    test:SetPoint("LEFT", destination, "RIGHT", CONTROL_GAP, 0)
    group:SetSize(destination:GetWidth() + CONTROL_GAP + test:GetWidth(), CONTROL)
    function group:Refresh()
        destination:Refresh()
        test:SetEnabled(Storage.account.announce ~= "NONE")
    end
    return group
end

local function build(parent)
    scroller = Kit.Scroller(parent)
    scroller:SetAllPoints(parent)

    local looting = section(columns[1], ns.L.SECTION_LOOTING)
    setting(looting, ns.L.SETTING_MODIFIER, nil, Kit.Segmented(looting.body, MODIFIERS,
        function() return Storage.account.bypassModifier end,
        function(value) Storage.account.bypassModifier = value end,
        nil, ns.L.SETTING_MODIFIER))
    setting(looting, ns.L.SETTING_WRAPPER, ns.L.SETTING_WRAPPER_HELP, Kit.Switch(looting.body,
        function() return Storage.account.wrapper end,
        function(on)
            Storage.account.wrapper = on
            ns.Wrapper.Sync()
        end))
    setting(looting, ns.L.SETTING_DESTROY, ns.L.SETTING_DESTROY_HELP, Kit.Switch(looting.body,
        function() return Storage.account.destroy end,
        function(on) Storage.account.destroy = on end))
    setting(looting, ns.L.SETTING_DESTROY_QUALITY, nil, Kit.Segmented(looting.body,
        DESTROY_QUALITIES,
        function() return Storage.account.destroyQuality end,
        function(value) Storage.account.destroyQuality = value end,
        nil, ns.L.SETTING_DESTROY_QUALITY))

    local window = section(columns[1], ns.L.SECTION_WINDOW)
    source = Kit.Dropdown(window.body, DROPDOWN, sourceChoices,
        function()
            local active = ns.Prices.Active()
            if active and active.key == Storage.account.priceSource then return active.key end
            return "auto"
        end,
        ns.Prices.SetSource)
    sourceRow = setting(window, ns.L.SETTING_PRICE_SOURCE, ns.L.SETTING_PRICE_SOURCE_HELP, source)
    setting(window, ns.L.SETTING_THEME, nil, Kit.Dropdown(window.body, DROPDOWN,
        Theme.Choices(), Theme.Get, Theme.Set))
    setting(window, ns.L.SETTING_SCALE, nil, Kit.Slider(window.body, SLIDER,
        SCALE_MIN, SCALE_MAX, SCALE_STEP,
        function() return Storage.account.windowScale end,
        Workbench.SetScale))
    setting(window, ns.L.SETTING_MINIMAP, nil, Kit.Switch(window.body,
        function() return not Storage.account.minimap.hide end,
        function(on)
            Storage.account.minimap.hide = not on
            ns.Minimap.SetShown(on)
        end))
    setting(window, ns.L.SETTING_WORKBENCH, ns.L.SETTING_WORKBENCH_HELP, Kit.Switch(window.body,
        function() return Storage.account.workbench end,
        function(on) ns.UI.UseWorkbench(on) end))

    local blacklist = section(columns[2], ns.L.SECTION_BLACKLIST)
    quickRow = setting(blacklist, ns.L.SETTING_QUICKADD, quickAddHelp(),
        Kit.Segmented(blacklist.body, QUICKADDS,
            function() return Storage.account.quickAddBinding end,
            function(value)
                Storage.account.quickAddBinding = value
                Workbench.Refresh()
            end,
            nil, ns.L.SETTING_QUICKADD))
    profiles = add(blacklist, Panel.BuildProfiles(blacklist.body, CARD_WIDTH - 2))
    transfer = add(blacklist, Panel.BuildTransfer(blacklist.body, CARD_WIDTH - 2))

    local messages = section(columns[2], ns.L.SECTION_NOTIFICATIONS)
    setting(messages, ns.L.SETTING_ANNOUNCE, ns.L.SETTING_ANNOUNCE_HELP,
        buildAnnounce(messages.body))

    review = Panel.BuildReview(parent)
    parent:SetScript("OnHide", Panel.Abandon)
end

local function refresh()
    local reviewing = Panel.Reviewing()
    scroller:SetShown(not reviewing)
    review:SetShown(reviewing)
    if reviewing then
        review:Refresh()
        return
    end
    for _, control in ipairs(controls) do control:Refresh() end
    local found = ns.Prices.Sources()[1] ~= nil
    source:SetEnabled(found)
    sourceRow:SetHelp(found and ns.L.SETTING_PRICE_SOURCE_HELP or ns.L.PRICE_SOURCE_NONE)
    quickRow:SetHelp(quickAddHelp())
    profiles:Refresh()
    transfer:Refresh()
    local span = 0
    for index, column in ipairs(columns) do
        local y = 0
        for _, card in ipairs(column) do
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", scroller.canvas, "TOPLEFT",
                (index - 1) * (CARD_WIDTH + Workbench.Metrics.gap), -y)
            for _, row in ipairs(card.settings) do row:Fit() end
            card:Layout()
            y = y + card:GetHeight() + CARD_GAP
        end
        span = math.max(span, y - CARD_GAP)
    end
    scroller:SetContentHeight(span)
end

Workbench.RegisterPage("options", { build = build, refresh = refresh, leave = Panel.Abandon })
