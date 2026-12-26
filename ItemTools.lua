-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- Known item-targeted spells beside the bag search. Forever's
-- InsecureActionButtonTemplate (Blizzard_FrameXML/SecureTemplates.xml)
-- dispatches secure clicks only outside combat, without making the movable
-- backpack a protected parent. Never replace its OnClick or set a target.
---------------------------------------------------------------------------
local host = BazBags
local Tools = {}
host.ItemTools = Tools

local spells = {
    { key = "decipher", id = 1296017, label = "Decipher", hint = "Click, then choose an untranslated scroll in your bags." },
    { key = "pickLock", id = 1804, label = "Pick Lock", hint = "Click, then choose a locked item in your bags." },
    { key = "disenchant", id = 13262, label = "Disenchant", hint = "Destroys the selected item. Click, then choose equipment in your bags." },
}

local function SkinTool(button, size)
    button:SetSize(size, size)
    host.Window.ToolSlot(button, size)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
    button:GetHighlightTexture():AddMaskTexture(button.slotMask)
    button:GetPushedTexture():AddMaskTexture(button.slotMask)
end

local function TradeButton(frame, size)
    local button = CreateFrame("Button", "BazBagsTradeButton", frame)
    SkinTool(button, size)
    button.icon:SetTexture(133784)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("BazTrade", 1, .82, 0)
        GameTooltip:AddLine(BazTrade.atAH and "Open the BazTrade auction tab." or "Click to open or close BazTrade.", 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    button:SetScript("OnClick", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        BazTrade:ToggleFromBags(frame)
    end)
    return button
end

local function MakeButton(frame, spell, size)
    local button = CreateFrame("Button", nil, frame, "InsecureActionButtonTemplate")
    button:RegisterForClicks("LeftButtonUp")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("type1", "spell")
    button:SetAttribute("spell1", spell.id)
    SkinTool(button, size)
    button:SetScript("OnDisable", function(self) self.icon:SetDesaturated(true) end)
    button:SetScript("OnEnable", function(self) self.icon:SetDesaturated(false) end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetSpellByID(spell.id)
        GameTooltip:AddLine(spell.label, 1, 1, 1)
        GameTooltip:AddLine(spell.hint, 1, .82, 0, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return button
end

function Tools:Layout(frame)
    local trade = BazTrade and BazTrade.ToggleFromBags and BazTrade:IsReady() or false
    if self.hasTool ~= nil and self.tradeReady == trade then return self.hasTool end
    self.tradeReady = trade
    -- Search owns the row height. Anchor the buttons to its right edge so
    -- the visible mask and both search borders share the same centerline.
    local size, gap, inset = frame.search:GetHeight(), 4, 12
    local offset = 0
    local usable = host:Get("enabled") and host:Get("itemAbilities") and not InCombatLockdown() and C_SpellBook and C_SpellBook.IsSpellKnown
        and C_Spell and C_Spell.GetSpellTexture and C_XMLUtil and C_XMLUtil.GetTemplateInfo
        and C_XMLUtil.GetTemplateInfo("InsecureActionButtonTemplate")
    for _, spell in ipairs(spells) do
        local texture = usable and host:Get(spell.key) and C_SpellBook.IsSpellKnown(spell.id) and C_Spell.GetSpellTexture(spell.id)
        if texture then
            local b = spell.button or MakeButton(frame, spell, size)
            spell.button = b
            b:ClearAllPoints()
            b:SetPoint("LEFT", frame.search, "RIGHT", offset + gap, 0)
            b.icon:SetTexture(texture)
            b:Show()
            offset = offset + size + gap
        elseif spell.button then
            if GameTooltip:IsOwned(spell.button) then GameTooltip:Hide() end
            spell.button:Hide()
        end
    end
    if trade then
        frame.tradeButton = frame.tradeButton or TradeButton(frame, size)
        frame.tradeButton:ClearAllPoints()
        frame.tradeButton:SetPoint("LEFT", frame.search, "RIGHT", offset + gap, 0)
        frame.tradeButton:Show()
        offset = offset + size + gap
    elseif frame.tradeButton then
        frame.tradeButton:Hide()
    end
    -- Mirror the portrait clearance. Only widen both margins if the
    -- shortcuts would otherwise reach the outer frame.
    local margin = math.max(62, inset + offset)
    frame.search:ClearAllPoints()
    frame.search:SetPoint("TOPLEFT", frame, "TOPLEFT", margin, -37)
    frame.search:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -margin, -37)
    self.hasTool = offset > 0
    return self.hasTool
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "SPELLS_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function()
    Tools.hasTool = nil
    local frame = host.Window:Frame()
    if frame and frame:IsShown() then host.Window:QueueRefresh() end
end)
host:OnSettingChanged(function(key)
    if key == "enabled" or key == "itemAbilities" or key == "*" then Tools.hasTool = nil end
    for _, spell in ipairs(spells) do
        if key == spell.key then Tools.hasTool = nil end
    end
end)
