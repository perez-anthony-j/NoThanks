local addonName, ns = ...
local UI, Storage, Prices = ns.UI, ns.Storage, ns.Prices
local Filter, History = ns.Filter, ns.History

local ROW_HEIGHT = 22
local VISIBLE_ROWS = 12
local ICON_X = 4
local ICON_SIZE = 18
local NAME_INSET = ICON_X + ICON_SIZE + 6
local COLUMN_GAP = 8
local COLUMN_PAD = 6
local COUNT_WIDTH_LOOT = 56
local COUNT_WIDTH_BLACKLIST = 78
local MONEY_WIDTH = 92
local GUTTER_SPAN = 12
local REFRESH_DELAY = 0.3
local WEEK_SPAN = 7 * 24 * 60 * 60
local UNAUCTIONABLE = { [1] = "PRICE_BOP", [4] = "PRICE_QUEST" }
local AUCTION_LEGEND = {
    { "LEGEND_BOP", "PRICE_BOP" },
    { "LEGEND_QUEST", "PRICE_QUEST" },
}

local List = {}
UI.List = List

local pool = {}
local entries = {}
local selected = {}
local offset = 0
local panel, headers, empty, bar, rowWidth
local renderRows
local currentTab = "loot"
local unfilteredTotal = 0
local unresolved = false
local refreshQueued = false

local function columnSlots(container, nameFont, valueFont)
    local slots = {
        name = UI.Text(container, nameFont),
        count = UI.Text(container, valueFont),
        vendor = UI.Text(container, valueFont),
        auction = UI.Text(container, valueFont),
    }
    slots.auction:SetPoint("RIGHT", container, "RIGHT", -COLUMN_PAD, 0)
    slots.auction:SetWidth(MONEY_WIDTH)
    slots.vendor:SetPoint("RIGHT", slots.auction, "LEFT", -COLUMN_GAP, 0)
    slots.vendor:SetWidth(MONEY_WIDTH)
    slots.count:SetPoint("RIGHT", slots.vendor, "LEFT", -COLUMN_GAP, 0)
    slots.count:SetWidth(COUNT_WIDTH_LOOT)
    slots.name:SetPoint("LEFT", container, "LEFT", NAME_INSET, 0)
    slots.name:SetPoint("RIGHT", slots.count, "LEFT", -COLUMN_GAP, 0)
    slots.name:SetJustifyH("LEFT")
    slots.count:SetJustifyH("RIGHT")
    slots.vendor:SetJustifyH("RIGHT")
    slots.auction:SetJustifyH("RIGHT")
    for _, slot in pairs(slots) do slot:SetWordWrap(false) end
    return slots
end

local function countWidth(tab)
    if tab == "blacklist" then return COUNT_WIDTH_BLACKLIST end
    return COUNT_WIDTH_LOOT
end

