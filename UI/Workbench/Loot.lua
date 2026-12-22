local addonName, ns = ...
local Workbench, Storage, Prices = ns.Workbench, ns.Storage, ns.Prices
local Filter, History = ns.Filter, ns.History
local Theme, Kit = Workbench.Theme, Workbench.Kit

local QUALITIES = { 0, 1, 2, 3, 4 }
local UNAUCTIONABLE = { [1] = "PRICE_BOP", [4] = "PRICE_QUEST" }
local SEARCH_DELAY = 0.25
local RESET_GAP = 10
local WEEK_SPAN = 7 * 24 * 60 * 60
local SEPARATOR = " \194\183 "
local TOOLBAR = 24
local TOOLBAR_GAP = 9
local FOOTER = 29
local SEARCH_WIDTH = 160
local SWATCH = 14
local SWATCH_GAP = 5
local CAPTION_GAP = 6
local PANEL_PAD = 14
local PANEL_GAP = 11
local PANEL_ICON = 38
local PANEL_HEADER = 46
local PANEL_BUTTON = 29
local PICK_HEADING = 18
local PICK_ROW = 22
local PICK_ICON = 16
local PICK_GAP = 7
local LINK_GAP = 4
local SOURCE_SHIFT = 20
local RULE_GAP = 10

local Items = { search = "", qualities = {} }
Workbench.Items = Items

local pages = {}
local searchQueued = false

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

local function looted(key, itemID, record)
    return inWindow(record.seen)
        and not (Storage.IsBlacklisted(key) or Filter.IsQuestItem(itemID))
end

local function auctionValue(entry)
    if entry.unauctionable then return ns.L[entry.unauctionable] end
    return Prices.Auction(entry.itemID, entry.link)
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
    local entries, total = {}, 0
    page.watch:Reset()
    for key, record in pairs(spec.source()) do
        local itemID = tonumber(key)
        if spec.lists(key, itemID, record) then
            total = total + 1
            local name, link, quality, _, _, class, _, _, _, _, _, bind = ns.ItemInfo(itemID)
            if not name then page.watch:Await(itemID) end
            if matches(key, name, quality, search) then
                entries[#entries + 1] = {
                    key = key, itemID = itemID, name = name, link = link, quality = quality,
                    class = class, unauctionable = UNAUCTIONABLE[bind],
                    seen = record.seen or 0, count = spec.count(record),
                }
            end
        end
    end
    local column = page.columns[page.sort.index]
    if column then
        for _, entry in ipairs(entries) do entry.rank = column.rank(entry) end
        local descending = page.sort.descending
        table.sort(entries, function(a, b)
            if a.rank == b.rank then return a.key < b.key end
            if a.rank == nil then return false end
            if b.rank == nil then return true end
            if descending then return a.rank > b.rank end
            return a.rank < b.rank
        end)
    else
        table.sort(entries, spec.before)
    end
    page.entries, page.total = entries, total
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
    page.count:SetValue(tostring(entry.count))
    page.vendor:SetValue(Kit.Money(Prices.Vendor(entry.itemID)))
    local auction = auctionValue(entry)
    if type(auction) == "string" then
        page.auction:SetValue(auction, "muted")
    else
        page.auction:SetValue(Kit.Money(auction))
    end
    local last = page.auction
    local source = Prices.Active()
    page.source:SetShown(source ~= nil)
    if source then
        page.source:SetValue(source.label)
        last = page.source
    end
    page.action:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -PANEL_GAP)
    page.hint:SetText(string.format(ns.L[page.spec.quickHint], Items.QuickLabel()))
    if not page.rule then return end
    local match = Filter.Deciding(entry.itemID)
    if match then
        page.rule:SetText(string.format(ns.L.ITEM_RULE_MATCH, Storage.RuleLabel(match)))
    else
        page.rule:SetText(ns.L.ITEM_RULE_NONE)
    end
end

local function pickRow(page, index)
    local row = page.picks[index]
    if row then return row end
    local canvas = page.picked.canvas
    row = CreateFrame("Frame", nil, canvas)
    row:SetHeight(PICK_ROW)
    row:SetPoint("TOPLEFT", canvas, "TOPLEFT", 0, -(index - 1) * PICK_ROW)
    row:SetPoint("TOPRIGHT", canvas, "TOPRIGHT", 0, -(index - 1) * PICK_ROW)
    row.icon = Kit.Icon(row, PICK_ICON)
    row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.name = Kit.Text(row, "item")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", PICK_GAP, 0)
    row.name:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    page.picks[index] = row
    return row
end

