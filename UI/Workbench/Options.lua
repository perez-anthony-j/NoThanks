local addonName, ns = ...
local Workbench, Storage = ns.Workbench, ns.Storage
local Theme, Kit = Workbench.Theme, Workbench.Kit

Workbench.RegisterPage("options", {
    build = function(parent)
    end,
    refresh = function()
    end,
})
