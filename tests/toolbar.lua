-- Exercise the real settings, bag window, item buttons and merchant events.
local host, window = BazBags, BazBags.Window
host.AddToSettings = function() end
local known, cast, targeting, used = false, 0, false, 0
local learned, buttons = {}, {}
C_SpellBook = { IsSpellKnown = function(id) return (id == 1296017 and known) or learned[id] end }
C_Spell = { GetSpellTexture = function(id) return id == 1296017 and 12345 or id end }
local tool, repairAll, repairItem
local create = CreateFrame
function CreateFrame(kind, name, parent, template)
    local b = create(kind, name, parent, template)
    if template == "InsecureActionButtonTemplate" then
        assert(not InCombatLockdown() and parent == BazBagsFrame)
        b.attributes = {}
        function b:SetAttribute(key, value)
            assert(not InCombatLockdown())
            assert(key == "type1" or key == "spell1" or key == "useOnKeyDown", "unexpected secure target")
            if key == "spell1" then
                assert(not buttons[value])
                buttons[value] = self
                if value == 1296017 then tool = b end
            end
            self.attributes[key] = value
        end
        function b:RegisterForClicks(...) assert(select("#", ...) == 1 and (...) == "LeftButtonUp") end
        function b:GetAttribute(prefix, key, suffix)
            if not key then return self.attributes[prefix] end
            return self.attributes[prefix .. key .. suffix]
        end
        -- Matches the template in Forever's Blizzard_FrameXML/SecureTemplates.xml.
        b:SetScript("OnClick", TestNativeSpellClick or function(self, button, down)
            if not InCombatLockdown() then SecureActionButton_OnClick(self, button, down) end
        end)
    elseif template == "ContainerFrameItemButtonTemplate" then
        function b:GetBagID() return self.bag end
        b:SetScript("OnClick", function(self, button)
            assert(button == "LeftButton" and targeting)
            if ContainerFrameItemButton_OnClick then return ContainerFrameItemButton_OnClick(self, button) end
            C_Container.UseContainerItem(self:GetBagID(), self:GetID())
        end)
    elseif template == "UIPanelButtonTemplate" then
        function b:SetText(label)
            self.text = label
            if label == "Repair All" then repairAll = self elseif label == "Repair Item" then repairItem = self end
        end
        function b:SetEnabled(value) self.enabled = value end
        function b:Disable() self.enabled = false end
    end
    return b
end
function CastSpellByID(id, unit)
    assert(C_SpellBook.IsSpellKnown(id) and unit == nil and not InCombatLockdown())
    cast, targeting = cast + 1, true
end
function SpellCanTargetItem() return targeting end
function SpellCanTargetItemID() return false end
function C_Container.UseContainerItem(bag, slot)
    assert(targeting and bag == 0 and slot == 1)
    used, targeting = used + 1, false
end
-- Optional integration runs supply the installed client's click dispatcher.
if not SecureActionButton_OnClick then
    function SecureActionButton_OnClick(b, mouse, down)
        assert(b:GetAttribute("type1") == "spell" and b:GetAttribute("useOnKeyDown") == false)
        if mouse == "LeftButton" and not down then CastSpellByID(b:GetAttribute("spell1")) end
    end
end

local names = { "Head", "Neck", "Shoulder", "Shirt", "Chest", "Waist", "Legs", "Feet", "Wrist",
    "Hands", "Finger0", "Finger1", "Trinket0", "Trinket1", "Back", "MainHand", "SecondaryHand", "Ranged", "Tabard" }
local ids, gear, scans = {}, {}, 0
for id, name in ipairs(names) do ids[name .. "Slot"] = id end
C_PaperDollInfo = { GetInventorySlotInfo = function(name) return assert(ids[name]) end }
for _, slot in ipairs({1,3,5,6,7,8,9,10,16,17,18}) do gear[slot] = { 100, 100 } end
gear[1], gear[3], gear[5], gear[2] = {0,100}, {1,250}, {23,100}, {0,0}
function GetInventoryItemDurability(id)
    scans = scans + 1
    if gear[id] then return unpack(gear[id]) end
