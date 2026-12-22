local addonName, ns = ...
local Storage = ns.Storage

local Theme, Kit = {}, {}
ns.Workbench = { Theme = Theme, Kit = Kit }

local DEFAULT = "ember"
local WARM = "FFECC8"
local WASH_ALPHA = 0.16
local THEMES = {
    { "ember", "1A1816", "110F0D", "24211D", "F0A63C", "1F1405", "2C2010" },
    { "frost", "14171C", "0C0E12", "1C2027", "6FB4FF", "07182B", "13243A" },
    { "verdant", "151A16", "0C100D", "1D231E", "7BD88F", "07200E", "152B1B" },
    { "arcane", "19161D", "100E13", "221E28", "C39BFF", "1B0B33", "251A3A" },
    { "vampire", "282A36", "1E1F29", "343746", "FF79C6", "2E0A1E", "3A2440" },
    { "fel", "272822", "1D1E19", "32332B", "A6E22E", "1A2600", "2C3615" },
    { "steel", "1E1E1E", "181818", "252526", "4DA3FF", "04182E", "16293D" },
    { "tidewater", "263238", "1C262B", "2E3C43", "80CBC4", "06211E", "1F3B3A" },
    { "glacier", "2E3440", "242933", "3B4252", "88C0D0", "0B2229", "2C4450" },
    { "forge", "282828", "1D2021", "32302F", "FE8019", "2B1200", "3D2412" },
    { "abyss", "002B36", "00212B", "073642", "2AA198", "001F1C", "06403F" },
    { "crimson", "282C34", "21252B", "2C313A", "F0717B", "2E0509", "3D2228" },
    { "rosethorn", "191724", "12101B", "26233A", "EBBCBA", "2B1413", "2F2434" },
    { "moonlit", "1A1B26", "16161E", "24283B", "7AA2F7", "081633", "1C2647" },
    { "obsidian", "0D0D11", "07070A", "16161C", "A99BFF", "150F33", "1B1730" },
    { "onyx", "1B1C1F", "131417", "232529", "F4F5F7", "15161A", "26282D" },
}

local function hex(value, alpha)
    return {
        tonumber(value:sub(1, 2), 16) / 255,
        tonumber(value:sub(3, 4), 16) / 255,
        tonumber(value:sub(5, 6), 16) / 255,
        alpha or 1,
    }
end

local SHARED = {
    text = hex("F1ECE4"),
    secondary = hex("BDB4A6"),
    muted = hex("9F9688"),
    white = hex("FFFFFF"),
    bad = hex("FF9C9C"),
    badEdge = hex("FF8A8A", 0.4),
    hairline = hex(WARM, 0.11),
    zebra = hex(WARM, 0.03),
    track = hex(WARM, 0.2),
    hover = hex("FFFFFF", 0.06),
    well = hex("FFFFFF", 0.07),
    frame = hex("3A352E"),
}

local palettes, order = {}, {}
local bound, painters = {}, {}

for index, row in ipairs(THEMES) do
    local palette = {
        key = row[1],
        ground = hex(row[2]),
        header = hex(row[3]),
        panel = hex(row[4]),
        accent = hex(row[5]),
        onAccent = hex(row[6]),
        tint = hex(row[7]),
        wash = hex(row[5], WASH_ALPHA),
    }
    for role, color in pairs(SHARED) do palette[role] = color end
    palettes[row[1]] = palette
    order[index] = row[1]
end

local function paint(region, role, alpha)
    local color = Theme.Palette()[role]
    alpha = alpha or color[4]
    if region.tinted then
        region:SetVertexColor(color[1], color[2], color[3], alpha)
    elseif region:IsObjectType("FontString") or region:IsObjectType("EditBox") then
        region:SetTextColor(color[1], color[2], color[3], alpha)
    else
        region:SetColorTexture(color[1], color[2], color[3], alpha)
    end
end

--- Returns the active palette.
--- A palette maps a role name to a colour array { r, g, b, a } and carries its theme key in `key`.
--- Themed roles: ground (window), header (header band, input wells, card headings), panel (cards,
--- tables), accent, onAccent (text on an accent fill), tint (header gradient end), wash (accent at
--- 16%, selected row and pressed segment).
--- Shared roles: text, secondary, muted, white, bad, badEdge, hairline, zebra, track, hover, well,
--- frame (the window's outer border).
--- @return table palette
function Theme.Palette()
    return palettes[Storage.account.theme] or palettes[DEFAULT]
end

--- Returns the key of the active theme.
--- @return string key
function Theme.Get()
    return Theme.Palette().key
end

--- Returns one colour of the active palette.
--- @param role string role name, see Theme.Palette
--- @return number r, number g, number b, number a
function Theme.Color(role)
    local color = Theme.Palette()[role]
    return color[1], color[2], color[3], color[4]
end

--- Colours a region by role now and again whenever the theme changes.
--- Works on a Texture, Line, FontString or EditBox. Call it again on the same region to change
--- its role; the latest call wins. This is how every Workbench colour is applied.
--- @param region table Texture, Line, FontString or EditBox
--- @param role string role name, see Theme.Palette
--- @param alpha number|nil overrides the role's own alpha
function Theme.Bind(region, role, alpha)
    local entry = bound[region]
    if entry then
        entry[1], entry[2] = role, alpha
    else
        bound[region] = { role, alpha }
    end
    paint(region, role, alpha)
end

--- Returns the game's colour for an item quality. An unknown quality gives white.
--- @param quality number|nil item quality
--- @return number r, number g, number b
function Theme.QualityColor(quality)
    local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
    if not color then return 1, 1, 1 end
    return color.r, color.g, color.b
end

--- Colours a region with an item quality colour and removes any role bound to it.
--- Quality colours come from the game and do not change with the theme.
--- @param region table Texture or FontString
--- @param quality number|nil item quality
--- @param alpha number|nil defaults to 1
function Theme.Quality(region, quality, alpha)
    bound[region] = nil
    local r, g, b = Theme.QualityColor(quality)
    if region:IsObjectType("FontString") then
        region:SetTextColor(r, g, b, alpha or 1)
    else
        region:SetColorTexture(r, g, b, alpha or 1)
    end
end

--- Registers a painter for colours that Theme.Bind cannot express, such as a gradient.
--- The painter runs once now and again after every theme change.
--- @param painter fun(palette: table) receives the active palette
function Theme.Register(painter)
    painters[#painters + 1] = painter
    painter(Theme.Palette())
end

--- Saves the theme and recolours everything bound or registered, without a reload.
--- @param key string theme key, one of the values from Theme.Choices
function Theme.Set(key)
    Storage.account.theme = key
    for region, entry in pairs(bound) do paint(region, entry[1], entry[2]) end
    local palette = Theme.Palette()
    for _, painter in ipairs(painters) do painter(palette) end
end

--- Returns the themes in display order, in the shape Kit.Dropdown and Kit.Segmented take.
--- @return table choices list of { value = key, label = localised name }
function Theme.Choices()
    local choices = {}
    for index, key in ipairs(order) do
        choices[index] = { value = key, label = ns.L["THEME_" .. key:upper()] }
    end
    return choices
end