local function showPanel(page)
    local keys = page.list:Checked()
    local count = #keys
    if count == 1 then page.list:Select(keys[1]) end
    page.selection:SetShown(count > 1)
    if count < 2 then
        showDetail(page)
        return
    end
    page.detail:Hide()
    page.none:Hide()
    local ticked = {}
    for _, key in ipairs(keys) do ticked[key] = true end
    local shown, vendor, auction, label = 0, nil, nil, nil
    for _, entry in ipairs(page.entries) do
        if ticked[entry.key] then
            shown = shown + 1
            local row = pickRow(page, shown)
            row.icon:SetItem(entry.itemID, entry.quality)
            row.name:SetText(entry.name or ("item:" .. tostring(entry.key)))
            Theme.Quality(row.name, entry.quality)
            row:Show()
            local price = Prices.Vendor(entry.itemID)
            if price then vendor = (vendor or 0) + price end
            local value = auctionValue(entry)
            if type(value) == "number" then
                auction = (auction or 0) + value
            elseif shown == 1 then
                label = value
            elseif value ~= label then
                label = nil
            end
        end
    end
    for index = shown + 1, #page.picks do page.picks[index]:Hide() end
    page.heading:SetText(string.format(ns.L.ITEMS_SELECTED, count):upper())
    page.picked:SetHeight(math.min(shown, page.fits) * PICK_ROW)
    page.picked:SetContentHeight(shown * PICK_ROW)
    page.vendorTotal:SetValue(Kit.Money(vendor))
    if label and not auction then
        page.auctionTotal:SetValue(label, "muted")
    else
        page.auctionTotal:SetValue(Kit.Money(auction))
    end
    page.bulk:SetText(string.format(ns.L[page.spec.bulkLabel], count))
end

--- Counts the items a tab lists before the search and quality filters, for the tab's count in
--- the header.
--- @param tab string "loot" or "blacklist"
--- @return number total
function Items.TabTotal(tab)
    local total = 0
    if tab == "blacklist" then
        for _ in pairs(Storage.Blacklist()) do total = total + 1 end
        return total
    end
    for key, record in pairs(Storage.History()) do
        if looted(key, tonumber(key), record) then total = total + 1 end
    end
    return total
end

--- Tells whether a click is the quick-click the player chose in the options.
--- @param button string mouse button of the click, "LeftButton" or "RightButton"
--- @return boolean quick
function Items.QuickBinding(button)
    local binding = Storage.account.quickAddBinding
    if binding == "RIGHT" then return button == "RightButton" end
    if button ~= "LeftButton" then return false end
    if binding == "SHIFT" then return IsShiftKeyDown() end
    return IsControlKeyDown()
end

--- Names the quick-click the player chose in the options, for hints ("Shift-click").
--- @return string label
function Items.QuickLabel()
    return ns.L["QUICKADD_" .. Storage.account.quickAddBinding]
end

--- Unticks every row and scrolls back to the first row on every items page.
function Items.ClearSelection()
    for _, page in ipairs(pages) do
        page.list:ClearChecked()
        page.list:ScrollTo(1)
    end
end

local function act(page, keys)
    local blacklist, before = Storage.Blacklist(), {}
    for _, key in ipairs(keys) do
        before[key] = blacklist[key] or false
        page.spec.act(key)
    end
    local selected = page.list:Selected()
    if before[selected] ~= nil then
        page.slot = 1
        for _, entry in ipairs(page.entries) do
            if entry.key == selected then break end
            if before[entry.key] == nil then page.slot = page.slot + 1 end
        end
    end
    ns.Resync()
    Workbench.Refresh()
    local title = Kit.Count("COUNT_ITEMS", #keys)
    if #keys == 1 then title = ns.ItemInfo(tonumber(keys[1])) or ("item:" .. keys[1]) end
    Kit.Toast(title, ns.L[page.spec.doneLabel], function()
        for key, record in pairs(before) do
            Storage.RestoreBlacklist(key, record or nil)
        end
        ns.Resync()
        Workbench.Refresh()
    end)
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
    page.sort = {}
    page.columns = {
        {
            label = ns.L.COL_ITEM, width = 0.43, kind = "item", sortable = true,
            rank = function(entry) return entry.name and entry.name:lower() end,
        },
        {
            label = ns.L[spec.countLabel], width = 0.13, align = "RIGHT", role = "secondary",
            value = function(entry) return tostring(entry.count) end,
            sortable = true, highFirst = true,
            rank = function(entry) return entry.count end,
        },
        {
            label = ns.L.COL_VENDOR, width = 0.22, align = "RIGHT", kind = "money",
            value = function(entry) return Prices.Vendor(entry.itemID) end,
            sortable = true, highFirst = true,
            rank = function(entry) return Prices.Vendor(entry.itemID) end,
        },
        {
            label = ns.L.COL_AUCTION, width = 0.22, align = "RIGHT", kind = "money",
            value = auctionValue, tooltip = auctionLegend,
            sortable = true, highFirst = true,
            rank = function(entry)
                local value = auctionValue(entry)
                return type(value) == "number" and value or nil
            end,
        },
    }
    page.list = Kit.Table(parent, {
        check = true,
        columns = page.columns,
        onSort = function(index)
            local sort = page.sort
            if sort.index == index then
                sort.descending = not sort.descending
            else
                sort.index, sort.descending = index, page.columns[index].highFirst or false
            end
            page.list:SetSort(sort.index, sort.descending)
            page.list:ScrollTo(1)
            Workbench.Refresh()
        end,
        onClick = function(entry, button)
            if Items.QuickBinding(button) then
                act(page, { entry.key })
                return true
            end
            local count = #page.list:Checked()
            if button == "RightButton" or IsModifierKeyDown() or count > 1 then
                page.list:ToggleChecked(entry.key)
                showPanel(page)
                return true
            end
            if count == 1 then page.list:ClearChecked() end
        end,
        onSelect = function()
            showPanel(page)
        end,
        onCheck = function()
            showPanel(page)
        end,
    })
    page.list:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(TOOLBAR + TOOLBAR_GAP))
    page.list:SetSize(width, Workbench.Metrics.height - TOOLBAR - TOOLBAR_GAP - FOOTER)