end
function GetInventoryItemTexture(unit, id) assert(unit == "player"); return id + 1000 end
local hovered, lines, itemCost
function GameTooltip:SetInventoryItem(unit, slot) assert(unit == "player"); hovered, lines = slot, {}; return true, false, itemCost end
function GameTooltip:SetSpellByID(id) assert(C_SpellBook.IsSpellKnown(id)); lines = {} end
function GameTooltip:AddLine(s) lines[#lines + 1] = s end

Enum.PlayerInteractionType = { Merchant = 5 }
MerchantFrame = CreateFrame("Frame", "MerchantFrame", UIParent)
MerchantFrame:Hide()
local vendor = false
function CanMerchantRepair() return vendor end
function GetRepairAllCost() error("backpack requested a merchant quote") end
function RepairAllItems() error("backpack triggered a repair") end
function MerchantRepairItemButton_OnClick() error("backpack triggered repair mode") end
local function event(name, ...)
    TestFire(name, ...)
    TestAdvance(.08)
end
local function click(b) b:GetScript("OnClick")(b, "LeftButton", false) end
local function icons()
    local result = {}
    for _, b in ipairs(TestFrames) do
        if b.parent == BazBagsDurability and b.slot and b:IsVisible() then result[#result + 1] = b end
    end
    return result
end

TestItem(0, 1, 900, 0)
TestFire("ADDON_LOADED", "BazBags")
TestFire("PLAYER_LOGIN")
DurabilityFrame = CreateFrame("Frame", nil, UIParent)
DurabilityFrame:SetAlpha(.8)
TestFire("ADDON_LOADED", "Blizzard_DurabilityFrame")
assert(DurabilityFrame:GetAlpha() == 0)
ToggleAllBags()
local f = window:Frame()
local function checkFrame(owner, size)
    local mask, icon, trim = owner.slotMask, owner.icon, owner.trim
    assert(mask:GetTexture() == "Interface\\Common\\common-iconmask" and mask.parent == owner)
    assert(mask:GetWidth() == size and mask:GetHeight() == size and mask:GetPoint() == "TOP")
    assert(mask.coords[1] == 1/64 and mask.coords[2] == 63/64 and mask.coords[3] == 1/64 and mask.coords[4] == 63/64)
    assert(icon.mask == mask and icon:GetPoint() == "CENTER" and select(2, icon:GetPoint()) == mask)
    assert(icon:GetWidth() == size and icon:GetHeight() == size)
    assert(trim.mask == mask and trim:GetTexture() == "Interface\\Buttons\\UI-Quickslot2" and trim.layer == "OVERLAY")
    assert(trim:GetWidth() == size * 64 / 37 and trim:GetHeight() == trim:GetWidth() and select(5, trim:GetPoint()) == -size / 37)
end
local function checkRow(shown)
    assert(not f.tradeButton, "BazTrade shortcut requires BazTrade")
    local search = f.search
    local point, parent, relative, x, y = search:GetPoint(search:GetNumPoints())
    assert(not f.sort and search:GetHeight() == 20 and point == "TOPRIGHT" and parent == f and relative == point)
    local left, owner, edge, dx, dy = search:GetPoint(1)
    assert(left == "TOPLEFT" and owner == f and edge == left and dy == y)
    assert(y == -37 and x == -dx and dx == 62, "search margins must match")
    if not shown then return end
    assert(tool:IsVisible() and not tool.label and not tool.text and tool.icon.texture == 12345)
    assert(tool:GetWidth() == search:GetHeight() and tool:GetHeight() == search:GetHeight())
    local a, s, z, gap, center = tool:GetPoint()
    assert(a == "LEFT" and s == search and z == "RIGHT" and gap == 4 and center == 0)
    checkFrame(tool, search:GetHeight())
    assert(tool.highlight.mask == tool.slotMask and tool.pushed.mask == tool.slotMask)
end
local function checkGear()
    local strip = BazBagsDurability
    assert(strip.divider:GetHeight() == 1 and strip.divider.atlas == "options_horizontaldivider")
    assert(strip.divider:GetPoint() == "TOPLEFT" and select(5, strip.divider:GetPoint()) > 0)
    assert(strip:GetPoint() == "BOTTOMLEFT" and strip:GetParent() == f)
    local point, parent, rel, dx, center = f.money:GetPoint()
    assert(point == "RIGHT" and parent == f and rel == "BOTTOMRIGHT" and dx == -12)
    local list = icons()
    local lastX, lastY, lastBottom = 0, nil, 0
    for i, b in ipairs(list) do
        checkFrame(b, 20)
        local _, _, _, x, y = b:GetPoint()
        assert(x >= 0 and x + b:GetWidth() + 6 + f.money:GetWidth() <= strip:GetWidth())
        assert(-y + b:GetHeight() <= strip:GetHeight())
        if y == lastY then assert(x >= lastX) else assert(-y >= lastBottom) end
        lastX, lastY, lastBottom = x + b:GetWidth(), y, -y + b:GetHeight()
        assert(b.tint.mask == b.slotMask and b.tint:IsShown() == (b.left < b.total))
        assert(b.icon.desaturated == (b.left < b.total))
        assert(not b.track and not b.percent and not b.fill)
    end
    if #list > 0 then
        local top = -select(5, list[1]:GetPoint())
        assert(math.abs(center - (10 + (strip:GetHeight() - top) / 2)) < .01)
        if #list * 23 + 6 + f.money:GetWidth() <= strip:GetWidth() then assert(lastY == -top) end
    end
end
checkRow(false)
checkGear()
local pieces = icons()
assert(#pieces == 11 and not tool and not repairAll, "ordinary bag without a merchant")
assert(pieces[1].slot == 1 and pieces[1].icon.texture == 1001)
assert(pieces[1].tint.rgba[4] > pieces[2].tint.rgba[4] and pieces[2].tint.rgba[2] < .1)
assert(pieces[11].slot == 18 and not pieces[11].tint:IsShown())
itemCost = 12345
pieces[1].scripts.OnEnter(pieces[1])
assert(hovered == 1 and lines[2]:find("Broken") and lines[3]:find("824 / 1250"))
assert(lines[4]:find("1g 23s 45c"))
itemCost = nil
pieces[2].scripts.OnEnter(pieces[2])
assert(lines[2]:find("1 / 250  %(1%%%)") and not lines[4])
pieces[2].scripts.OnLeave(pieces[2])
-- Reflow when the coin buttons expand or contract, without rescanning gear.
local before = scans
for _, coins in ipairs({88, 168, 112}) do
    f.money:SetWidth(coins)
    event("PLAYER_MONEY")
    checkGear()
end
assert(scans == before)

event("BAG_UPDATE", 0)
assert(scans == before, "gear rescanned after unrelated item changes")
host:Set("columns", 6)
TestAdvance(.08)
checkGear()
gear[1], gear[18] = { 78, 100 }, nil
event("PLAYER_EQUIPMENT_CHANGED", 18)
assert(#icons() == 10 and pieces[1].tint.rgba[2] > .9)
for _, check in ipairs({ {100, 0}, {99, .21}, {75, .21}, {74, .30}, {50, .30},
    {49, .38}, {25, .38}, {24, .47}, {1, .47}, {0, .66} }) do
    gear[1] = { check[1], 100 }
    event("UPDATE_INVENTORY_DURABILITY")
    checkGear()
    assert((pieces[1].tint:IsShown() and pieces[1].tint.rgba[4] or 0) == check[2])
end
gear[1] = { 0, 100 }
event("UPDATE_INVENTORY_DURABILITY")
assert(pieces[1].tint.rgba[4] == .66)
local durability = GetInventoryItemDurability
GetInventoryItemDurability = nil
event("UPDATE_INVENTORY_DURABILITY")
assert(#icons() == 0 and BazBagsDurability.divider:IsVisible() and f.money:IsVisible())
GetInventoryItemDurability = durability
event("UPDATE_INVENTORY_DURABILITY")

known = true
event("SPELLS_CHANGED")
checkRow(true)
host:Set("decipher", false)
host:Set("showSearch", false)
host:Set("portraitShortcuts", false)
host:Set("showMoney", false)
host:Set("durabilityTint", false)
host:Set("footerRule", false)
TestAdvance(.1)
assert(not tool:IsShown() and not f.search:IsShown() and not f.portraitButton:IsShown())
assert(not f.money:IsShown() and #icons() == 10 and not BazBagsDurability.divider:IsShown())
assert(not pieces[1].icon.desaturated and not pieces[1].tint:IsShown())
host:Set("gearTooltip", false)
TestAdvance(.1)
assert(not pieces[1].canClick)
host:Set("durability", false)
assert(DurabilityFrame:GetAlpha() == .8)
TestAdvance(.1)
assert(not BazBagsDurability:IsShown() and #icons() == 0)
host:Set("decipher", true)
TestAdvance(.1)
assert(tool:IsVisible() and not f.search:IsShown())
for _, key in ipairs({"showSearch","portraitShortcuts","showMoney","durabilityTint","footerRule","gearTooltip","durability"}) do
    host:Set(key, true)
end
TestAdvance(.1)
assert(DurabilityFrame:GetAlpha() == 0)
checkGear()
checkRow(true)
tool.scripts.OnEnter(tool)
assert(lines[1] == "Decipher" and lines[2]:find("untranslated scroll"))
tool.scripts.OnLeave(tool)
tool.scripts.OnDisable(tool)
assert(tool.icon.desaturated)
tool.scripts.OnEnable(tool)
assert(not tool.icon.desaturated)
assert(cast == 0 and used == 0 and tool.attributes.spell1 == 1296017)
host:Set("columns", 10)
TestAdvance(.08)
checkRow(true)
checkGear()
for _, size in ipairs({ .6, 1.5, 1 }) do
    host:Set("scale", size)
    TestAdvance(.08)
    checkRow(true)
    checkGear()
end
-- Stress every supported column count with more durable pieces than
-- usually available. No overlap with the next row, divider or search.
local savedGear = gear
gear = {}
for slot = 1, #names do gear[slot] = { 100, 100 } end
event("UPDATE_INVENTORY_DURABILITY")
for columns = 6, 20 do
    host:Set("columns", columns)
    TestAdvance(.08)
    assert(#icons() == #names)
    for _, coins in ipairs({88, 168, 112}) do
        f.money:SetWidth(coins)
        event("PLAYER_MONEY")
        checkGear()
    end
    checkRow(true)
end
gear = savedGear
host:Set("columns", 10)
event("UPDATE_INVENTORY_DURABILITY")
click(tool)
assert(cast == 1 and targeting and used == 0)
click(BazBagsSlot10_1)
assert(used == 1 and not targeting)
TestCombat = true
event("PLAYER_REGEN_DISABLED")
assert(not tool:IsVisible())
checkRow(false)
click(tool)
ToggleAllBags()
ToggleAllBags()
assert(not tool:IsVisible() and window:IsShown() and cast == 1)
known = false
event("SPELLS_CHANGED")
TestCombat = false
event("PLAYER_REGEN_ENABLED")
assert(not tool:IsVisible())
checkRow(false)
known = true
event("SPELLS_CHANGED")
assert(tool:IsVisible())
ToggleAllBags()
assert(not tool:IsVisible())
ToggleAllBags()
assert(tool:IsVisible() and cast == 1 and used == 1)

MerchantFrame:Show()
event("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 5)
assert(not repairAll, "non-repair merchant")
local footerHeight = BazBagsDurability:GetHeight()
vendor = true
event("MERCHANT_SHOW")
event("MERCHANT_UPDATE")
assert(not repairAll and not repairItem and BazBagsDurability:GetHeight() == footerHeight)
host:Set("columns", 6)
TestAdvance(.08)
for _, mode in ipairs({ "square", "landscape", "portrait", "manual" }) do
    host:Set("layout", mode)
    TestAdvance(.08)
    assert(not repairAll and not repairItem)
    checkGear()
    checkRow(true)
end
-- Repairing through the shop still clears the damaged tint.
gear[1] = {100, 100}
event("UPDATE_INVENTORY_DURABILITY")
assert(not pieces[1].tint:IsShown() and not pieces[1].icon.desaturated)
MerchantFrame:Hide()
event("MERCHANT_CLOSED")
OpenAllBags()
assert(#icons() == 10 and cast == 1 and used == 1)
-- A mage enchanter, then a rogue enchanter, on the narrowest bag.
learned[13262] = true
event("SPELLS_CHANGED")
local de = assert(buttons[13262])
assert(de:IsVisible() and tool:IsVisible() and not buttons[1804])
checkRow(true)
assert(select(4, de:GetPoint()) == 28)
de.scripts.OnEnter(de)
assert(lines[1] == "Disenchant" and lines[2]:find("Destroys"))
host:Set("disenchant", false)
TestAdvance(.1)
assert(not de:IsShown())
checkRow(true)
known, learned[1804] = false, true
event("SPELLS_CHANGED")
local lock = assert(buttons[1804])
assert(lock:IsVisible() and not tool:IsShown() and select(4,lock:GetPoint()) == 4)
lock.scripts.OnEnter(lock)
assert(lines[1] == "Pick Lock")
host:Set("disenchant", true)
TestAdvance(.1)
assert(de:IsVisible() and select(4,de:GetPoint()) == 28)
host:Set("itemAbilities", false)
TestAdvance(.1)
assert(not de:IsShown() and not lock:IsShown())
checkRow(false)
host:Set("pickLock", false)
host:Set("itemAbilities", true)
TestAdvance(.1)
assert(not lock:IsShown() and de:IsVisible() and select(4,de:GetPoint()) == 4)
host:Set("pickLock", true)
TestAdvance(.1)
for _, b in ipairs({lock, de}) do
    click(b)
    assert(targeting and used == 1)
    targeting = false
end
assert(cast == 3)
TestCombat = true
event("PLAYER_REGEN_DISABLED")
assert(not lock:IsShown() and not de:IsShown())
checkRow(false)
print("durability, merchant and item ability tests passed")
