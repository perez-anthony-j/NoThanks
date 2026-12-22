local addonName, ns = ...
local Workbench, Storage, Prices = ns.Workbench, ns.Storage, ns.Prices
local Filter, History = ns.Filter, ns.History
local Theme, Kit = Workbench.Theme, Workbench.Kit

local QUALITIES = { 0, 1, 2, 3, 4 }
local UNAUCTIONABLE = { [1] = "PRICE_BOP", [4] = "PRICE_QUEST" }
local SEARCH_DELAY = 0.25
local INFO_DELAY = 0.3
local WEEK_SPAN = 7 * 24 * 60 * 60
local SEPARATOR = " \194\183 "
local TOOLBAR = 24
local TOOLBAR_GAP = 9
local FOOTER = 29
local SEARCH_WIDTH = 160
local SWATCH = 14
local SWATCH_GAP = 5
local CAPTION_GAP = 6
local STATUS_WIDTH = 112
local ACTION_GAP = 8
local PANEL_PAD = 14
local PANEL_GAP = 11
local PANEL_ICON = 38
local PANEL_HEADER = 46
local PANEL_BUTTON = 29
local SOURCE_SHIFT = 20
local RULE_GAP = 10

local Items = { search = "", qualities = {} }
Workbench.Items = Items

local pages = {}
local searchQueued, infoQueued = false, false

local function filtering()
    return Items.search ~= "" or next(Items.qualities) ~= nil
end

local function matches(key, name, quality, search)
    if search ~= "" then
        if name then
            if not name:lower():find(search, 1, true) then return false end
        elseif not tostring(key):find(search, 1, true) then
            return false
        end
    end
    if quality and next(Items.qualities) and not Items.qualities[quality] then return false end
    return true
end

local function inWindow(seen)
    local window = Storage.account.lootWindow
    if window == "ALL" then return true end
    if not seen or seen == 0 then return false end
    if window == "SESSION" then return seen >= History.SessionStart end
    return seen >= time() - WEEK_SPAN
end

local function actionLabel(spec, count)
    local template = ns.L[spec.actionLabel]
    if count > 0 then return string.format(template, count) end
    return (template:gsub("%s*%(%%d%)", ""))
end

local function auctionValue(entry)
    if entry.unauctionable then return ns.L[entry.unauctionable] end
    return entry.itemID and Prices.Auction(entry.itemID, entry.link) or nil
end

local function auctionLegend()
    return ns.L.COL_AUCTION, string.format(ns.L.LEGEND_BOP, ns.L.PRICE_BOP),
        string.format(ns.L.LEGEND_QUEST, ns.L.PRICE_QUEST)
end

local function selectedEntry(page)
    local key = page.list:Selected()
    for _, entry in ipairs(page.entries) do
        if entry.key == key then return entry end
    end
end

local function collect(page)
    local spec = page.spec
    local search = Items.search:lower()
    local entries, total, unresolved = {}, 0, false
    for key, record in pairs(spec.source()) do
        local itemID = tonumber(key)
        if spec.lists(key, itemID, record) then
            total = total + 1
            local name, link, quality, _, _, class, _, _, _, _, _, bind = ns.ItemInfo(itemID)
            if not name then unresolved = true end
            if matches(key, name, quality, search) then
                entries[#entries + 1] = {
                    key = key, itemID = itemID, name = name, link = link, quality = quality,
                    class = class, unauctionable = UNAUCTIONABLE[bind],
                    seen = record.seen or 0, count = spec.count(record),
                }
            end
        end
    end
    table.sort(entries, spec.before)
    page.entries, page.total, page.unresolved = entries, total, unresolved
end

local function syncActions(page)
    local count = #page.list:Checked()
    page.bulk:SetText(actionLabel(page.spec, count))
    page.bulk:SetEnabled(count > 0)
    page.clear:SetShown(count > 0)
    if page.clearHistory then page.clearHistory:SetShown(next(Storage.History()) ~= nil) end
end

