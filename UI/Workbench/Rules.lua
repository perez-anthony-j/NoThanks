local addonName, ns = ...
local Workbench, Storage, Filter = ns.Workbench, ns.Storage, ns.Filter
local Theme, Kit = Workbench.Theme, Workbench.Kit

local QUALITIES = { 0, 1, 2, 3, 4 }
local NEW = "new"
local PREVIEW_DELAY = 0.25
local PREVIEW_ROWS = 8
local DECISION_ROWS = 10
local CLASS_MAX = 20
local SUBCLASS_MAX = 64
local QUEST_CLASS = 12
local OBSOLETE = "OBSOLETE"
local PRICE_REJECT = "[^%d%.gscGSC ]"
local STRIP = 24
local STRIP_GAP = 6
local CARD_GAP = 6
local HEAD = 38
local HEAD_PAD = 11
local HEAD_GAP = 10
local NUMBER_WIDTH = 18
local BADGE_WIDTH = 28
local WARN_WIDTH = 8
local EMPTY_HEIGHT = 20
local PAD = 13
local CAPTION = 15
local FIELD_GAP = 10
local SWATCH = 24
local SWATCH_GAP = 5
local LINE = 14
local ITEM_ROW = 20
local ITEM_ICON = 16
local ITEM_GAP = 6
local FOOT = 38
local SIDE_PAD = 14
local MATCH_ROW = 20
local ACTION_WIDTH = 46
local AGO_WIDTH = 38

local state = { conflicts = {}, previewQueued = false, collapsed = false }
local draft = { quality = {}, intent = "skip", mode = "test", scoped = false }
local editor, side = {}, {}
local cards, previewRows, whitelistRows, matchRows = {}, { shown = 0 }, { shown = 0 }, {}
local scroller, newCard, blacklistCard, emptyText
local cardWidth, columnWidth

local function bindingClick()
    return ns.L["QUICKADD_" .. Storage.account.quickAddBinding]
end

local function selectedRule()
    return state.selected and Storage.Rule(state.selected)
end

local function modeChoices()
    return {
        { value = "test", label = ns.L.RULE_MODE_TEST },
        { value = "live", label = ns.L.RULE_MODE_LIVE },
    }
end

