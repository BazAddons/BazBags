-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- Equipment condition and item tooltips beside the backpack balance.
---------------------------------------------------------------------------
local host = BazBags
local Gear = {}
host.Gear = Gear
local strip
local pieces, dirty = {}, true
local ICON, MIN_CELL, CELL = 20, 23, 30
local BOTTOM, TOP, ROW_GAP = 10, 12, 4
-- Forever's Camelot/PaperDollFrame.xml, including the ranged slot.
local slots = { "Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist",
    "Hands", "Waist", "Legs", "Feet", "Finger0", "Finger1", "Trinket0", "Trinket1",
    "MainHand", "SecondaryHand", "Ranged" }

local function Percent(left, total)
    if left == 0 then return 0 end
    return math.max(1, math.floor(left * 100 / total))
end

local function Tooltip(self)
    if not host:Get("gearTooltip") then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local _, _, cost = GameTooltip:SetInventoryItem("player", self.slot)
    GameTooltip:AddLine(" ")
    local detail = ("%s   %d / %d"):format(self.slotName, self.left, self.total)
    detail = detail .. ("  (%d%%)"):format(Percent(self.left, self.total))
    if self.left == 0 then detail = detail .. "  (Broken)" end
    GameTooltip:AddLine(detail, 1, .82, 0)
    if host:Get("overallDurability") then
        GameTooltip:AddLine(("All equipped durability points   %d / %d  (%d%%)"):format(strip.left,
            strip.total, Percent(strip.left, strip.total)), 1, 1, 1)
    end
    -- The native tooltip already prints the price in repair mode.
    if host:Get("repairCost") and type(cost) == "number" and not (issecretvalue and issecretvalue(cost))
        and cost > 0 and not (InRepairMode and InRepairMode()) then
        GameTooltip:AddLine("Repair cost  " .. host.Inventory.Coins(cost), 1, .82, 0)
    end
    GameTooltip:Show()
end

local function Tint(b, pct)
    b.icon:SetDesaturated(pct < 100)
    b.tint:SetShown(pct < 100)
    if pct >= 100 then return end
    if pct == 0 then b.tint:SetColorTexture(.96, .02, .02, .66)
    elseif pct < 25 then b.tint:SetColorTexture(1, .08, .05, .47)
    elseif pct < 50 then b.tint:SetColorTexture(1, .38, .03, .38)
    elseif pct < 75 then b.tint:SetColorTexture(1, .85, .06, .30)
    else b.tint:SetColorTexture(.20, .95, .32, .21) end
end

