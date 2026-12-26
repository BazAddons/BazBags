-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazBags: which category an item belongs in
--
-- Categories either stand alone or sit in a section (Equipment, Crafting)
-- that folds. LAYOUT is the order they appear in. Your own categories come
-- first; an item you pin to a category stays there whatever it is.
---------------------------------------------------------------------------
local host = BazBags
local C = {}
host.Categories = C

local IC = Enum and Enum.ItemClass or {}
local CLASS = {
    consumable = IC.Consumable or 0, container = IC.Container or 1, weapon = IC.Weapon or 2,
    gem = IC.Gem or 3, armor = IC.Armor or 4, reagent = IC.Reagent or 5,
    projectile = IC.Projectile or 6, tradegoods = IC.Tradegoods or 7,
    enhancement = IC.ItemEnhancement or 8, recipe = IC.Recipe or 9,
    quiver = IC.Quiver or 11, quest = IC.Questitem or 12, key = IC.Key or 13,
}

C.NAMES = {
    hearthstone = "Hearthstone", consumable = "Consumable", quest = "Quest",
    weapon = "Weapon", armor = "Armor", ammo = "Ammo",
    reagent = "Reagent", tradegoods = "Trade goods", recipe = "Recipe",
    container = "Bag", key = "Key", other = "Other", junk = "Junk", empty = "Empty",
    hidden = "Hidden",
}

-- Loose categories, and sections holding categories, in order. Your own
-- categories are put in front of these.
C.LAYOUT = {
    { category = "hearthstone" },
    { category = "consumable" },
    { category = "quest" },
    { section = "equipment", label = "Equipment", categories = { "weapon", "armor", "ammo" } },
    { section = "crafting", label = "Crafting", categories = { "reagent", "tradegoods", "recipe" } },
    { category = "container" },
    { category = "key" },
    { category = "other" },
    { category = "junk" },
    { category = "empty" },
    -- Things you always carry but don't need to see. Folded until you open
    -- it; its one category needs no name of its own under the header.
    { section = "hidden", label = "Hidden", categories = { "hidden" }, folded = true, noLabels = true },
}

-- Whether a section is folded: what you last chose, or its default.
function C.IsFolded(group)
    local folded = host:Get("folded") or {}
    local value = folded[group.section]
    if value == nil then return group.folded == true end
    return value
end

-- Hiding an item is pinning it to the Hidden category.
function C.Hide(itemID) C.Pin(itemID, "hidden") end
function C.IsHidden(itemID) return C.PinFor(itemID) == "hidden" end

-- Items that take you home.
local HEARTH = { [6948] = true, [110560] = true, [140192] = true, [64488] = true, [54452] = true, [93672] = true }

-- What the game says about an item, from its ID alone (no server wait).
local function Meta(itemID)
    if not (itemID and C_Item and C_Item.GetItemInfoInstant) then return nil end
    local _, _, _, equipLoc, _, classID, subclassID = C_Item.GetItemInfoInstant(itemID)
    return { classID = classID, subclassID = subclassID, equipLoc = equipLoc }
end
C.Meta = Meta

-- The category for one slot. info is C_Container.GetContainerItemInfo's
-- table, or nil for an empty slot; isQuest from GetContainerItemQuestInfo.
function C.Classify(info, isQuest)
    if not info then return "empty" end
    local itemID = info.itemID
    local pinned = itemID and C.PinFor(itemID)
    if pinned and C.Name(pinned) then return pinned end
    if itemID and HEARTH[itemID] then return "hearthstone" end
    if info.quality == 0 and not info.hasNoValue then return "junk" end
    local meta = Meta(itemID) or {}
    local class = meta.classID
    if isQuest or class == CLASS.quest then return "quest" end
    if class == CLASS.weapon then return "weapon" end
    if class == CLASS.armor then return "armor" end
    if class == CLASS.projectile or class == CLASS.quiver then return "ammo" end
    if class == CLASS.consumable then return "consumable" end
    if class == CLASS.reagent then return "reagent" end
    if class == CLASS.tradegoods or class == CLASS.gem or class == CLASS.enhancement then return "tradegoods" end
    if class == CLASS.recipe then return "recipe" end
    if class == CLASS.container then return "container" end
    if class == CLASS.key then return "key" end
    if info.quality == 0 then return "junk" end
    return "other"
end

---------------------------------------------------------------------------
-- Your own categories and pins
--
-- custom: list of { key, name }. pins: [itemID] = category key. Both are
-- saved, and kept by Reset all.
---------------------------------------------------------------------------

local function Custom() return host:Get("custom") or {} end

function C.Name(key)
    if key == "tradeVendor" and BazTrade then return "Vendor" end
    if key == "tradeAuction" and BazTrade then return "Auction" end
    if key == "tradeBank" and BazTrade then return "Bank" end
    if C.NAMES[key] then return C.NAMES[key] end
    for _, entry in ipairs(Custom()) do
        if entry.key == key then return entry.name end
    end
end

function C.CustomList() return Custom() end

function C.PinFor(itemID)
    local pins = host:Get("pins")
    return pins and pins[itemID]
end

local function Copy(t)
    local out = {}
    for k, v in pairs(t or {}) do out[k] = type(v) == "table" and Copy(v) or v end
    return out
end

function C.Pin(itemID, key)
    local pins = Copy(host:Get("pins"))
    pins[itemID] = key
    host:Set("pins", pins)
end

function C.Unpin(itemID) C.Pin(itemID, nil) end

-- A new category of your own; returns its key, or nil for a blank name.
function C.Create(name)
    name = name and name:match("^%s*(.-)%s*$")
    if not name or name == "" then return nil end
    local list = Copy(Custom())
    local n = 1
    while C.Name("custom" .. n) do n = n + 1 end
    local key = "custom" .. n
    list[#list + 1] = { key = key, name = name }
    host:Set("custom", list)
    return key
end

-- Removes one of your categories; items pinned to it go back to their own.
function C.Delete(key)
    local list = {}
    for _, entry in ipairs(Custom()) do
        if entry.key ~= key then list[#list + 1] = Copy(entry) end
    end
    local pins = {}
    for itemID, pinned in pairs(host:Get("pins") or {}) do
        if pinned ~= key then pins[itemID] = pinned end
    end
    host:Set("pins", pins)
    host:Set("custom", list)
end

function C.IsCustom(key) return C.NAMES[key] == nil and C.Name(key) ~= nil end

-- The full order: your categories, then LAYOUT.
function C.Groups()
    local groups = {}
    for _, entry in ipairs(Custom()) do groups[#groups + 1] = { category = entry.key } end
    if BazTrade and BazTrade.IsVendorSlot then
        if BazTrade.BagCategory and BazTrade:Get("groups") then
            groups[#groups + 1] = {
                section = "bazTrade", label = "BazTrade", dynamic = true,
                categories = { "tradeAuction", "tradeVendor", "tradeBank" },
            }
        else
            groups[#groups + 1] = { category = "tradeVendor", dynamic = true }
        end
    end
    for _, group in ipairs(C.LAYOUT) do groups[#groups + 1] = group end
    return groups
end