local function showDetail(page)
    local entry = selectedEntry(page)
    page.detail:SetShown(entry ~= nil)
    page.none:SetShown(entry == nil)
    if not entry then return end
    page.icon:SetItem(entry.itemID, entry.quality)
    page.name:SetText(entry.name or ("item:" .. tostring(entry.key)))
    Theme.Quality(page.name, entry.quality)
    local quality = entry.quality and _G["ITEM_QUALITY" .. entry.quality .. "_DESC"]
    if quality and entry.class then
        page.kind:SetText(quality .. SEPARATOR .. entry.class)
    else
        page.kind:SetText(quality or entry.class or "")
    end
    page.count:SetValue(entry.count and tostring(entry.count) or "")
    page.vendor:SetValue(Kit.Money(entry.itemID and Prices.Vendor(entry.itemID) or nil))
    local auction = auctionValue(entry)
    if type(auction) == "string" then
        page.auction:SetValue(auction, "muted")
    else
        page.auction:SetValue(Kit.Money(auction))
    end
    local last = page.auction
    if page.source then
        local source = Prices.Active()
        page.source:SetShown(source ~= nil)
        if source then
            page.source:SetValue(source.label)
            last = page.source
        end
    end
    page.action:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -PANEL_GAP)
    page.hint:SetText(string.format(ns.L.SETTING_QUICKADD_HELP,
        ns.L["QUICKADD_" .. Storage.account.quickAddBinding]))
    if not page.rule then return end
    local match
    for _, rule in ipairs(Storage.Rules()) do
        if Storage.RuleEnabled(rule) and rule.whitelist[entry.key] == nil
            and Filter.Matches(rule, entry.itemID) then
            match = match or rule
            if Storage.RuleMode(rule) == "live" then
                match = rule
                break
            end
        end
    end
    if match then
        page.rule:SetText(string.format(ns.L.ITEM_RULE_MATCH, Storage.RuleLabel(match)))
    else
        page.rule:SetText(ns.L.ITEM_RULE_NONE)
    end
end

function Items.ClearSelection()
    for _, page in ipairs(pages) do
        page.list:ClearChecked()
        page.list:ScrollTo(1)
    end
end

local function act(page, keys)
    for _, key in ipairs(keys) do page.spec.act(key) end
    Items.ClearSelection()
    ns.Resync()
    Workbench.Refresh()
end

local function pickQuality(quality)
    if next(Items.qualities) == nil then
        Items.qualities = { [quality] = true }
    else
        Items.qualities[quality] = not Items.qualities[quality] or nil
    end
    Items.ClearSelection()
    Workbench.Refresh()
end

local function buildToolbar(page, parent, width)
    page.search = Kit.Search(parent, SEARCH_WIDTH, ns.L.SEARCH, function()
        Items.search = page.search:GetText()
        if searchQueued then return end
        searchQueued = true
        C_Timer.After(SEARCH_DELAY, function()
            searchQueued = false
            Items.ClearSelection()
            Workbench.Refresh()
        end)
    end)
    page.search:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)

    local caption = Kit.Text(parent, "small", "muted")
    caption:SetPoint("LEFT", page.search, "RIGHT", Workbench.Metrics.gap, 0)
    caption:SetText(ns.L.FILTER_QUALITY)
    caption:SetWidth(math.ceil(caption:GetStringWidth()) + 2)
    local anchor, gap = caption, CAPTION_GAP
    page.swatches = {}
    for index, quality in ipairs(QUALITIES) do
        local swatch = Kit.Swatch(parent, quality, SWATCH,
            function() return Items.qualities[quality] or next(Items.qualities) == nil end,
            pickQuality)
        swatch:SetPoint("LEFT", anchor, "RIGHT", gap, 0)
        anchor, gap = swatch, SWATCH_GAP
        page.swatches[index] = swatch
    end

    if not page.spec.history then return end
    page.window = Kit.Segmented(parent,
        {
            { value = "SESSION", label = ns.L.WINDOW_SESSION },
            { value = "WEEK", label = ns.L.WINDOW_WEEK },
            { value = "ALL", label = ns.L.WINDOW_ALL },
        },
        function() return Storage.account.lootWindow end,
        function(value)
            Storage.account.lootWindow = value
            Items.ClearSelection()
            Workbench.Refresh()
        end,
        nil, ns.L.FILTER_WINDOW)
    page.window:SetPoint("TOPRIGHT", parent, "TOPLEFT", width, 0)
end