end

local function buildFooter(page, parent, width)
    local middle = math.floor(FOOTER / 2)
    page.status = Kit.Text(parent, "body", "secondary")
    page.status:SetPoint("LEFT", parent, "BOTTOMLEFT", 0, middle)

    page.reset = Kit.Button(parent, ns.L.CLEAR_FILTERS, function()
        Items.search, Items.qualities = "", {}
        page.sort = {}
        page.list:SetSort()
        Items.ClearSelection()
        Workbench.Refresh()
    end, "link")

    if not page.spec.history then return end
    page.clearHistory = Kit.Button(parent, ns.L.CLEAR_HISTORY, function()
        Kit.Dialog({
            heading = ns.L.CLEAR_HISTORY,
            body = ns.L.CLEAR_HISTORY_CONFIRM,
            confirm = ns.L.CLEAR_HISTORY,
            variant = "danger",
            onConfirm = function()
                History.Clear()
                Items.ClearSelection()
                Workbench.Refresh()
            end,
            dismiss = CANCEL,
        })
    end, "link")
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
    page.source = stat(ns.L.SETTING_PRICE_SOURCE)
    page.source.label:SetPoint("RIGHT", page.source, "CENTER", SOURCE_SHIFT, 0)
    page.source.value:SetPoint("LEFT", page.source, "CENTER", SOURCE_SHIFT, 0)

    page.action = Kit.Button(detail, ns.L[spec.actionLabel],
        function() act(page, { page.list:Selected() }) end, spec.actionVariant, inner)
    page.action:SetHeight(PANEL_BUTTON)
    page.hint = Kit.Text(detail, "body", "secondary")
    page.hint:SetPoint("TOPLEFT", page.action, "BOTTOMLEFT", 0, -PANEL_GAP)
    page.hint:SetWidth(inner)
    page.hint:SetWordWrap(true)
    page.hint:SetSpacing(3)

    local selection = CreateFrame("Frame", nil, card.body)
    selection:SetAllPoints(detail)
    page.selection = selection
    page.heading = Kit.Text(selection, "heading", "text")
    page.heading:SetPoint("TOPLEFT", selection, "TOPLEFT", 0, 0)
    page.heading:SetWidth(inner)
    page.picks = {}
    page.picked = Kit.Scroller(selection)
    page.picked:SetPoint("TOPLEFT", selection, "TOPLEFT", 0, -(PICK_HEADING + PANEL_GAP))
    page.picked:SetPoint("TOPRIGHT", selection, "TOPRIGHT", 0, -(PICK_HEADING + PANEL_GAP))
    page.vendorTotal = Kit.Stat(selection, ns.L.TOTAL_VENDOR)
    page.vendorTotal:SetPoint("TOPLEFT", page.picked, "BOTTOMLEFT", 0, 0)
    page.vendorTotal:SetPoint("TOPRIGHT", page.picked, "BOTTOMRIGHT", 0, 0)
    Kit.Rule(page.vendorTotal, "TOP")
    page.auctionTotal = Kit.Stat(selection, ns.L.TOTAL_AUCTION)
    page.auctionTotal:SetPoint("TOPLEFT", page.vendorTotal, "BOTTOMLEFT", 0, 0)
    page.auctionTotal:SetPoint("TOPRIGHT", page.vendorTotal, "BOTTOMRIGHT", 0, 0)
    page.bulk = Kit.Button(selection, "",
        function() act(page, page.list:Checked()) end, spec.actionVariant, inner)
    page.bulk:SetHeight(PANEL_BUTTON)
    page.bulk:SetPoint("TOPLEFT", page.auctionTotal, "BOTTOMLEFT", 0, -PANEL_GAP)
    local clear = Kit.Button(selection, ns.L.CLEAR_SELECTION, function()
        Items.ClearSelection()
        Workbench.Refresh()
    end, "link")
    clear:SetPoint("TOP", page.bulk, "BOTTOM", 0, -LINK_GAP)
    page.fits = math.floor((metrics.height - 2 - PANEL_PAD * 2 - PICK_HEADING - PANEL_GAP * 2
        - page.vendorTotal:GetHeight() * 2 - PANEL_BUTTON - LINK_GAP - clear:GetHeight()) / PICK_ROW)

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
    page.watch = Kit.ItemWatch(parent)
    pages[#pages + 1] = page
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
    local listed = {}
    for _, entry in ipairs(page.entries) do listed[entry.key] = true end
    for _, key in ipairs(page.list:Checked()) do
        if not listed[key] then page.list:ToggleChecked(key) end
    end
    page.list:SetRows(page.entries)
    if not selectedEntry(page) then
        local entry = page.entries[math.min(page.slot or 1, #page.entries)]
        page.list:Select(entry and entry.key)
    end
    page.slot = nil
    if filtering() then
        page.status:SetText(string.format(ns.L.STATUS_FILTERED, #page.entries, page.total))
    else
        page.status:SetText(Kit.Count("COUNT_ITEMS", page.total))
    end
    page.reset:SetShown(filtering() or page.sort.index ~= nil)
    page.reset:SetPoint("LEFT", page.status, "LEFT", page.status:GetStringWidth() + RESET_GAP, 0)
    if page.clearHistory then page.clearHistory:SetShown(next(Storage.History()) ~= nil) end
    showPanel(page)
end

--- Makes an items page: the search and quality toolbar, the item table, the footer and the side
--- panel that the Loot and Blacklist tabs share. The search text and quality filter are common
--- to every items page.
---
--- spec fields:
---   source         fun(): table the saved records to list, keyed by item key
---   lists          fun(key, itemID, record): boolean predicate, whether the record is on this
---                  page
---   count          fun(record): number the value of the count column
---   before         fun(a, b): boolean comparator for table.sort over the listed entries; an
---                  entry has key, itemID, name, link, quality, class, seen and count
---   empty          fun(): string text shown when the page has no records
---   act            fun(key) the page's action on one item
---   countLabel     locale key, heading of the count column and label of the count in the side
---                  panel
---   actionLabel    locale key, label of the side panel's button for one item
---   bulkLabel      locale key, format with one %d, label of the side panel's button for the
---                  ticked items
---   doneLabel      locale key of the detail line in the toast shown after the action
---   quickHint      locale key, format with one %s for the quick-click name, shown under the
---                  side panel's button
---   actionVariant  Kit.Button variant of both side panel buttons
---   history        true adds the period filter, the Clear history button and the side panel's
---                  line naming the rule that matches the item
--- @param spec table
--- @return table page for Workbench.RegisterPage
function Items.Page(spec)
    local page = { spec = spec, entries = {}, total = 0 }
    return {
        build = function(parent) build(page, parent) end,
        refresh = function() refresh(page) end,
        leave = Items.ClearSelection,
    }
end

Workbench.RegisterPage("loot", Items.Page({
    source = Storage.History,
    lists = looted,
    count = function(record) return record.count end,
    before = function(a, b)
        if a.seen == b.seen then return a.key < b.key end
        return a.seen > b.seen
    end,
    empty = function()
        local window = Storage.account.lootWindow
        if window ~= "ALL" and next(Storage.History()) ~= nil then
            return ns.L["EMPTY_" .. window]
        end
        return ns.L.EMPTY_LOOT
    end,
    act = Storage.Add,
    countLabel = "COL_LOOTED",
    actionLabel = "BLACKLIST_ADD",
    bulkLabel = "BLACKLIST_COUNT",
    doneLabel = "BLACKLIST_ADDED",
    quickHint = "SETTING_QUICKADD_HELP",
    actionVariant = "primary",
    history = true,
}))
