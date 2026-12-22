local addonName, ns = ...
local Workbench, Storage = ns.Workbench, ns.Storage
local Kit = Workbench.Kit

local STATUS_HEIGHT = 24
local STATUS_GAP = 10
local REFRESH_DELAY = 0.3

local status, list
local waiting, retried = {}, {}
local refreshQueued = false

local function cause(row)
    if row.by == "blacklist" then return ns.L.LOG_BLACKLIST end
    return row.label
end

local function action(row)
    if row.action == "destroy" then return ns.L.RULE_ACTION_DESTROY, "bad" end
    if row.action == "flag" then return ns.L.RULE_ACTION_FLAG, "secondary" end
    return ns.L.RULE_ACTION_SKIP, "text"
end

local function when(row)
    return Kit.Ago(row.at)
end

Workbench.RegisterPage("log", {
    build = function(parent)
        status = Kit.Text(parent, "body", "secondary")
        status:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
        status:SetSize(Workbench.Metrics.width, STATUS_HEIGHT)

        list = Kit.Table(parent, {
            columns = {
                { label = ns.L.COL_ITEM, width = 0.30, kind = "item" },
                {
                    label = ns.L.LOG_COL_CAUSE, width = 0.42, value = cause, role = "secondary",
                    style = "item",
                },
                { label = ns.L.LOG_COL_ACTION, width = 0.16, value = action },
                { label = ns.L.LOG_COL_WHEN, width = 0.12, align = "RIGHT", value = when, role = "muted" },
            },
            empty = ns.L.LOG_EMPTY,
        })
        list:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(STATUS_HEIGHT + STATUS_GAP))
        list:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

        parent:RegisterEvent("GET_ITEM_INFO_RECEIVED")
        parent:SetScript("OnEvent", function(_, _, itemID)
            if not waiting[itemID] then return end
            waiting[itemID] = nil
            retried[itemID] = true
            if refreshQueued then return end
            refreshQueued = true
            C_Timer.After(REFRESH_DELAY, function()
                refreshQueued = false
                if parent:IsVisible() then Workbench.Refresh() end
            end)
        end)
    end,
    refresh = function()
        local rows = {}
        wipe(waiting)
        for index, entry in ipairs(Storage.Log()) do
            local name, link, quality = ns.ItemInfo(entry.itemID)
            if not name and not retried[entry.itemID] then waiting[entry.itemID] = true end
            rows[index] = {
                itemID = entry.itemID,
                name = name,
                quality = quality,
                link = ns.ItemLink(entry.itemID, link),
                by = entry.by,
                label = entry.label,
                action = entry.action,
                at = entry.at,
            }
        end
        status:SetText(string.format(ns.L.LOG_COUNT, #rows))
        list:SetRows(rows)
    end,
})
