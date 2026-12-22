local addonName, ns = ...
local UI, Storage, Workbench = ns.UI, ns.Storage, ns.Workbench

local POPUPS = {
    "NOTHANKS_CLEAR_HISTORY",
    "NOTHANKS_DELETE_RULE",
    "NOTHANKS_WB_CLEAR_HISTORY",
    "NOTHANKS_WB_DELETE_RULE",
    "NOTHANKS_WB_UNSAVED_RULE",
}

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

local function switch(on)
    for _, popup in ipairs(POPUPS) do StaticPopup_Hide(popup) end
    Storage.account.workbench = on
    Workbench.Hide()
    if NoThanksWindow then NoThanksWindow:Hide() end
    if NoThanksRuleWindow then NoThanksRuleWindow:Hide() end
end

function UI.UseWorkbench(on)
    switch(on)
    UI.Open("options")
end

function UI.SwitchWindow(on)
    switch(on)
    UI.Toggle()
end