local function Piece(index)
    if pieces[index] then return pieces[index] end
    local b = CreateFrame("Frame", nil, strip)
    b:EnableMouse(true)
    host.Window.ToolSlot(b, ICON)
    b.tint = b:CreateTexture(nil, "ARTWORK", nil, 1)
    b.tint:SetAllPoints(b.icon)
    b.tint:AddMaskTexture(b.slotMask)
    b:SetScript("OnEnter", Tooltip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pieces[index] = b
    return b
end

local function RefreshPieces()
    local lookup = C_PaperDollInfo and C_PaperDollInfo.GetInventorySlotInfo
    local count = 0
    strip.left, strip.total = 0, 0
    if host:Get("durability") and lookup and GetInventoryItemDurability then
        for _, name in ipairs(slots) do
            local slotName = name .. "Slot"
            local slot = lookup(slotName)
            if slot then
                local left, total = GetInventoryItemDurability(slot)
                if left and total and total > 0 then
                    count = count + 1
                    local b = Piece(count)
                    b.slot, b.slotName = slot, _G[slotName:upper()] or name
                    b.left, b.total = left, total
                    strip.left, strip.total = strip.left + left, strip.total + total
                    b.icon:SetTexture(GetInventoryItemTexture("player", slot) or 134400)
                    b:EnableMouse(host:Get("gearTooltip"))
                    Tint(b, host:Get("durabilityTint") and Percent(left, total) or 100)
                    b:Show()
                end
            end
        end
    end
    for i = count + 1, #pieces do
        if GameTooltip:IsOwned(pieces[i]) then GameTooltip:Hide() end
        pieces[i]:Hide()
    end
    strip.count = count
    for i = 1, count do
        if GameTooltip:IsOwned(pieces[i]) then Tooltip(pieces[i]) end
    end
    dirty = nil
end

function Gear:Prepare(frame)
    if not strip then
        strip = CreateFrame("Frame", "BazBagsDurability", frame)
        strip.divider = strip:CreateTexture(nil, "ARTWORK")
        strip.divider:SetAtlas("options_horizontaldivider")
        strip.divider:SetHeight(1)
        frame:HookScript("OnHide", function() dirty = true end)
    end
    frame.money:SetShown(host:Get("showMoney"))
    strip.moneyWidth = host:Get("showMoney") and math.max(88, math.ceil(frame.money:GetWidth())) or 0
    strip.divider:SetShown(host:Get("footerRule"))
    if dirty then RefreshPieces() end
    return strip.count, strip.moneyWidth
end

-- Reserve the native money frame's current width before wrapping icons.
local function Metrics(width)
    if strip.count == 0 and strip.moneyWidth == 0 then return 12 end
    local available = math.max(MIN_CELL, width - strip.moneyWidth - (strip.moneyWidth > 0 and 6 or 0))
    local columns = math.max(1, math.min(strip.count, math.floor(available / MIN_CELL)))
    local cell = math.min(CELL, math.floor(available / columns))
    local rows = math.max(1, math.ceil(strip.count / columns))
    local body = rows * (ICON + ROW_GAP) - ROW_GAP
    local padding = strip.count > 0 and BOTTOM + TOP or 14
    return body + padding, columns, body, cell
end
Gear.Measure = Metrics

function Gear:Layout(frame, left, width)
    local height, columns, body, cell = Metrics(width)
    if not body then strip:Hide(); return height end
    local bottom = strip.count > 0 and BOTTOM or 6
    local gap = strip.count > 0 and 6 or 3
    strip.divider:ClearAllPoints()
    strip.divider:SetPoint("TOPLEFT", strip, "TOPLEFT", 0, gap)
    strip.divider:SetPoint("TOPRIGHT", strip, "TOPRIGHT", 0, gap)
    strip:ClearAllPoints()
    strip:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", left, bottom)
    strip:SetSize(width, body)
    strip:Show()
    frame.money:ClearAllPoints()
    frame.money:SetPoint("RIGHT", frame, "BOTTOMRIGHT", -left, bottom + body / 2)
    for i = 1, strip.count do
        local b = pieces[i]
        local row = math.floor((i - 1) / columns)
        b:ClearAllPoints()
        b:SetSize(cell, ICON)
        b:SetPoint("TOPLEFT", strip, "TOPLEFT", ((i - 1) % columns) * cell, -row * (ICON + ROW_GAP))
    end
    return height
end

-- Leave Blizzard's damage tracking intact so disabling the strip restores
-- the current warning immediately, even with the backpack closed.
local previousAlpha
local function UpdatePaperDoll()
    local doll = DurabilityFrame
    if not doll then return end
    if host:Get("durability") and GetInventoryItemDurability then
        previousAlpha = previousAlpha or doll:GetAlpha()
        doll:SetAlpha(0)
    elseif previousAlpha then
        doll:SetAlpha(previousAlpha)
        previousAlpha = nil
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("UPDATE_INVENTORY_DURABILITY")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(_, event, addon)
    if event == "ADDON_LOADED" and addon ~= "Blizzard_DurabilityFrame" then return end
    UpdatePaperDoll()
    dirty = true
    host.Window:QueueRefresh()
end)

host:OnSettingChanged(function(key)
    if key == "*" or key == "durability" then UpdatePaperDoll() end
    if key == "*" or key == "durability" or key == "durabilityTint" or key == "gearTooltip"
        or key == "overallDurability" or key == "repairCost" then
        dirty = true
        if not host:Get("gearTooltip") then
            for _, piece in ipairs(pieces) do
                if GameTooltip:IsOwned(piece) then GameTooltip:Hide() end
            end
        end
    end
end)
