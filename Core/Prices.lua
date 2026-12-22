local addonName, ns = ...
local Prices, Storage = ns.Prices, ns.Storage

local CACHE_TTL = 60
local SOURCES = {
    {
        key = "auctionator",
        label = "Auctionator",
        detect = function()
            local api = Auctionator and Auctionator.API and Auctionator.API.v1
            return api ~= nil and type(api.GetAuctionPriceByItemID) == "function"
        end,
        price = function(itemID)
            return Auctionator.API.v1.GetAuctionPriceByItemID(ns.name, itemID)
        end,
    },
    {
        key = "auctionmaster",
        label = "AuctionMaster",
        detect = function()
            local api = AuctionMaster and AuctionMaster.API
            return api ~= nil and type(api.GetLowestPrice) == "function"
        end,
        price = function(itemID, link)
            return AuctionMaster.API.GetLowestPrice(link or itemID)
        end,
    },
    {
        key = "auctioneer",
        label = "Auctioneer",
        detect = function()
            local api = AucAdvanced and AucAdvanced.API
            return api ~= nil and type(api.GetMarketValue) == "function"
        end,
        price = function(itemID, link)
            return AucAdvanced.API.GetMarketValue(link or itemID)
        end,
    },
    {
        key = "tsm",
        label = "TSM",
        detect = function()
            return TSM_API ~= nil and type(TSM_API.GetCustomPriceValue) == "function"
        end,
        price = function(itemID)
            return TSM_API.GetCustomPriceValue("DBMinBuyout", "i:" .. itemID)
        end,
    },
}

local auctionCache = {}

local function plain(value)
    if type(issecretvalue) == "function" and issecretvalue(value) then return nil end
    return value
end

function Prices.Vendor(itemID)
    return select(11, ns.ItemInfo(itemID))
end

function Prices.Sources()
    local found = {}
    for _, source in ipairs(SOURCES) do
        if source.detect() then found[#found + 1] = source end
    end
    return found
end

function Prices.Active()
    local found = Prices.Sources()
    for _, source in ipairs(found) do
        if source.key == Storage.account.priceSource then return source end
    end
    return found[1]
end

function Prices.SetSource(key)
    Storage.account.priceSource = key
    auctionCache = {}
end

function Prices.Auction(itemID, link)
    local now = GetTime()
    local key = link or itemID
    local cached = auctionCache[key]
    if cached and (now - cached.at) < CACHE_TTL then return cached.value end
    local source = Prices.Active()
    if not source then return nil end
    local ok, value = pcall(source.price, itemID, link)
    value = ok and plain(value) or nil
    if type(value) ~= "number" or value <= 0 then value = nil end
    auctionCache[key] = { at = now, value = value }
    return value
end