local function priceLegend(slot, title)
    local hotspot = CreateFrame("Button", nil, headers)
    hotspot:SetPoint("TOP", headers, "TOP", 0, 0)
    hotspot:SetPoint("BOTTOM", headers, "BOTTOM", 0, 0)
    hotspot:SetPoint("LEFT", slot, "LEFT", 0, 0)
    hotspot:SetPoint("RIGHT", slot, "RIGHT", 0, 0)
    hotspot:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(title)
        for _, pair in ipairs(AUCTION_LEGEND) do
            GameTooltip:AddLine(string.format(ns.L[pair[1]], ns.L[pair[2]]),
                UI.C.muted[1], UI.C.muted[2], UI.C.muted[3], true)
        end
        GameTooltip:Show()
    end)
    UI.Unhover(hotspot, function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
end

function List.QuickBinding(button)
    local binding = Storage.account.quickAddBinding
    if binding == "RIGHT" then return button == "RightButton" end
    if button ~= "LeftButton" then return false end
    if binding == "SHIFT" then return IsShiftKeyDown() end
    return IsControlKeyDown()
end

local function quickToggle(key)
    if currentTab == "blacklist" then
        Storage.Remove(key)
    else
        Storage.Add(key)
    end
    List.ClearSelection()
    ns.Resync()
    UI.Refresh()
end

local function createRow(slot)
    local row = CreateFrame("Button", nil, panel)
    row:SetSize(rowWidth, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", panel, "TOPLEFT", 1, -1 - (slot - 1) * ROW_HEIGHT)

    row.stripe = row:CreateTexture(nil, "BACKGROUND")
    row.stripe:SetAllPoints(row)
    if slot % 2 == 0 then
        row.stripe:SetColorTexture(1, 1, 1, 0.035)
    else
        row.stripe:SetColorTexture(0, 0, 0, 0)
    end
    row.hover = row:CreateTexture(nil, "BORDER")
    row.hover:SetAllPoints(row)
    row.hover:SetColorTexture(1, 1, 1, 0.07)
    row.hover:Hide()
    row.fill = row:CreateTexture(nil, "BORDER")
    row.fill:SetAllPoints(row)
    row.fill:SetColorTexture(UI.C.accent[1], UI.C.accent[2], UI.C.accent[3], 0.22)
    row.fill:Hide()
    row.accent = row:CreateTexture(nil, "ARTWORK")
    row.accent:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    row.accent:SetSize(3, ROW_HEIGHT)
    row.accent:SetColorTexture(UI.C.accent[1], UI.C.accent[2], UI.C.accent[3], 1)
    row.accent:Hide()

    row.icon = row:CreateTexture(nil, "OVERLAY")
    row.icon:SetSize(ICON_SIZE, ICON_SIZE)
    row.icon:SetPoint("LEFT", row, "LEFT", ICON_X, 0)
    row.columns = columnSlots(row, "GameFontNormalSmall", "GameFontHighlightSmall")

    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(self, button)
        if List.QuickBinding(button) then
            quickToggle(self.key)
            return
        end
        selected[self.key] = not selected[self.key] or nil
        renderRows()
        UI.SyncBulkAction()
    end)
    row:SetScript("OnEnter", function(self)
        self.hover:Show()
        if not self.link then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(self.link)
        GameTooltip:Show()
    end)
    UI.Unhover(row, function(self)
        self.hover:Hide()
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    return row
end

local function setMoney(fontString, copper)
    local text, r, g, b = UI.MoneyShort(copper)
    fontString:SetText(text)
    fontString:SetTextColor(r, g, b)
end

local function updateRow(row, entry)
    local columns = row.columns
    row.key = entry.key
    row.link = entry.link
    row.icon:SetTexture(ns.ItemIcon(entry.itemID) or "Interface\\Icons\\INV_Misc_QuestionMark")
    columns.name:SetText(entry.name or ("item:" .. tostring(entry.key)))
    UI.Color(columns.name, entry.quality)
    columns.count:SetText(entry.count and tostring(entry.count) or "")
    setMoney(columns.vendor, entry.itemID and Prices.Vendor(entry.itemID) or nil)
    local unauctionable = entry.itemID and UNAUCTIONABLE[select(12, ns.ItemInfo(entry.itemID))]
    if unauctionable then
        columns.auction:SetText(ns.L[unauctionable])
        columns.auction:SetTextColor(UI.C.priceNone[1], UI.C.priceNone[2], UI.C.priceNone[3])
    else
        setMoney(columns.auction, entry.itemID and Prices.Auction(entry.itemID, entry.link) or nil)
    end
    if selected[entry.key] then
        row.fill:Show()
        row.accent:Show()
    else
        row.fill:Hide()
        row.accent:Hide()
    end
end

function renderRows()
    local total = #entries
    local maxOffset = math.max(0, total - VISIBLE_ROWS)
    if offset > maxOffset then offset = maxOffset end
    if offset < 0 then offset = 0 end
    for slot = 1, VISIBLE_ROWS do
        local entry = entries[slot + offset]
        if entry then
            updateRow(pool[slot], entry)
            pool[slot]:Show()
        else
            pool[slot]:Hide()
        end
    end
    bar.Paint(VISIBLE_ROWS, total, offset)
end

local function matches(key, name, quality, search, qualities)
    if search ~= "" then
        if name then
            if not name:lower():find(search, 1, true) then return false end
        elseif not tostring(key):find(search, 1, true) then
            return false
        end
    end
    if quality and next(qualities) and not qualities[quality] then return false end
    return true
end

local function inWindow(seen)
    local window = Storage.account.lootWindow
    if window == "ALL" then return true end
    if not seen or seen == 0 then return false end
    if window == "SESSION" then return seen >= History.SessionStart end
    return seen >= time() - WEEK_SPAN
end

local function listed(key, itemID, blacklisted)
    if blacklisted then return true end
    return not (Storage.IsBlacklisted(key) or Filter.IsQuestItem(itemID))
end

function List.Build(tab, search, qualities)
    currentTab = tab
    entries = {}
    unfilteredTotal = 0
    unresolved = false
    search = (search or ""):lower()
    local blacklisted = (tab == "blacklist")
    local source = blacklisted and Storage.Blacklist() or Storage.History()
    for key, record in pairs(source) do
        local itemID = tonumber(key)
        if (blacklisted or inWindow(record.seen)) and listed(key, itemID, blacklisted) then
            unfilteredTotal = unfilteredTotal + 1
            local name, link, quality = ns.ItemInfo(itemID)
            if not name then unresolved = true end
            if matches(key, name, quality, search, qualities) then
                entries[#entries + 1] = {
                    key = key, itemID = itemID, name = name, link = link,
                    quality = quality, seen = record.seen or 0,
                    count = blacklisted and (record.skipped or 0) or record.count,
                }
            end
        end
    end
    if blacklisted then
        table.sort(entries, function(a, b) return (a.name or a.key) < (b.name or b.key) end)
    else
        table.sort(entries, function(a, b) return a.seen > b.seen end)
    end
end

function List.Selected()
    local keys = {}
    for key in pairs(selected) do keys[#keys + 1] = key end
    return keys
end

function List.ClearSelection()
    selected = {}
    offset = 0
end


function List.Counts()
    return #entries, unfilteredTotal
end

function List.TabTotal(tab)
    local total = 0
    if tab == "blacklist" then
        for _ in pairs(Storage.Blacklist()) do total = total + 1 end
        return total
    end
    for key, record in pairs(Storage.History()) do
        if inWindow(record.seen) and listed(key, tonumber(key), false) then
            total = total + 1
        end
    end
    return total
end

function List.Attach(parent, metrics)
    rowWidth = metrics.listWidth - GUTTER_SPAN - 2

    panel = CreateFrame("Frame", nil, parent)
    panel:SetPoint("TOPLEFT", parent, "TOPLEFT", metrics.pad, metrics.listTop)
    panel:SetSize(metrics.listWidth, VISIBLE_ROWS * ROW_HEIGHT + 2)
    UI.Fill(panel, UI.C.content, 0.45)
    UI.Edge(panel, UI.C.borderDim)
    panel:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    panel:SetScript("OnEvent", function()
        if not panel:IsVisible() or not unresolved or refreshQueued then return end
        refreshQueued = true
        C_Timer.After(REFRESH_DELAY, function()
            refreshQueued = false
            if panel:IsVisible() then UI.Refresh() end
        end)
    end)
    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel", function(_, delta)
        offset = offset - delta
        renderRows()
    end)

    headers = CreateFrame("Frame", nil, parent)
    headers:SetPoint("BOTTOMLEFT", panel, "TOPLEFT", 1, metrics.columnGap)
    headers:SetPoint("BOTTOMRIGHT", panel, "TOPRIGHT", -(GUTTER_SPAN + 1), metrics.columnGap)
    headers:SetHeight(metrics.columnH)
    headers.columns = columnSlots(headers, "GameFontDisableSmall", "GameFontDisableSmall")
    headers.columns.name:SetText(ns.L.COL_ITEM:upper())
    headers.columns.vendor:SetText(ns.L.COL_VENDOR:upper())
    headers.columns.auction:SetText(ns.L.COL_AUCTION:upper())
    for _, slot in pairs(headers.columns) do UI.Ink(slot, UI.C.dim) end
    priceLegend(headers.columns.auction, ns.L.COL_AUCTION)
    local rule = headers:CreateTexture(nil, "ARTWORK")
    rule:SetPoint("BOTTOMLEFT", panel, "TOPLEFT", 0, 1)
    rule:SetPoint("BOTTOMRIGHT", panel, "TOPRIGHT", 0, 1)
    rule:SetHeight(1)
    rule:SetColorTexture(UI.C.borderDim[1], UI.C.borderDim[2], UI.C.borderDim[3], 1)

    bar = UI.ScrollBar(panel, function(fraction)
        local target = math.floor(fraction * (#entries - VISIBLE_ROWS) + 0.5)
        if target == offset then return end
        offset = target
        renderRows()
    end)

    for slot = 1, VISIBLE_ROWS do pool[slot] = createRow(slot) end

    empty = UI.Text(panel, "GameFontDisableLarge")
    empty:SetPoint("CENTER", panel, "CENTER", 0, 0)
    empty:SetWidth(metrics.listWidth - 60)
    empty:SetJustifyH("CENTER")
    empty:Hide()
end

function List.Render(tab, emptyMessage)
    local width = countWidth(tab)
    headers.columns.count:SetWidth(width)
    for slot = 1, VISIBLE_ROWS do
        pool[slot].columns.count:SetWidth(width)
    end
    headers.columns.count:SetText(
        ((tab == "blacklist") and ns.L.COL_LEFT or ns.L.COL_LOOTED):upper())
    renderRows()
    if #entries == 0 then
        empty:SetText(emptyMessage)
        empty:Show()
    else
        empty:Hide()
    end
end
