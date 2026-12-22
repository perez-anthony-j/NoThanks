local addonName, ns = ...
local Workbench = ns.Workbench

function Workbench.RegisterOptions()
    local panel = CreateFrame("Frame")
    panel.name = "No Thanks!"

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
    title:SetText("No Thanks!")

    local open = Workbench.Kit.Button(panel, ns.L.OPEN_WINDOW, Workbench.Toggle, "primary", 200)
    open:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -16)

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        category.ID = addonName
        Settings.RegisterAddOnCategory(category)
        return
    end
    if InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end
