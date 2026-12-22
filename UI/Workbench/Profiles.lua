local addonName, ns = ...
local Workbench, Storage, Profiles = ns.Workbench, ns.Storage, ns.Profiles
local Theme, Kit = Workbench.Theme, Workbench.Kit

local PAD = Kit.Metrics.cardPad
local CONTROL = Kit.Metrics.control
local SCROLL_GUTTER = Kit.Metrics.gutter
local CELL_PAD = Kit.Metrics.cellPad
local GAP = 8
local BLOCK_TOP = 8
local BLOCK_BOTTOM = 10
local LIST_ROW = 26
local ACTION_HEIGHT = 22
local AREA_HEIGHT = 58
local REVIEW_GAP = 10
local REVIEW_HEADER = 26
local REVIEW_ROW = 34
local REVIEW_STATUS = 270
local REVIEW_INCLUDE = 64
local REVIEW_IMPORT = 100
local TITLE_WIDTH = 300

local ProfilePanels = {}
Workbench.Profiles = ProfilePanels

local review, reviewList

local function trim(text)
    return text:match("^%s*(.-)%s*$")
end

local function importSummary(kind, added, rules, replaced)
    local parts = {}
    local items, fresh = Kit.Count("COUNT_ITEMS", added), Kit.Count("COUNT_RULES", rules)
    if added > 0 and rules > 0 then
        parts[1] = string.format(ns.L[kind .. "_ADD_BOTH"], items, fresh)
    elseif added > 0 then
        parts[1] = string.format(ns.L[kind .. "_ADD_ITEMS"], items)
    elseif rules > 0 then
        parts[1] = string.format(ns.L[kind .. "_ADD_RULES"], fresh)
    end
    if replaced > 0 then
        parts[#parts + 1] = Kit.Count(kind .. "_REPLACED", replaced)
    end
    return table.concat(parts, " ")
end

local function reviewParts(plan)
    local parts, chosen = {}, {}
    local fresh, present = #plan.blacklist.fresh, plan.blacklist.present
    if fresh > 0 then
        parts[1] = {
            source = plan.blacklist,
            label = ns.L.TAB_BLACKLIST,
            status = string.format(ns.L.IMPORT_STATUS_ITEMS, fresh, present),
            selectable = true,
        }
        chosen[plan.blacklist] = true
    elseif present > 0 then
        parts[1] = {
            source = plan.blacklist,
            label = ns.L.TAB_BLACKLIST,
            status = Kit.Count("IMPORT_STATUS_LISTED", present),
            selectable = false,
        }
    end
    for _, entry in ipairs(plan.rules) do
        local detail = (entry.rule.intent == "destroy") and ns.L.RULE_INTENT_DESTROY
            or ns.L.RULE_INTENT_SKIP
        if #entry.exempt > 0 then
            detail = string.format(ns.L.IMPORT_RULE_EXEMPT, detail, #entry.exempt)
        end
        parts[#parts + 1] = {
            source = entry,
            label = Storage.RuleLabel(entry.rule),
            detail = detail,
            status = ns.L["IMPORT_STATUS_" .. entry.status:upper()],
            selectable = entry.status ~= "same",
        }
        if entry.status == "new" then chosen[entry] = true end
    end
    return parts, chosen
end

local function blockText(block, style, role, text)
    local line = Kit.Text(block, style, role)
    line:SetWidth(block:GetWidth() - PAD * 2)
    line:SetWordWrap(true)
    line:SetSpacing(2)
    line:SetText(text)
    return line
end

--- Tells whether an import is under review, between pressing Review and importing or going back.
--- @return boolean reviewing
function ProfilePanels.Reviewing()
    return review ~= nil
end

--- Drops the import under review without importing anything.
function ProfilePanels.Abandon()
    review = nil
end

--- Creates the saved profiles block: a name field with a Save button, and the list of saved
--- profiles with an Apply and a Delete button each.
--- @param parent table
--- @param width number
--- @return table frame with frame:Refresh(), which lists the saved profiles and sets the frame's
---   height
function ProfilePanels.BuildProfiles(parent, width)
    local block = CreateFrame("Frame", nil, parent)
    block:SetWidth(width)
    local inner = width - PAD * 2

    local title = blockText(block, "body", "text", ns.L.SETTING_PROFILES)
    title:SetPoint("TOPLEFT", block, "TOPLEFT", PAD, -BLOCK_TOP)
    local help = blockText(block, "small", "secondary", ns.L.SETTING_PROFILES_HELP)
    help:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)

    local name, save
    local function paintSave()
        save:SetEnabled(trim(name:GetText()) ~= "")
    end
    save = Kit.Button(block, ns.L.PROFILE_SAVE, function()
        Profiles.Save(trim(name:GetText()))
        name:SetText("")
        name:ClearFocus()
        Workbench.Refresh()
    end, "accent")
    save:SetPoint("TOPRIGHT", help, "BOTTOMRIGHT", 0, -GAP)
    name = Kit.Input(block, inner - GAP - save:GetWidth(), ns.L.PROFILE_NAME_PLACEHOLDER, paintSave)
    name:SetPoint("TOPLEFT", help, "BOTTOMLEFT", 0, -GAP)

    local list = CreateFrame("Frame", nil, block)
    list:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -GAP)
    list:SetWidth(inner)
    local empty = Kit.Text(list, "body", "muted")
    empty:SetPoint("LEFT", list, "TOPLEFT", 0, -LIST_ROW / 2)
    empty:SetWidth(inner)
    empty:SetText(ns.L.PROFILE_NONE)

    local rows = {}
    function block:Refresh()
        local names = Profiles.List()
        for index, profile in ipairs(names) do
            local row = rows[index]
            if not row then
                row = CreateFrame("Frame", nil, list)
                row:SetHeight(LIST_ROW)
                row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -(index - 1) * LIST_ROW)
                row:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, -(index - 1) * LIST_ROW)
                Kit.Rule(row, "TOP", "hairline")
                row.delete = Kit.Button(row, ns.L.PROFILE_DELETE, function()
                    Profiles.Delete(row.name)
                    Workbench.Refresh()
                end, "danger")
                row.delete:SetHeight(ACTION_HEIGHT)
                row.delete:SetPoint("RIGHT", row, "RIGHT", 0, 0)
                row.apply = Kit.Button(row, ns.L.PROFILE_APPLY, function()
                    ns.Print(Kit.Count("ITEMS_ADDED", Profiles.Apply(row.name)))
                    ns.Resync()
                    Workbench.Refresh()
                end)
                row.apply:SetHeight(ACTION_HEIGHT)
                row.apply:SetPoint("RIGHT", row.delete, "LEFT", -GAP, 0)
                row.label = Kit.Text(row, "item", "text")
                row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
                row.label:SetPoint("RIGHT", row.apply, "LEFT", -GAP, 0)
                rows[index] = row
            end
            row.name = profile
            row.label:SetText(profile)
            row:Show()
        end
        for index = #names + 1, #rows do rows[index]:Hide() end
        empty:SetShown(#names == 0)
        local span = math.max(1, #names) * LIST_ROW
        list:SetHeight(span)
        self:SetHeight(BLOCK_TOP + math.ceil(title:GetStringHeight()) + 2
            + math.ceil(help:GetStringHeight()) + GAP + CONTROL + GAP + span + BLOCK_BOTTOM / 2)
        paintSave()
    end
    return block
end

--- Creates the export and import block: the Export and Import buttons, the text box they open
--- and the Review button, which reads the pasted string and starts the review.
--- @param parent table
--- @param width number
--- @return table frame with frame:Refresh(), which enables Export while there is something to
---   export and sets the frame's height
function ProfilePanels.BuildTransfer(parent, width)
    local block = CreateFrame("Frame", nil, parent)
    block:SetWidth(width)
    local inner = width - PAD * 2
    local area, exportButton, reviewButton
    local open = false

    local function close()
        open = false
        area.box:ClearFocus()
        area:Hide()
        reviewButton:Hide()
        Workbench.Refresh()
    end

    local importButton = Kit.Button(block, ns.L.IMPORT, function()
        open = true
        reviewButton:Show()
        area:Show()
        area:SetText("")
        area:SetFocus()
        Workbench.Refresh()
    end)
    importButton:SetPoint("TOPRIGHT", block, "TOPRIGHT", -PAD, -BLOCK_TOP)
    exportButton = Kit.Button(block, ns.L.EXPORT, function()
        open = true
        reviewButton:Hide()
        area:Show()
        area:SetLocked(Profiles.Export())
        Workbench.Refresh()
    end)
    exportButton:SetPoint("RIGHT", importButton, "LEFT", -GAP, 0)
    local title = Kit.Text(block, "body", "text")
    title:SetPoint("LEFT", block, "TOPLEFT", PAD, -(BLOCK_TOP + CONTROL / 2))
    title:SetPoint("RIGHT", exportButton, "LEFT", -GAP, 0)
    title:SetText(ns.L.SETTING_TRANSFER)

    reviewButton = Kit.Button(block, ns.L.IMPORT_REVIEW, function()
        local plan, fault = Profiles.Read(area:GetText())
        if not plan then
            ns.Print(ns.L["IMPORT_" .. fault])
            return
        end
        review = { plan = plan }
        review.parts, review.chosen = reviewParts(plan)
        reviewList:ScrollTo(0)
        close()
    end, "accent")
    reviewButton:SetPoint("TOPRIGHT", importButton, "BOTTOMRIGHT", 0, -GAP)
    reviewButton:Hide()
    area = Kit.TextArea(block, inner - GAP - reviewButton:GetWidth(), AREA_HEIGHT, close)
    area:SetPoint("TOPLEFT", block, "TOPLEFT", PAD, -(BLOCK_TOP + CONTROL + GAP))
    area:Hide()

    local help = blockText(block, "small", "secondary", ns.L.SETTING_TRANSFER_HELP)
    function block:Refresh()
        exportButton:SetEnabled(next(Storage.Blacklist()) ~= nil or next(Storage.Rules()) ~= nil)
        local top = BLOCK_TOP + CONTROL + GAP
        if open then top = top + AREA_HEIGHT + GAP end
        help:ClearAllPoints()
        help:SetPoint("TOPLEFT", self, "TOPLEFT", PAD, -top)
        self:SetHeight(top + math.ceil(help:GetStringHeight()) + BLOCK_BOTTOM)
    end
    return block
end

--- Creates the import review page: the list of the parts of the import under review with a
--- checkbox each, the select all and select none buttons, a summary and the Import and Back
--- buttons. It fills parent and starts hidden.
--- @param parent table
--- @return table frame with frame:Refresh(), which shows the import under review; call it only
---   while ProfilePanels.Reviewing()
function ProfilePanels.BuildReview(parent)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints(parent)
    page:Hide()
    local itemWidth = Workbench.Metrics.width - 2 - SCROLL_GUTTER - REVIEW_INCLUDE - REVIEW_STATUS
        - CELL_PAD - GAP

    local back = Kit.Button(page, ns.L.IMPORT_BACK, function()
        review = nil
        Workbench.Refresh()
    end)
    back:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    local title = Kit.Text(page, "title", "accent")
    title:SetPoint("LEFT", back, "RIGHT", REVIEW_GAP, 0)
    title:SetWidth(TITLE_WIDTH)
    title:SetText(ns.L.IMPORT_TITLE:upper())

    local rows = {}
    local all, none, footer, importButton
    local function paint()
        local added, rules, replaced, selectable = 0, 0, 0, false
        for index, part in ipairs(review.parts) do
            rows[index].check:Refresh()
            selectable = selectable or part.selectable
            if review.chosen[part.source] then
                if part.source == review.plan.blacklist then
                    added = #part.source.fresh
                elseif part.source.status == "new" then
                    rules = rules + 1
                else
                    replaced = replaced + 1
                end
            end
        end
        local summary = importSummary("IMPORT_PLAN", added, rules, replaced)
        if summary == "" then
            summary = selectable and ns.L.IMPORT_PLAN_NONE or ns.L.IMPORT_PLAN_EMPTY
        end
        footer:SetText(summary)
        importButton:SetEnabled(next(review.chosen) ~= nil)
        all:SetEnabled(selectable)
        none:SetEnabled(selectable)
    end
    local function choose(on)
        for _, part in ipairs(review.parts) do
            if part.selectable then review.chosen[part.source] = on or nil end
        end
        paint()
    end

    all = Kit.Button(page, ns.L.IMPORT_SELECT_ALL, function() choose(true) end)
    all:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 0)
    none = Kit.Button(page, ns.L.IMPORT_SELECT_NONE, function() choose(false) end)
    none:SetPoint("LEFT", all, "RIGHT", GAP, 0)
    importButton = Kit.Button(page, ns.L.IMPORT, function()
        ns.Print(importSummary("IMPORT_RESULT", Profiles.Import(review.plan, review.chosen)))
        review = nil
        ns.Resync()
        Workbench.Refresh()
    end, "primary", REVIEW_IMPORT)
    importButton:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    footer = Kit.Text(page, "body", "secondary")
    footer:SetPoint("LEFT", none, "RIGHT", REVIEW_GAP, 0)
    footer:SetPoint("RIGHT", importButton, "LEFT", -REVIEW_GAP, 0)
    footer:SetWordWrap(true)

    local panel = Kit.Card(page)
    panel:SetPoint("TOPLEFT", back, "BOTTOMLEFT", 0, -REVIEW_GAP)
    panel:SetPoint("BOTTOMRIGHT", importButton, "TOPRIGHT", 0, REVIEW_GAP)
    local header = CreateFrame("Frame", nil, panel.body)
    header:SetPoint("TOPLEFT", panel.body, "TOPLEFT", 0, 0)
    header:SetPoint("TOPRIGHT", panel.body, "TOPRIGHT", 0, 0)
    header:SetHeight(REVIEW_HEADER)
    Kit.Fill(header, "header")
    Kit.Rule(header, "BOTTOM", "hairline")
    local item = Kit.Text(header, "label", "muted")
    item:SetPoint("LEFT", header, "LEFT", CELL_PAD, 0)
    item:SetWidth(itemWidth)
    item:SetText(ns.L.COL_ITEM:upper())
    local state = Kit.Text(header, "label", "muted")
    state:SetPoint("LEFT", header, "RIGHT", -(SCROLL_GUTTER + REVIEW_INCLUDE + REVIEW_STATUS), 0)
    state:SetWidth(REVIEW_STATUS - GAP)
    state:SetText(ns.L.IMPORT_COL_STATUS:upper())
    local include = Kit.Text(header, "label", "muted")
    include:SetPoint("CENTER", header, "RIGHT", -(SCROLL_GUTTER + REVIEW_INCLUDE / 2), 0)
    include:SetWidth(REVIEW_INCLUDE)
    include:SetJustifyH("CENTER")
    include:SetText(ns.L.IMPORT_COL_INCLUDE:upper())

    reviewList = Kit.Scroller(panel.body)
    reviewList:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, 0)
    reviewList:SetPoint("BOTTOMRIGHT", panel.body, "BOTTOMRIGHT", 0, 0)
    local canvas = reviewList.canvas

    function page:Refresh()
        for index, part in ipairs(review.parts) do
            local row = rows[index]
            if not row then
                row = CreateFrame("Frame", nil, canvas)
                row.part = part
                row:SetHeight(REVIEW_ROW)
                row:SetPoint("TOPLEFT", canvas, "TOPLEFT", 0, -(index - 1) * REVIEW_ROW)
                row:SetPoint("TOPRIGHT", canvas, "TOPRIGHT", 0, -(index - 1) * REVIEW_ROW)
                Kit.Rule(row, "BOTTOM", "hairline")
                row.check = Kit.Check(row,
                    function() return review.chosen[row.part.source] end,
                    function()
                        review.chosen[row.part.source] = not review.chosen[row.part.source] or nil
                        paint()
                    end)
                row.check:SetPoint("CENTER", row, "RIGHT", -REVIEW_INCLUDE / 2, 0)
                row.status = Kit.Text(row, "body", "text")
                row.status:SetPoint("LEFT", row, "RIGHT", -(REVIEW_INCLUDE + REVIEW_STATUS), 0)
                row.status:SetWidth(REVIEW_STATUS - GAP)
                row.status:SetWordWrap(true)
                row.label = Kit.Text(row, "item", "text")
                row.label:SetWidth(itemWidth)
                row.detail = Kit.Text(row, "small", "secondary")
                row.detail:SetPoint("LEFT", row, "LEFT", CELL_PAD, -7)
                row.detail:SetWidth(itemWidth)
                rows[index] = row
            end
            local dimmed = not part.selectable
            row.part = part
            row.label:ClearAllPoints()
            row.label:SetPoint("LEFT", row, "LEFT", CELL_PAD, part.detail and 7 or 0)
            row.label:SetText(part.label)
            row.detail:SetText(part.detail or "")
            row.status:SetText(part.status)
            Theme.Bind(row.label, dimmed and "muted" or "text")
            Theme.Bind(row.detail, dimmed and "muted" or "secondary")
            if part.source.status == "differs" then
                Theme.Bind(row.status, "accent")
            else
                Theme.Bind(row.status, dimmed and "muted" or "text")
            end
            row.check:SetShown(part.selectable)
            row:Show()
        end
        for index = #review.parts + 1, #rows do rows[index]:Hide() end
        reviewList:SetContentHeight(#review.parts * REVIEW_ROW)
        paint()
    end
    return page
end
