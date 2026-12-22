local addonName, ns = ...
local Workbench, Storage = ns.Workbench, ns.Storage

Workbench.RegisterPage("blacklist", Workbench.Items.Page({
    source = Storage.Blacklist,
    lists = function() return true end,
    count = function(record) return record.skipped or 0 end,
    before = function(a, b) return (a.name or a.key) < (b.name or b.key) end,
    empty = function() return ns.L.EMPTY_BLACKLIST end,
    act = Storage.Remove,
    countLabel = "COL_LEFT",
    actionLabel = "BLACKLIST_REMOVE",
    bulkLabel = "REMOVE_COUNT",
    doneLabel = "BLACKLIST_REMOVED",
    quickHint = "REMOVE_QUICK_HINT",
    actionVariant = "outline",
}))
