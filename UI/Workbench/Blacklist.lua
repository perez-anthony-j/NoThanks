local addonName, ns = ...
local Workbench, Storage = ns.Workbench, ns.Storage
local Theme, Kit = Workbench.Theme, Workbench.Kit

Workbench.RegisterPage("blacklist", {
    build = function(parent)
    end,
    refresh = function()
    end,
})
