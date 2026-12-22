local addonName, ns = ...
local UI, Storage, Workbench = ns.UI, ns.Storage, ns.Workbench

local current = { Toggle = UI.Toggle, Open = UI.Open, Refresh = UI.Refresh }

function UI.Toggle()
    if Storage.account.workbench then Workbench.Toggle() else current.Toggle() end
end

function UI.Open(tab)
    if Storage.account.workbench then Workbench.Open(tab) else current.Open(tab) end
end

function UI.Refresh()
    if Storage.account.workbench then Workbench.Refresh() else current.Refresh() end
end

function UI.UseWorkbench(on)
    Storage.account.workbench = on
    Workbench.Hide()
    if NoThanksWindow then NoThanksWindow:Hide() end
    if NoThanksRuleWindow then NoThanksRuleWindow:Hide() end
    UI.Toggle()
end
