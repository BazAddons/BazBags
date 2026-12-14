-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazBags: the bag slots, and the portrait's clicks
--
-- A row of the bags you have equipped, under the search box: drag a bag
-- onto a slot to equip it, drag one off to take it out. The reagent bag
-- slot, where the game has one, sits a little apart because it only takes
-- reagent bags.
--
-- The portrait in the top-left corner:
--   left-click    show or hide the bag slots
--   middle-click  show or hide the Hidden section
--   right-click   settings
---------------------------------------------------------------------------
local host = BazBags
local C = host.Categories
local Window = host.Window

local BagSlots = {}
host.BagSlots = BagSlots

local SLOT, GAP, REAGENT_GAP = 37, 4, 12
BagSlots.HEIGHT = SLOT + 8

local row

-- Bags 1..NUM_BAG_SLOTS, then the reagent bag where there is one.
local function Slots()
    local list = {}
    local toInv = C_Container.ContainerIDToInventoryID
    if not toInv then return list end
    for bag = 1, NUM_BAG_SLOTS or 4 do
        local inv = toInv(bag)
        if inv then list[#list + 1] = { inv = inv, bag = bag } end
    end
    if (NUM_REAGENTBAG_SLOTS or 0) > 0 then
        local bag = (Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag) or ((NUM_BAG_SLOTS or 4) + 1)
        local inv = toInv(bag)
        if inv then list[#list + 1] = { inv = inv, bag = bag, reagent = true } end
    end
    return list
end
BagSlots.Slots = Slots

local function Update(button)
    local texture = GetInventoryItemTexture("player", button.inv)
    local link = GetInventoryItemLink("player", button.inv)
    SetItemButtonTexture(button, texture or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag")
    SetItemButtonQuality(button, link and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(link) or nil, link)
    local slots = link and C_Container.GetContainerNumSlots(button.bag)
    SetItemButtonCount(button, slots and slots > 0 and slots or nil)
end

local function OnEnter(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local label = self.reagent and "Reagent bag slot" or "Bag slot"
    if GetInventoryItemLink("player", self.inv) then
        GameTooltip:SetInventoryItem("player", self.inv)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(label, 1, 0.82, 0)
    else
        GameTooltip:ClearLines()
        GameTooltip:AddLine(label, 1, 0.82, 0)
        GameTooltip:AddLine("Empty", 0.7, 0.7, 0.7)
    end
    if self.reagent then
        GameTooltip:AddLine("Takes a reagent bag only.", 1, 1, 1, true)
    else
        GameTooltip:AddLine("Drag a bag here to equip it, or drag it off to take it out.", 1, 1, 1, true)
    end
    GameTooltip:Show()
end

local function Build(frame)
    row = CreateFrame("Frame", nil, frame)
    row:SetHeight(SLOT)
    row.buttons = {}
    local x = 0
    for i, slot in ipairs(Slots()) do
        if slot.reagent and i > 1 then x = x + REAGENT_GAP end
        local button = CreateFrame("ItemButton", ("BazBagsBagSlot%d"):format(i), row)
        button:SetSize(SLOT, SLOT)
        button:SetPoint("LEFT", row, "LEFT", x, 0)
        button.inv, button.bag, button.reagent = slot.inv, slot.bag, slot.reagent
        button:RegisterForDrag("LeftButton")
        button:SetScript("OnEnter", OnEnter)
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        button:SetScript("OnClick", function(self) if CursorHasItem() then PutItemInBag(self.inv) end end)
        button:SetScript("OnDragStart", function(self) PickupBagFromSlot(self.inv) end)
        button:SetScript("OnReceiveDrag", function(self) PutItemInBag(self.inv) end)
        row.buttons[i] = button
        x = x + SLOT + GAP
    end
    row:SetWidth(math.max(1, x - GAP))
    row:Hide()
    return row
end

-- Called by the window as it lays out: places the row and returns the
-- height it takes, 0 when hidden.
function BagSlots:Layout(frame, left, top)
    if not host:Get("bagSlots") then
        if row then row:Hide() end
        return 0
    end
    row = row or Build(frame)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -top)
    for _, button in ipairs(row.buttons) do Update(button) end
    row:Show()
    return BagSlots.HEIGHT
end

function BagSlots:Row() return row end

---------------------------------------------------------------------------
-- The portrait
---------------------------------------------------------------------------

local function ToggleHidden()
    local group
    for _, g in ipairs(C.Groups()) do if g.section == "hidden" then group = g end end
    if not group then return end
    local folded = {}
    for k, v in pairs(host:Get("folded") or {}) do folded[k] = v end
    folded.hidden = not C.IsFolded(group)
    host:Set("folded", folded)
end

function BagSlots:OnPortraitClick(mouse)
    if mouse == "RightButton" then
        host:ShowOptions()
    elseif mouse == "MiddleButton" then
        ToggleHidden()
    else
        host:Set("bagSlots", not host:Get("bagSlots"))
    end
end

function BagSlots:AttachPortrait(frame)
    local portrait = frame.GetPortrait and frame:GetPortrait()
    local button = CreateFrame("Button", nil, frame)
    button:SetSize(44, 44)
    if portrait then button:SetPoint("CENTER", portrait, "CENTER", 0, 0) else button:SetPoint("TOPLEFT", -6, 6) end
    button:SetFrameLevel(frame:GetFrameLevel() + 10)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
    button:SetScript("OnClick", function(_, mouse) BagSlots:OnPortraitClick(mouse) end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("BazBags", 1, 0.82, 0)
        GameTooltip:AddLine((host:Get("bagSlots") and "Click to hide your bag slots" or "Click to show your bag slots"), 1, 1, 1)
        local count = Window.hiddenCount or 0
        GameTooltip:AddLine(("Middle-click to show or hide hidden items (%d)"):format(count), 1, 1, 1)
        GameTooltip:AddLine("Right-click for settings", 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame.portraitButton = button
    return button
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "BAG_CONTAINER_UPDATE", "UNIT_INVENTORY_CHANGED" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function() Window:QueueRefresh() end)