local function classChoices()
    local list = { { label = ns.L.RULE_ANY_CLASS } }
    for classID = 0, CLASS_MAX do
        local name = Storage.ClassName(classID)
        if name and classID ~= QUEST_CLASS and not name:find(OBSOLETE, 1, true) then
            list[#list + 1] = { value = classID, label = name }
        end
    end
    return list
end

local function subclassChoices()
    local list = { { label = ns.L.RULE_ANY_SUBCLASS } }
    if draft.classID == nil then return list end
    for subclassID = 0, SUBCLASS_MAX do
        local name = Storage.ClassName(draft.classID, subclassID)
        if name then list[#list + 1] = { value = subclassID, label = name } end
    end
    return list
end

local function draftRule()
    local rule = {
        intent = draft.intent,
        classID = draft.classID,
        subclassID = draft.subclassID,
        equipLoc = draft.equipLoc,
        levelMax = tonumber(editor.level:GetText()),
        priceMax = ns.Copper(editor.price:GetText()),
        whitelist = {},
    }
    for quality in pairs(draft.quality) do
        rule.quality = rule.quality or {}
        rule.quality[quality] = true
    end
    return rule
end

local function priceFault()
    local copper = ns.Copper(editor.price:GetText())
    if copper == nil then
        return editor.price:GetText():match("%S") and ns.L.RULE_PRICE_INVALID
    end
    return copper > ns.CEILING and string.format(ns.L.RULE_PRICE_OVER, ns.Money(ns.CEILING))
end

local function draftChanged()
    local stored = state.editing ~= NEW and Storage.Rule(state.editing) or {}
    local quality = stored.quality or {}
    for _, grade in ipairs(QUALITIES) do
        if (draft.quality[grade] or false) ~= (quality[grade] or false) then return true end
    end
    local price = editor.price:GetText()
    local copper = ns.Copper(price)
    local unparsed = copper == nil and price:match("%S") ~= nil
    local storedMode = stored.id and Storage.RuleMode(stored) or "test"
    return draft.classID ~= stored.classID
        or draft.subclassID ~= stored.subclassID
        or tonumber(editor.level:GetText()) ~= stored.levelMax
        or copper ~= stored.priceMax
        or unparsed
        or draft.intent ~= (stored.intent or "skip")
        or draft.scoped ~= (stored.scoped or false)
        or draft.mode ~= storedMode
end

local function previewPool()
    local seen, pool = {}, {}
    for key in pairs(Storage.History()) do seen[tonumber(key)] = true end
    for _, entry in ipairs(Storage.Log()) do seen[entry.itemID] = true end
    for itemID in pairs(seen) do
        if Filter.IsQuestItem(itemID) == false then pool[#pool + 1] = itemID end
    end
    return pool
end

local function itemRow(rows, index, removable)
    local row = rows[index]
    if row then return row end
    row = CreateFrame("Frame", nil, editor.frame)
    row:SetSize(columnWidth, ITEM_ROW)
    row.icon = Kit.Icon(row, ITEM_ICON)
    row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.label = Kit.Text(row, "item")
    row.label:SetPoint("LEFT", row.icon, "RIGHT", ITEM_GAP, 0)
    row.label:SetPoint("RIGHT", row, "RIGHT", removable and -(ITEM_ICON + ITEM_GAP * 2) or 0, 0)
    if removable then
        row.remove = Kit.IconButton(row, "close", function()
            Storage.RemoveWhitelist(Storage.Rule(state.editing), row.itemID)
            ns.Resync()
            Workbench.Refresh()
        end, ITEM_ICON)
        row.remove:SetPoint("RIGHT", row, "RIGHT", -ITEM_GAP, 0)
        Kit.Tooltip(row.remove, ns.L.RULE_WHITELIST_REMOVE, "ANCHOR_RIGHT")
    end
    rows[index] = row
    return row
end

local function paintItems(rows, entries, shown, removable)
    for index = 1, shown do
        local entry = entries[index]
        local row = itemRow(rows, index, removable)
        row.itemID = entry.itemID
        row.icon:SetItem(entry.itemID, entry.quality)
        row.label:SetText(entry.name or ("item:" .. entry.itemID))
        Theme.Quality(row.label, entry.quality)
        row:Show()
    end
    for index = shown + 1, #rows do rows[index]:Hide() end
    rows.shown = shown
end

local function placeItems(rows, top)
    for index = 1, rows.shown do
        local column, line = (index - 1) % 2, math.floor((index - 1) / 2)
        rows[index]:SetPoint("TOPLEFT", editor.frame, "TOPLEFT",
            PAD + column * (columnWidth + PAD), -(top + line * ITEM_ROW))
    end
    return math.ceil(rows.shown / 2) * ITEM_ROW
end

local function syncPreview()
    local count = editor.previewCount
    if editor.price.fault then
        paintItems(previewRows, nil, 0)
        count:SetText(editor.price.fault)
        Theme.Bind(count, "bad")
        return
    end
    local rule = draftRule()
    local criteria = Filter.Constrained(rule)
    local pool, matched = previewPool(), {}
    if criteria then
        for _, itemID in ipairs(pool) do
            if Filter.Matches(rule, itemID) then
                local name, _, quality = ns.ItemInfo(itemID)
                if not name then state.watch:Await(itemID) end
                matched[#matched + 1] = { itemID = itemID, name = name, quality = quality }
            end
        end
    end
    table.sort(matched, function(a, b)
        return (a.name or tostring(a.itemID)) < (b.name or tostring(b.itemID))
    end)
    paintItems(previewRows, matched, math.min(#matched, PREVIEW_ROWS))
    if not criteria then
        count:SetText(ns.L.RULE_PREVIEW_NONE)
    elseif #matched == 0 then
        count:SetText(#pool == 1 and ns.L.RULE_PREVIEW_EMPTY_ONE
            or string.format(ns.L.RULE_PREVIEW_EMPTY, #pool))
    else
        count:SetText(#pool == 1 and ns.L.RULE_PREVIEW_COUNT_ONE
            or string.format(ns.L.RULE_PREVIEW_COUNT, #matched, #pool))
    end
    Theme.Bind(count, "secondary")
end

local function syncWhitelist()
    local entries = {}
    if state.editing ~= NEW then
        for key in pairs(Storage.Rule(state.editing).whitelist) do
            local itemID = tonumber(key)
            local name, _, quality = ns.ItemInfo(itemID)
            if not name then state.watch:Await(itemID) end
            entries[#entries + 1] = { key = key, itemID = itemID, name = name, quality = quality }
        end
        table.sort(entries, function(a, b) return (a.name or a.key) < (b.name or b.key) end)
    end
    paintItems(whitelistRows, entries, #entries, true)
    editor.whitelistCount:SetText(string.format(ns.L.RULE_WHITELIST, #entries))
    editor.whitelistCount:SetShown(#entries > 0)
end

local function layoutEditor()
    local y = editor.gridBottom
    editor.previewCount:SetPoint("TOPLEFT", editor.frame, "TOPLEFT", PAD, -y)
    y = y + LINE + 4
    y = y + placeItems(previewRows, y)
    if whitelistRows.shown > 0 then
        y = y + FIELD_GAP
        editor.whitelistCount:SetPoint("TOPLEFT", editor.frame, "TOPLEFT", PAD, -y)
        y = y + LINE + 4
        y = y + placeItems(whitelistRows, y)
    end
    y = y + PAD
    editor.foot:SetPoint("TOPLEFT", editor.frame, "TOPLEFT", 0, -y)
    editor.frame:SetHeight(y + FOOT)
end

local function layoutCards()
    local y = 0
    local function place(region, height)
        region:SetPoint("TOPLEFT", scroller.canvas, "TOPLEFT", 0, -y)
        region:SetHeight(height)
        region.top = y
        y = y + height + CARD_GAP
    end
    if newCard:IsShown() then place(newCard, HEAD + editor.frame:GetHeight()) end
    if emptyText:IsShown() then place(emptyText, EMPTY_HEIGHT) end
    for _, card in ipairs(cards) do
        if card:IsShown() then
            local open = card.rule.id == state.editing and not state.collapsed
            place(card, HEAD + (open and editor.frame:GetHeight() or 0))
        end
    end
    place(blacklistCard, HEAD)
    scroller:SetContentHeight(y - CARD_GAP)
end

local function paintForm()
    for _, swatch in ipairs(editor.swatches) do swatch:Refresh() end
    editor.any:SetShown(next(draft.quality) == nil)
    editor.class:Refresh()
    editor.subclass:SetEnabled(draft.classID ~= nil)
    editor.intent:Refresh()
    editor.mode:Refresh()
    editor.scope:Refresh()
    editor.price:SetFault(priceFault())
    editor.save:SetEnabled(Filter.Constrained(draftRule()) and not editor.price.fault)
end

local function ruleChanged()
    paintForm()
    if state.previewQueued then return end
    state.previewQueued = true
    C_Timer.After(PREVIEW_DELAY, function()
        state.previewQueued = false
        if not state.editing then return end
        syncPreview()
        layoutEditor()
        layoutCards()
    end)
end

local function actionText(rule, entry)
    if rule.whitelist[Storage.Key(entry.itemID)] then return ns.L.RULE_ACTION_EXEMPT, "muted" end
    if entry.action == "destroy" then return ns.L.RULE_ACTION_DESTROY, "bad" end
    if entry.action == "flag" then return ns.L.RULE_ACTION_FLAG, "secondary" end
    return ns.L.RULE_ACTION_SKIP, "text"
end

local function warningText(conflict)
    local parts = {}
    if conflict.shadow then
        parts[#parts + 1] = string.format(ns.L.RULE_WARN_UNREACHABLE,
            Storage.RuleLabel(conflict.shadow))
    end
    if conflict.preempted then
        parts[#parts + 1] = string.format(ns.L.RULE_WARN_PREEMPT, conflict.preempted)
    end
    return table.concat(parts, " ")
end

local function otherClaims(rule, itemID)
    local key, names = Storage.Key(itemID), {}
    for _, candidate in ipairs(Storage.Rules()) do
        if candidate.id ~= rule.id and Storage.RuleEnabled(candidate)
            and candidate.whitelist[key] == nil and Filter.Matches(candidate, itemID) then
            names[#names + 1] = Storage.RuleLabel(candidate)
        end
    end
    if #names == 0 then return nil end
    return table.concat(names, ", ")
end

local function calm(self)
    self.glow:Hide()
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

local function matchRow(index)
    local row = matchRows[index]
    if row then return row end
    row = CreateFrame("Button", nil, side.list)
    row:SetHeight(MATCH_ROW)
    row:SetPoint("TOPLEFT", side.list, "TOPLEFT", 0, -(index - 1) * MATCH_ROW)
    row:SetPoint("TOPRIGHT", side.list, "TOPRIGHT", 0, -(index - 1) * MATCH_ROW)
    Kit.Rule(row, "BOTTOM", "hairline")
    row.glow = Kit.Fill(row, "hover")
    row.glow:Hide()
    row.icon = Kit.Icon(row, ITEM_ICON)
    row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.when = Kit.Text(row, "small", "muted")
    row.when:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    row.when:SetWidth(AGO_WIDTH)
    row.when:SetJustifyH("RIGHT")
    row.action = Kit.Text(row, "small")
    row.action:SetPoint("RIGHT", row.when, "LEFT", -ITEM_GAP, 0)
    row.action:SetWidth(ACTION_WIDTH)
    row.action:SetJustifyH("RIGHT")
    row.label = Kit.Text(row, "item")
    row.label:SetPoint("LEFT", row.icon, "RIGHT", ITEM_GAP, 0)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(self, button)
        if not Workbench.Items.QuickBinding(button) then return end
        local rule = selectedRule()
        if rule.whitelist[Storage.Key(self.itemID)] then
            Storage.RemoveWhitelist(rule, self.itemID)
        else
            Storage.AddWhitelist(rule, self.itemID)
        end
        ns.Resync()
        Workbench.Refresh()
    end)
    row:SetScript("OnEnter", function(self)
        self.glow:Show()
        local rule = selectedRule()
        Kit.ItemTooltip(self, self.link)
        local claims = otherClaims(rule, self.itemID)
        if claims then
            local r, g, b = Theme.Color("secondary")
            GameTooltip:AddLine(string.format(ns.L.RULE_WHITELIST_OTHER, claims), r, g, b, true)
        end
        local exempt = rule.whitelist[Storage.Key(self.itemID)] ~= nil
        local r, g, b = Theme.Color("accent")
        local hint = exempt and ns.L.RULE_EXEMPT_UNDO or ns.L.RULE_EXEMPT_ADD
        GameTooltip:AddLine(string.format(hint, bindingClick()), r, g, b, true)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", calm)
    row:SetScript("OnHide", calm)
    matchRows[index] = row
    return row
end

local function paintSide()
    local rule = selectedRule()
    side.hint:SetShown(not rule)
    side.body:SetShown(rule ~= nil)
    if not rule then return end
    side.label:SetText(Storage.RuleLabel(rule))
    side.mode:Refresh()
    local entries, total = Storage.RuleLog(rule.id, DECISION_ROWS)
    local shared, sharedRole
    for index, entry in ipairs(entries) do
        local text, role = actionText(rule, entry)
        if index == 1 then
            shared, sharedRole = text, role
        elseif shared ~= text then
            shared = nil
        end
    end
    for index, entry in ipairs(entries) do
        local row = matchRow(index)
        local name, link, quality = ns.ItemInfo(entry.itemID)
        if not name then state.watch:Await(entry.itemID) end
        local text, role = actionText(rule, entry)
        row.itemID = entry.itemID
        row.link = ns.ItemLink(entry.itemID, link)
        row.icon:SetItem(entry.itemID, quality)
        row.label:SetText(name or ("item:" .. tostring(entry.itemID)))
        Theme.Quality(row.label, quality)
        row.action:SetText(text)
        Theme.Bind(row.action, role)
        row.action:SetShown(shared == nil)
        row.label:SetPoint("RIGHT", shared and row.when or row.action, "LEFT", -ITEM_GAP, 0)
        row.when:SetText(Kit.Ago(entry.at))
        row:Show()
    end
    for index = #entries + 1, #matchRows do matchRows[index]:Hide() end
    side.list:SetHeight(math.max(1, #entries * MATCH_ROW))
    side.list:SetShown(#entries > 0)
    side.action:SetText(shared or "")
    if shared then Theme.Bind(side.action, sharedRole) end
    side.exempt:SetText(string.format(ns.L.RULE_LOG_HINT, bindingClick()))
    side.exempt:SetShown(#entries > 0)
    if total == 0 then
        side.count:SetText(ns.L.RULE_LOG_EMPTY)
    elseif total == 1 then
        side.count:SetText(ns.L.RULE_LOG_COUNT_ONE)
    else
        side.count:SetText(string.format(ns.L.RULE_LOG_COUNT, #entries, total))
    end
    local conflict = state.conflicts[rule.id]
    side.warning:SetText(conflict and warningText(conflict) or "")
end

local function move(card, delta)
    Storage.MoveRule(card.rule.id, delta)
    ns.Resync()
    Workbench.Refresh()
end

local openEditor, saveRule, refresh

local function openTarget(target)
    local rule = target ~= NEW and Storage.Rule(target) or nil
    state.selected = rule and rule.id
    openEditor(rule)
end

local function requestEditor(target)
    if not (state.editing and draftChanged()) then return openTarget(target) end
    state.pending = target
    local editing = state.editing ~= NEW and Storage.Rule(state.editing)
    Kit.Dialog({
        heading = ns.L.RULE_UNSAVED_HEADING,
        body = editing and string.format(ns.L.RULE_UNSAVED_BODY, Storage.RuleLabel(editing))
            or ns.L.RULE_UNSAVED_BODY_NEW,
        confirm = ns.L.RULE_UNSAVED_SAVE,
        variant = "primary",
        enabled = editor.save:IsEnabled(),
        onConfirm = function()
            saveRule()
            openTarget(state.pending)
        end,
        dismiss = ns.L.RULE_UNSAVED_DISCARD,
        onDismiss = function() openTarget(state.pending) end,
    })
end

local function createCard(rule)
    local card = Kit.Card(scroller.canvas, nil, cardWidth)
    card.rule = rule
    local head = CreateFrame("Button", nil, card)
    head:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
    head:SetPoint("TOPRIGHT", card, "TOPRIGHT", -1, -1)
    head:SetHeight(HEAD - 2)
    head.glow = Kit.Fill(head, "hover")
    head.glow:Hide()
    card.head = head
    card.number = Kit.Text(head, "title", "muted")
    card.number:SetPoint("LEFT", head, "LEFT", HEAD_PAD, 0)
    card.number:SetWidth(NUMBER_WIDTH)
    card.label = Kit.Text(head, "item", "text")
    card.label:SetPoint("LEFT", card.number, "RIGHT", HEAD_GAP, 0)

    card.switch = Kit.Switch(head,
        function() return Storage.RuleEnabled(card.rule) end,
        function(on)
            Storage.SetRuleEnabled(card.rule, on)
            ns.Resync()
            Workbench.Refresh()
        end)
    card.switch:SetPoint("RIGHT", head, "RIGHT", -HEAD_PAD, 0)
    Kit.Tooltip(card.switch, ns.L.RULE_ENABLED)
    card.down = Kit.IconButton(head, "down", function() move(card, 1) end)
    card.down:SetPoint("RIGHT", card.switch, "LEFT", -HEAD_GAP, 0)
    Kit.Tooltip(card.down, ns.L.RULE_MOVE_DOWN)
    card.up = Kit.IconButton(head, "up", function() move(card, -1) end)
    card.up:SetPoint("RIGHT", card.down, "LEFT", -5, 0)
    Kit.Tooltip(card.up, ns.L.RULE_MOVE_UP)
    card.badge = Kit.Text(head, "label", "text")
    card.badge:SetPoint("RIGHT", card.up, "LEFT", -HEAD_GAP, 0)
    card.badge:SetWidth(BADGE_WIDTH)
    card.badge:SetJustifyH("RIGHT")
    card.warn = Kit.Text(head, "strong", "bad")
    card.warn:SetPoint("RIGHT", card.badge, "LEFT", -ITEM_GAP, 0)
    card.warn:SetWidth(WARN_WIDTH)
    card.warn:SetJustifyH("RIGHT")
    card.warn:SetText("!")
    card.scope = Kit.Text(head, "small", "muted")
    card.scope:SetText(ns.L.RULE_BADGE_SCOPED)
    card.scope:SetWidth(math.ceil(card.scope:GetStringWidth()))
    card.scope:SetJustifyH("RIGHT")

    head:SetScript("OnClick", function()
        if state.editing ~= card.rule.id then return requestEditor(card.rule.id) end
        state.collapsed = not state.collapsed
        refresh()
    end)
    head:SetScript("OnEnter", function(self)
        self.glow:Show()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(Storage.RuleLabel(card.rule), 1, 1, 1, 1, true)
        if card.rule.scoped then
            local r, g, b = Theme.Color("secondary")
            GameTooltip:AddLine(ns.L.RULE_SCOPE_ONLY, r, g, b, true)
        end
        local conflict = state.conflicts[card.rule.id]
        if conflict then
            local r, g, b = Theme.Color("bad")
            GameTooltip:AddLine(warningText(conflict), r, g, b, true)
        end
        GameTooltip:Show()
    end)
    head:SetScript("OnLeave", calm)
    head:SetScript("OnHide", calm)
    cards[#cards + 1] = card
    return card
end

local function paintCard(card, index, rule, total)
    local chosen = rule.id == state.selected
    local enabled = Storage.RuleEnabled(rule)
    local conflict = state.conflicts[rule.id]
    card.rule = rule
    card.edge:Set(chosen and "accent" or "hairline")
    card.number:SetText(index)
    Theme.Bind(card.number, chosen and "accent" or "muted")
    card.label:SetText(Storage.RuleLabel(rule))
    Theme.Bind(card.label, chosen and "white" or "text")
    if enabled and Storage.RuleMode(rule) == "live" then
        card.badge:SetText(ns.L.RULE_BADGE_LIVE:upper())
        Theme.Bind(card.badge, "accent")
    elseif enabled then
        card.badge:SetText(ns.L.RULE_BADGE_TEST:upper())
        Theme.Bind(card.badge, "text")
    else
        card.badge:SetText(ns.L.RULE_BADGE_OFF:upper())
        Theme.Bind(card.badge, "muted")
    end
    card.warn:SetShown(conflict ~= nil)
    card.scope:SetShown(rule.scoped ~= nil)
    local anchor = conflict and card.warn or card.badge
    card.scope:SetPoint("RIGHT", anchor, "LEFT", -ITEM_GAP, 0)
    card.label:SetPoint("RIGHT", rule.scoped and card.scope or anchor, "LEFT", -HEAD_GAP, 0)
    card.up:SetEnabled(index > 1)
    card.down:SetEnabled(index < total)
    card.switch:Refresh()
end

function refresh()
    state.watch:Reset()
    local rules = Storage.Rules()
    state.conflicts = Filter.Conflicts()
    local host = state.editing == NEW and newCard or nil
    for index, rule in ipairs(rules) do
        local card = cards[index] or createCard(rule)
        paintCard(card, index, rule, #rules)
        card:Show()
        if rule.id == state.editing then host = card end
    end
    for index = #rules + 1, #cards do cards[index]:Hide() end
    if not host then state.editing, state.collapsed = nil, false end
    newCard:SetShown(state.editing == NEW)
    emptyText:SetShown(#rules == 0 and state.editing ~= NEW)
    local listed = 0
    for _ in pairs(Storage.Blacklist()) do listed = listed + 1 end
    blacklistCard.number:SetText(#rules + 1)
    blacklistCard.count:SetText(Kit.Count("COUNT_ITEMS", listed))
    editor.frame:SetShown(host ~= nil and not state.collapsed)
    if host then
        editor.frame:SetParent(host)
        editor.frame:ClearAllPoints()
        editor.frame:SetPoint("TOPLEFT", host, "TOPLEFT", 1, -(HEAD - 1))
        editor.frame:SetPoint("TOPRIGHT", host, "TOPRIGHT", -1, -(HEAD - 1))
        paintForm()
        syncWhitelist()
        syncPreview()
        layoutEditor()
    end
    layoutCards()
    paintSide()
end

function openEditor(rule)
    local source = rule or {}
    state.editing = source.id or NEW
    state.collapsed = false
    wipe(draft.quality)
    if source.quality then
        for quality in pairs(source.quality) do draft.quality[quality] = true end
    end
    draft.intent = source.intent or "skip"
    draft.mode = rule and Storage.RuleMode(rule) or "test"
    draft.scoped = source.scoped or false
    draft.classID = source.classID
    draft.subclassID = source.subclassID
    draft.equipLoc = source.equipLoc
    editor.level:SetText(source.levelMax and tostring(source.levelMax) or "")
    editor.level:ClearFocus()
    editor.price:SetText(source.priceMax and ns.MoneyExact(source.priceMax) or "")
    editor.price:ClearFocus()
    editor.remove:SetShown(rule ~= nil)
    refresh()
    local host = editor.frame:GetParent()
    local bottom, viewport = host.top + host:GetHeight(), scroller:GetHeight()
    if host.top < scroller:Offset() or bottom > scroller:Offset() + viewport then
        scroller:ScrollTo(math.min(host.top, bottom - viewport))
    end
end

function saveRule()
    local rule = draftRule()
    local editing = state.editing ~= NEW and Storage.Rule(state.editing)
    if editing then
        editing.quality = rule.quality
        editing.classID = rule.classID
        editing.subclassID = rule.subclassID
        editing.levelMax = rule.levelMax
        editing.priceMax = rule.priceMax
        editing.intent = rule.intent
        Storage.SetRuleScope(editing, draft.scoped)
        Storage.SetRuleMode(editing, draft.mode)
    else
        Storage.AddRule(rule, draft.scoped)
        Storage.SetRuleMode(rule, draft.mode)
        state.selected = rule.id
    end
    state.editing = nil
    ns.Resync()
    Workbench.Refresh()
end

local function buildEditor()
    local frame = CreateFrame("Frame", nil, scroller.canvas)
    frame:Hide()
    Kit.Rule(frame, "TOP", "hairline")
    editor.frame = frame

    local function field(caption, control, column, line)
        local x = PAD + (column - 1) * (columnWidth + PAD)
        local y = PAD + (line - 1) * (CAPTION + Kit.Metrics.control + FIELD_GAP)
        local text = Kit.Text(frame, "small", "secondary")
        text:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
        text:SetWidth(columnWidth)
        text:SetText(caption)
        control:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -(y + CAPTION))
    end
    local segment = math.floor((columnWidth - 2) / 2)

    local qualityRow = CreateFrame("Frame", nil, frame)
    qualityRow:SetSize(columnWidth, Kit.Metrics.control)
    editor.swatches = {}
    for index, quality in ipairs(QUALITIES) do
        local swatch = Kit.Swatch(qualityRow, quality, SWATCH,
            function() return draft.quality[quality] end,
            function()
                draft.quality[quality] = not draft.quality[quality] or nil
                ruleChanged()
            end)
        swatch:SetPoint("LEFT", qualityRow, "LEFT", (index - 1) * (SWATCH + SWATCH_GAP), 0)
        editor.swatches[index] = swatch
    end
    local swatchSpan = #QUALITIES * (SWATCH + SWATCH_GAP) + 3
    editor.any = Kit.Text(qualityRow, "body", "muted")
    editor.any:SetPoint("LEFT", qualityRow, "LEFT", swatchSpan, 0)
    editor.any:SetWidth(columnWidth - swatchSpan)
    editor.any:SetText(ns.L.RULE_ANY_QUALITY)
    field(ns.L.RULE_QUALITY, qualityRow, 1, 1)

    editor.class = Kit.Dropdown(frame, columnWidth, classChoices,
        function() return draft.classID end,
        function(value)
            if value ~= draft.classID then draft.subclassID = nil end
            draft.classID = value
            ruleChanged()
        end)
    field(ns.L.RULE_CLASS, editor.class, 1, 2)
    editor.subclass = Kit.Dropdown(frame, columnWidth, subclassChoices,
        function() return draft.subclassID end,
        function(value)
            draft.subclassID = value
            ruleChanged()
        end)
    field(ns.L.RULE_SUBCLASS, editor.subclass, 1, 3)
    editor.level = Kit.Input(frame, columnWidth, ns.L.RULE_LEVEL_PLACEHOLDER, ruleChanged)
    editor.level:SetNumeric(true)
    editor.level:SetMaxLetters(3)
    field(ns.L.RULE_LEVEL, editor.level, 1, 4)

    editor.intent = Kit.Segmented(frame, {
        { value = "skip", label = ns.L.RULE_INTENT_SKIP },
        { value = "destroy", label = ns.L.RULE_INTENT_DESTROY },
    }, function() return draft.intent end,
        function(value) draft.intent = value end, segment, ns.L.RULE_INTENT)
    field(ns.L.RULE_INTENT, editor.intent, 2, 1)
    editor.mode = Kit.Segmented(frame, modeChoices(),
        function() return draft.mode end,
        function(value) draft.mode = value end, segment, ns.L.RULE_MODE)
    field(ns.L.RULE_MODE, editor.mode, 2, 2)
    editor.scope = Kit.Segmented(frame, {
        { value = false, label = ns.L.RULE_SCOPE_ACCOUNT },
        { value = true, label = ns.L.RULE_SCOPE_CHARACTER },
    }, function() return draft.scoped end,
        function(value) draft.scoped = value end, segment, ns.L.RULE_SCOPE)
    field(ns.L.RULE_SCOPE, editor.scope, 2, 3)
    editor.price = Kit.Input(frame, columnWidth, ns.L.RULE_PRICE_PLACEHOLDER, ruleChanged,
        PRICE_REJECT)
    editor.price:SetMaxLetters(20)
    field(ns.L.RULE_PRICE, editor.price, 2, 4)
    editor.gridBottom = PAD + 4 * (CAPTION + Kit.Metrics.control + FIELD_GAP)

    editor.previewCount = Kit.Text(frame, "body", "secondary")
    editor.previewCount:SetSize(cardWidth - 2 - PAD * 2, LINE)
    editor.whitelistCount = Kit.Text(frame, "body", "secondary")
    editor.whitelistCount:SetSize(cardWidth - 2 - PAD * 2, LINE)

    local foot = CreateFrame("Frame", nil, frame)
    foot:SetSize(cardWidth - 2, FOOT)
    Kit.Fill(foot, "header")
    Kit.Rule(foot, "TOP", "hairline")
    editor.foot = foot
    editor.remove = Kit.Button(foot, ns.L.RULE_DELETE, function()
        local rule = Storage.Rule(state.editing)
        state.deleting = rule.id
        Kit.Dialog({
            heading = ns.L.RULE_DELETE_HEADING,
            body = string.format(ns.L.RULE_DELETE_CONFIRM, Storage.RuleLabel(rule)),
            confirm = ns.L.RULE_DELETE,
            variant = "danger",
            onConfirm = function()
                if state.editing == state.deleting then state.editing = nil end
                if state.selected == state.deleting then state.selected = nil end
                Storage.DeleteRule(state.deleting)
                ns.Resync()
                Workbench.Refresh()
            end,
            dismiss = ns.L.RULE_CANCEL,
        })
    end, "danger")
    editor.remove:SetPoint("LEFT", foot, "LEFT", PAD, 0)
    editor.save = Kit.Button(foot, ns.L.RULE_SAVE, saveRule, "primary")
    editor.save:SetPoint("RIGHT", foot, "RIGHT", -PAD, 0)
    local cancel = Kit.Button(foot, ns.L.RULE_CANCEL, function()
        state.editing = nil
        refresh()
    end)
    cancel:SetPoint("RIGHT", editor.save, "LEFT", -8, 0)
end

local function buildSide(parent)
    local metrics = Workbench.Metrics
    local card = Kit.Card(parent, nil, metrics.side)
    card:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
    card:SetHeight(metrics.height)
    local width = metrics.side - 2 - SIDE_PAD * 2

    side.hint = Kit.Text(card.body, "body", "muted")
    side.hint:SetPoint("TOPLEFT", card.body, "TOPLEFT", SIDE_PAD, -SIDE_PAD)
    side.hint:SetWidth(width)
    side.hint:SetWordWrap(true)
    side.hint:SetText(ns.L.RULE_SELECT_HINT)

    local body = CreateFrame("Frame", nil, card.body)
    body:SetPoint("TOPLEFT", card.body, "TOPLEFT", SIDE_PAD, -SIDE_PAD)
    body:SetPoint("BOTTOMRIGHT", card.body, "BOTTOMRIGHT", -SIDE_PAD, SIDE_PAD)
    side.body = body

    side.label = Kit.Text(body, "item", "text")
    side.label:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
    side.label:SetWidth(width)
    side.label:SetWordWrap(true)
    side.label:SetMaxLines(2)
    side.mode = Kit.Segmented(body, modeChoices(),
        function()
            local rule = selectedRule()
            return rule and Storage.RuleMode(rule)
        end,
        function(value)
            local rule = selectedRule()
            Storage.SetRuleMode(rule, value)
            if state.editing == rule.id then draft.mode = value end
            ns.Resync()
            Workbench.Refresh()
        end, nil, ns.L.RULE_MODE)
    side.mode:SetPoint("TOPRIGHT", side.label, "BOTTOMRIGHT", 0, -8)
    local caption = Kit.Text(body, "body", "secondary")
    caption:SetPoint("RIGHT", side.mode, "LEFT", -8, 0)
    caption:SetWidth(width - side.mode:GetWidth() - 8)
    caption:SetText(ns.L.RULE_MODE)

    local divider = body:CreateTexture(nil, "BORDER")
    divider:SetSize(width, 1)
    divider:SetPoint("TOPLEFT", side.label, "BOTTOMLEFT", 0, -(8 + Kit.Metrics.control + 10))
    Theme.Bind(divider, "hairline")
    local title = Kit.Text(body, "title", "text")
    title:SetPoint("TOPLEFT", divider, "BOTTOMLEFT", 0, -10)
    title:SetWidth(width)
    title:SetText(ns.L.RULE_RECENT:upper())
    side.count = Kit.Text(body, "medium", "text")
    side.count:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    side.count:SetWidth(width - AGO_WIDTH - ACTION_WIDTH - ITEM_GAP * 2)
    side.action = Kit.Text(body, "small")
    side.action:SetPoint("RIGHT", side.count, "LEFT", width - AGO_WIDTH - ITEM_GAP, 0)
    side.action:SetWidth(ACTION_WIDTH)
    side.action:SetJustifyH("RIGHT")
    side.exempt = Kit.Text(body, "body", "secondary")
    side.exempt:SetPoint("TOPLEFT", side.count, "BOTTOMLEFT", 0, -3)
    side.exempt:SetSize(width, LINE)
    side.list = CreateFrame("Frame", nil, body)
    side.list:SetPoint("TOPLEFT", side.exempt, "BOTTOMLEFT", 0, -ITEM_GAP)
    side.list:SetSize(width, 1)
    Kit.Rule(side.list, "TOP", "hairline")
    side.warning = Kit.Text(body, "small", "bad")
    side.warning:SetPoint("TOPLEFT", side.list, "BOTTOMLEFT", 0, -8)
    side.warning:SetWidth(width)
    side.warning:SetWordWrap(true)
end

local function build(parent)
    local metrics = Workbench.Metrics
    state.watch = Kit.ItemWatch(parent)
    cardWidth = metrics.width - metrics.gap - metrics.side - 2
    columnWidth = math.floor((cardWidth - 2 - PAD * 3) / 2)

    local order = Kit.Text(parent, "body", "secondary")
    order:SetPoint("LEFT", parent, "TOPLEFT", 0, -STRIP / 2)
    order:SetWidth(cardWidth - 120)
    order:SetText(ns.L.RULE_ORDER_HINT)
    local add = Kit.Button(parent, ns.L.RULE_NEW, function() requestEditor(NEW) end, "outline")
    add:SetPoint("TOPRIGHT", parent, "TOPLEFT", cardWidth, 0)

    scroller = Kit.Scroller(parent)
    scroller:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(STRIP + STRIP_GAP))
    scroller:SetSize(cardWidth + Kit.Metrics.gutter, metrics.height - STRIP - STRIP_GAP)

    newCard = Kit.Card(scroller.canvas, nil, cardWidth)
    newCard.edge:Set("accent")
    local heading = Kit.Text(newCard, "heading", "white")
    heading:SetPoint("LEFT", newCard, "TOPLEFT", HEAD_PAD + 1, -HEAD / 2)
    heading:SetWidth(cardWidth - HEAD_PAD * 2 - 2)
    heading:SetText(ns.L.RULE_WINDOW_NEW:upper())

    emptyText = Kit.Text(scroller.canvas, "body", "muted")
    emptyText:SetWidth(cardWidth)
    emptyText:SetText(ns.L.RULE_NONE)

    blacklistCard = Kit.Card(scroller.canvas, nil, cardWidth)
    blacklistCard:EnableMouse(true)
    Kit.Tooltip(blacklistCard, function() return ns.L.LOG_BLACKLIST, ns.L.RULE_BLACKLIST_STEP end)
    blacklistCard.number = Kit.Text(blacklistCard, "title", "muted")
    blacklistCard.number:SetPoint("LEFT", blacklistCard, "LEFT", HEAD_PAD + 1, 0)
    blacklistCard.number:SetWidth(NUMBER_WIDTH)
    blacklistCard.count = Kit.Text(blacklistCard, "body", "muted")
    blacklistCard.count:SetPoint("RIGHT", blacklistCard, "RIGHT", -(HEAD_PAD + 1), 0)
    blacklistCard.count:SetWidth(120)
    blacklistCard.count:SetJustifyH("RIGHT")
    local name = Kit.Text(blacklistCard, "strong", "secondary")
    name:SetPoint("LEFT", blacklistCard.number, "RIGHT", HEAD_GAP, 0)
    name:SetPoint("RIGHT", blacklistCard.count, "LEFT", -HEAD_GAP, 0)
    name:SetText(ns.L.LOG_BLACKLIST)

    buildEditor()
    buildSide(parent)
end

Workbench.RegisterPage("rules", { build = build, refresh = refresh })