local function buildList(page, parent, width)
    local spec = page.spec
    page.list = Kit.Table(parent, {
        check = true,
        columns = {
            { label = ns.L.COL_ITEM, width = 0.43, kind = "item" },
            {
                label = ns.L[spec.countLabel], width = 0.13, align = "RIGHT", role = "secondary",
                value = function(entry) return entry.count and tostring(entry.count) or "" end,
            },
            {
                label = ns.L.COL_VENDOR, width = 0.22, align = "RIGHT", kind = "money",
                value = function(entry)
                    return entry.itemID and Prices.Vendor(entry.itemID) or nil
                end,
            },
            {
                label = ns.L.COL_AUCTION, width = 0.22, align = "RIGHT", kind = "money",
                value = auctionValue, tooltip = auctionLegend,
            },
        },
        onClick = function(entry, button)
            if ns.UI.List.QuickBinding(button) then
                act(page, { entry.key })
                return true
            end
            if button == "RightButton" or IsModifierKeyDown() then
                page.list:ToggleChecked(entry.key)
                syncActions(page)
                return true
            end
        end,
        onSelect = function() showDetail(page) end,
        onCheck = function() syncActions(page) end,
    })
    page.list:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(TOOLBAR + TOOLBAR_GAP))
    page.list:SetSize(width, Workbench.Metrics.height - TOOLBAR - TOOLBAR_GAP - FOOTER)
end

local function buildFooter(page, parent, width)
    local spec = page.spec
    local middle = math.floor(FOOTER / 2)
    page.status = Kit.Text(parent, "body", "secondary")
    page.status:SetPoint("LEFT", parent, "BOTTOMLEFT", 0, middle)
    page.status:SetWidth(STATUS_WIDTH)

    page.bulk = Kit.Button(parent, actionLabel(spec, 0),
        function() act(page, page.list:Checked()) end, "accent")
    page.bulk:SetPoint("LEFT", page.status, "RIGHT", ACTION_GAP, 0)
    Kit.Tooltip(page.bulk, function(self)
        if not self:IsEnabled() then return ns.L[spec.actionHint] end
    end)

    page.clear = Kit.Button(parent, ns.L.CLEAR_SELECTION, function()
        Items.ClearSelection()
        Workbench.Refresh()
    end, "link")
    page.clear:SetPoint("LEFT", page.bulk, "RIGHT", 0, 0)

    if not spec.history then return end
    StaticPopupDialogs.NOTHANKS_WB_CLEAR_HISTORY = {
        text = ns.L.CLEAR_HISTORY_CONFIRM,
        button1 = ACCEPT,
        button2 = CANCEL,
        whileDead = 1,
        hideOnEscape = 1,
        timeout = 0,
        OnAccept = function()
            History.Clear()
            Items.ClearSelection()
            Workbench.Refresh()
        end,
    }
    page.clearHistory = Kit.Button(parent, ns.L.CLEAR_HISTORY,
        function() StaticPopup_Show("NOTHANKS_WB_CLEAR_HISTORY") end, "link")
    page.clearHistory:SetPoint("RIGHT", parent, "BOTTOMLEFT", width, middle)
end

local function buildPanel(page, parent)
    local spec, metrics = page.spec, Workbench.Metrics
    local inner = metrics.side - 2 - PANEL_PAD * 2
    local card = Kit.Card(parent, nil, metrics.side)
    card:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
    card:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

    page.none = Kit.Text(card.body, "body", "muted")
    page.none:SetPoint("TOPLEFT", card.body, "TOPLEFT", PANEL_PAD, -PANEL_PAD)
    page.none:SetWidth(inner)
    page.none:SetWordWrap(true)
    page.none:SetText(ns.L.ITEM_SELECT_HINT)

    local detail = CreateFrame("Frame", nil, card.body)
    detail:SetPoint("TOPLEFT", card.body, "TOPLEFT", PANEL_PAD, -PANEL_PAD)
    detail:SetPoint("BOTTOMRIGHT", card.body, "BOTTOMRIGHT", -PANEL_PAD, PANEL_PAD)
    page.detail = detail

    page.icon = Kit.Icon(detail, PANEL_ICON)
    page.icon:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, 0)
    page.name = Kit.Text(detail, "itemLarge")
    page.name:SetPoint("TOPLEFT", page.icon, "TOPRIGHT", PANEL_GAP, 0)
    page.name:SetWidth(inner - PANEL_ICON - PANEL_GAP)
    page.name:SetWordWrap(true)
    page.name:SetMaxLines(2)
    page.kind = Kit.Text(detail, "body", "secondary")
    page.kind:SetPoint("TOPLEFT", page.name, "BOTTOMLEFT", 0, -2)
    page.kind:SetWidth(inner - PANEL_ICON - PANEL_GAP)

    local anchor
    local function stat(label)
        local row = Kit.Stat(detail, label)
        if anchor then
            row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, 0)
            row:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, 0)
        else
            row:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -(PANEL_HEADER + PANEL_GAP))
            row:SetPoint("TOPRIGHT", detail, "TOPRIGHT", 0, -(PANEL_HEADER + PANEL_GAP))
            Kit.Rule(row, "TOP")
        end
        anchor = row
        return row
    end
    page.count = stat(ns.L[spec.countLabel])
    page.vendor = stat(ns.L.COL_VENDOR)
    page.auction = stat(ns.L.COL_AUCTION)
    if spec.history then
        page.source = stat(ns.L.SETTING_PRICE_SOURCE)
        page.source.label:SetPoint("RIGHT", page.source, "CENTER", SOURCE_SHIFT, 0)
        page.source.value:SetPoint("LEFT", page.source, "CENTER", SOURCE_SHIFT, 0)
    end

    page.action = Kit.Button(detail, actionLabel(spec, 0),
        function() act(page, { page.list:Selected() }) end, spec.actionVariant, inner)
    page.action:SetHeight(PANEL_BUTTON)
    page.hint = Kit.Text(detail, "body", "secondary")
    page.hint:SetPoint("TOPLEFT", page.action, "BOTTOMLEFT", 0, -PANEL_GAP)
    page.hint:SetWidth(inner)
    page.hint:SetWordWrap(true)
    page.hint:SetSpacing(3)

    if not spec.history then return end
    page.rule = Kit.Text(detail, "small", "muted")
    page.rule:SetPoint("BOTTOMLEFT", detail, "BOTTOMLEFT", 0, 0)
    page.rule:SetWidth(inner)
    page.rule:SetWordWrap(true)
    page.rule:SetSpacing(3)
    local line = detail:CreateTexture(nil, "BORDER")
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT", page.rule, "TOPLEFT", 0, RULE_GAP)
    line:SetPoint("BOTTOMRIGHT", page.rule, "TOPRIGHT", 0, RULE_GAP)
    Theme.Bind(line, "hairline")
