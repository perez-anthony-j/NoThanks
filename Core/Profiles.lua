local addonName, ns = ...
local Profiles, Storage, Filter = ns.Profiles, ns.Storage, ns.Filter

local Serializer = LibStub("LibSerialize")
local Deflate = LibStub("LibDeflate")

local LEGACY = "NT1"
local VERSION = 2
local CURRENT = "NT" .. VERSION
local PREFIX = CURRENT .. ":"
local QUALITY_MAX = 4
local CEILING = ns.CEILING
local INTENTS = { skip = true, destroy = true }
local NUMERIC = { classID = 0, subclassID = 0, levelMax = 0, priceMax = 0 }

local function trim(text)
    return text:match("^%s*(.-)%s*$")
end

local function whole(value, lowest)
    return type(value) == "number" and value == math.floor(value)
        and value >= lowest and value <= CEILING
end

local function idList(set)
    local ids = {}
    for key in pairs(set) do
        ids[#ids + 1] = tonumber(key)
    end
    table.sort(ids)
    return ids
end

local function qualityList(set)
    local qualities = {}
    for quality in pairs(set) do
        qualities[#qualities + 1] = quality
    end
    table.sort(qualities)
    return qualities
end

local function unique(ids)
    local set = {}
    for _, id in ipairs(ids) do set[id] = true end
    return idList(set)
end

local function merge(ids)
    local added, present = 0, 0
    for _, id in ipairs(ids) do
        if Storage.Add(id) then
            added = added + 1
        else
            present = present + 1
        end
    end
    return added, present
end

local function wireRule(rule)
    local wire = {
        intent = rule.intent,
        classID = rule.classID,
        subclassID = rule.subclassID,
        equipLoc = rule.equipLoc,
        levelMax = rule.levelMax,
        priceMax = rule.priceMax,
    }
    if rule.quality then wire.quality = qualityList(rule.quality) end
    if next(rule.whitelist) then wire.whitelist = idList(rule.whitelist) end
    return wire
end

local function readIDs(list)
    if list == nil then return {} end
    if type(list) ~= "table" then return nil end
    local ids = {}
    for _, value in ipairs(list) do
        if not whole(value, 1) then return nil end
        ids[#ids + 1] = value
    end
    return ids
end

local function readRule(wire)
    if type(wire) ~= "table" or not INTENTS[wire.intent] then return nil end
    local rule = { intent = wire.intent, whitelist = {} }
    for field, lowest in pairs(NUMERIC) do
        local value = wire[field]
        if value ~= nil then
            if not whole(value, lowest) then return nil end
            rule[field] = value
        end
    end
    if wire.equipLoc ~= nil then
        if type(wire.equipLoc) ~= "string" then return nil end
        rule.equipLoc = wire.equipLoc
    end
    if wire.quality ~= nil then
        if type(wire.quality) ~= "table" then return nil end
        for _, quality in ipairs(wire.quality) do
            if not whole(quality, 0) or quality > QUALITY_MAX then return nil end
            rule.quality = rule.quality or {}
            rule.quality[quality] = true
        end
    end
    if not Filter.Constrained(rule) then return nil end
    local exempt = readIDs(wire.whitelist)
    if not exempt then return nil end
    return rule, exempt
end

local function readLegacy(body)
    if body == "" then return nil, "NO_ITEMS" end
    local ids = {}
    for field in (body .. ","):gmatch("([^,]*),") do
        local id = tonumber(trim(field))
        if not whole(id, 1) then return nil, "BAD_ITEM" end
        ids[#ids + 1] = id
    end
    return ids, {}
end

local function readPayload(body)
    if body == "" then return nil, "NO_ITEMS" end
    local compressed = Deflate:DecodeForPrint(body)
    if not compressed then return nil, "BAD_DATA" end
    local serialized = Deflate:DecompressDeflate(compressed)
    if not serialized then return nil, "BAD_DATA" end
    local ok, payload = Serializer:Deserialize(serialized)
    if not ok or type(payload) ~= "table" or type(payload.version) ~= "number" then
        return nil, "BAD_DATA"
    end
    if payload.version > VERSION then return nil, "BAD_VERSION" end
    local ids = readIDs(payload.blacklist)
    if not ids then return nil, "BAD_ITEM" end
    local imported = {}
    if payload.rules ~= nil then
        if type(payload.rules) ~= "table" then return nil, "BAD_RULE" end
        for _, wire in ipairs(payload.rules) do
            local rule, exempt = readRule(wire)
            if not rule then return nil, "BAD_RULE" end
            imported[#imported + 1] = { rule = rule, exempt = exempt }
        end
    end
    if #ids == 0 and #imported == 0 then return nil, "NO_ITEMS" end
    return ids, imported
end

local function sameRule(a, b)
    return a.intent == b.intent and Filter.Subsumes(a, b) and Filter.Subsumes(b, a)
end

local function classify(entry, pending, visible)
    for _, earlier in ipairs(pending) do
        if earlier.signature == entry.signature and sameRule(earlier.rule, entry.rule) then
            return nil
        end
    end
    local twin
    for _, rule in ipairs(visible) do
        if sameRule(rule, entry.rule) then
            if table.concat(idList(rule.whitelist), ",") == entry.signature then
                return "same", rule
            end
            twin = twin or rule
        end
    end
    if twin then return "differs", twin end
    return "new"
end

local function draw(ids, imported)
    local plan = { blacklist = { fresh = {}, present = 0 }, rules = {} }
    for _, id in ipairs(unique(ids)) do
        if Storage.IsBlacklisted(id) then
            plan.blacklist.present = plan.blacklist.present + 1
        else
            plan.blacklist.fresh[#plan.blacklist.fresh + 1] = id
        end
    end
    local visible = Storage.Rules()
    for _, entry in ipairs(imported) do
        entry.exempt = unique(entry.exempt)
        entry.signature = table.concat(entry.exempt, ",")
        entry.status, entry.existing = classify(entry, plan.rules, visible)
        if entry.status then plan.rules[#plan.rules + 1] = entry end
    end
    return plan
end

function Profiles.List()
    local names = {}
    for name in pairs(Storage.account.profiles) do
        names[#names + 1] = name
    end
    table.sort(names)
    return names
end

function Profiles.Save(name)
    Storage.account.profiles[name] = idList(Storage.Blacklist())
end

function Profiles.Delete(name)
    Storage.account.profiles[name] = nil
end

function Profiles.Apply(name)
    local added = merge(Storage.account.profiles[name])
    return added
end

function Profiles.Export()
    local payload = {
        version = VERSION,
        blacklist = idList(Storage.Blacklist()),
        rules = {},
    }
    for index, rule in ipairs(Storage.Rules()) do
        payload.rules[index] = wireRule(rule)
    end
    local serialized = Serializer:Serialize(payload)
    return PREFIX .. Deflate:EncodeForPrint(Deflate:CompressDeflate(serialized))
end

function Profiles.Read(text)
    local version, body = trim(text):match("^([^:]+):(.*)$")
    if not version then return nil, "BAD_PREFIX" end
    body = trim(body)
    local ids, imported
    if version == LEGACY then
        ids, imported = readLegacy(body)
    elseif version == CURRENT then
        ids, imported = readPayload(body)
    elseif version:match("^NT%d+$") then
        return nil, "BAD_VERSION"
    else
        return nil, "BAD_PREFIX"
    end
    if not ids then return nil, imported end
    return draw(ids, imported)
end

function Profiles.Import(plan, chosen)
    local added, appended, replaced = 0, 0, 0
    if chosen[plan.blacklist] then added = merge(plan.blacklist.fresh) end
    for _, entry in ipairs(plan.rules) do
        if chosen[entry] and entry.status ~= "same" then
            local rule = entry.existing
            if entry.status == "new" then
                rule = entry.rule
                Storage.AppendRule(rule)
                Storage.SetRuleMode(rule, "test")
                appended = appended + 1
            else
                for _, id in ipairs(idList(rule.whitelist)) do
                    Storage.RemoveWhitelist(rule, id)
                end
                Storage.SetRuleMode(rule, "test")
                replaced = replaced + 1
            end
            for _, id in ipairs(entry.exempt) do
                Storage.AddWhitelist(rule, id)
            end
        end
    end
    return added, appended, replaced
end