end

local function build(page, parent)
    local metrics = Workbench.Metrics
    local width = metrics.width - metrics.side - metrics.gap
    page.frame = parent
    pages[#pages + 1] = page
    parent:SetScript("OnHide", function(self)
        if not self:IsShown() then Items.ClearSelection() end
    end)
    buildToolbar(page, parent, width)
    buildList(page, parent, width)
    buildFooter(page, parent, width)
    buildPanel(page, parent)
end

local function refresh(page)
    collect(page)
    if page.search:GetText() ~= Items.search then page.search:SetText(Items.search) end
    for _, swatch in ipairs(page.swatches) do swatch:Refresh() end
    if page.window then page.window:Refresh() end
    page.list:SetEmptyText(filtering() and ns.L.EMPTY_FILTER or page.spec.empty())
    page.list:SetRows(page.entries)
    if not selectedEntry(page) then
        page.list:Select(page.entries[1] and page.entries[1].key)
    end
    if filtering() then
        page.status:SetText(string.format(ns.L.STATUS_FILTERED, #page.entries, page.total))
    else
        page.status:SetText(string.format(ns.L.STATUS_ALL, page.total))
    end
    syncActions(page)
    showDetail(page)
end

function Items.Page(spec)
    local page = { spec = spec, entries = {}, total = 0, unresolved = false }
    return {
        build = function(parent) build(page, parent) end,
        refresh = function() refresh(page) end,
    }
end

hooksecurefunc(Workbench, "Open", Items.ClearSelection)

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("GET_ITEM_INFO_RECEIVED")
watcher:SetScript("OnEvent", function()
    if infoQueued then return end
    for _, page in ipairs(pages) do
        if page.unresolved and page.frame:IsVisible() then
            infoQueued = true
            C_Timer.After(INFO_DELAY, function()
                infoQueued = false
                if page.frame:IsVisible() then Workbench.Refresh() end
            end)
            return
        end
    end
end)

Workbench.RegisterPage("loot", Items.Page({
    source = Storage.History,
    lists = function(key, itemID, record)
        return inWindow(record.seen)
            and not (Storage.IsBlacklisted(key) or Filter.IsQuestItem(itemID))
    end,
    count = function(record) return record.count end,
    before = function(a, b) return a.seen > b.seen end,
    empty = function()
        local window = Storage.account.lootWindow
        if window ~= "ALL" and next(Storage.History()) ~= nil then
            return ns.L["EMPTY_" .. window]
        end
        return ns.L.EMPTY_LOOT
    end,
    act = Storage.Add,
    countLabel = "COL_LOOTED",
    actionLabel = "BLACKLIST_SELECTED",
    actionHint = "BLACKLIST_HINT",
    actionVariant = "primary",
    history = true,
}))
