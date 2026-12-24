-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- Character-panel side tabs and a single sliding drawer. Live bank buttons
-- never move between slots. Snapshots use only the bag's visual primitives.
---------------------------------------------------------------------------
local host = BazBags
local Inventory, Window = host.Inventory, host.Window
local Drawer = {}
host.Drawer = Drawer

local ART = "Interface\\AddOns\\BazBags\\Skin\\Assets\\"
-- Keep the client fallbacks for a missing or incomplete installation.
local BANK_ICON = "Interface\\Icons\\INV_SideTab_Bank_c60"
local ALT_ICON = "Interface\\Icons\\Achievement_GuildPerk_MobileBanking"
local TEMPLATE = "CamelotBankItemButtonTemplate"
local SLOT, GAP, COLS, INSET = Window.SLOT, Window.GAP, 8, 16
-- Space measured from the visible metal rim, in unscaled UI units.
local TITLE_Y, DETAIL_Y = 9, 35
local BANK_TOP, BANK_BOTTOM, LIVE_TOP = 59, 17, 83
local ALT_TOP, PLAIN_TOP, FOOTER = 66, 40, 34
local STEP = SLOT + GAP
local BASE_WIDTH = COLS * STEP - GAP + 2 * INSET
local drawerWidth = BASE_WIDTH
local window, panel, clip, bankTab, altTab, tabWidth
local EDGE, OVERLAP = 8, 2
local sideTabs
local mode, source, row, movingTab, guildTab, guildIndex
local passive, live, visible = {}, {}, {}
local headers, labels, rules = {}, {}, {}
local amount, target, dragging = 0, nil, false

local function Stamp(when)
    return when and date("%Y-%m-%d %H:%M", when) or "unknown"
end

-- An intrinsic ItemButton has the same mask, bevel, quality overlay and
-- count as the backpack. No container template, bag/slot, click, drag,
-- item location or live item lookup is attached to these display cells.
local function CachedItem(index, item)
    local cell = passive[index]
    if not cell then
        cell = CreateFrame("ItemButton", nil, panel)
        cell.snapshot = true
        cell.emptyBackgroundAtlas = "bags-item-slot64"
        -- Only local category preferences can change from a snapshot.
        cell:RegisterForClicks("RightButtonUp")
        cell:SetScript("OnClick", function(self, mouse)
            local item = self.snapshotItem
            if mouse == "RightButton" and IsShiftKeyDown() and item and not target and amount == 1 then
                host.Menu:OpenItem(self, { itemID = item.id, quality = item.quality, hasNoValue = item.hasNoValue }, item.quest)
            end
        end)
        cell:SetMouseClickEnabled(false)
        cell:SetSize(SLOT, SLOT)
        cell:SetScript("OnEnter", function(self)
            local saved = self.snapshotItem
            if not saved then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(saved.link or ("item:" .. saved.id))
            GameTooltip:AddLine("Last seen  -  Read only", 1, .82, 0)
            GameTooltip:Show()
        end)
        cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
        passive[index] = cell
    end
    cell.snapshotItem = item
    cell:SetMouseMotionEnabled(item ~= nil)
    Window.PaintSlot(cell, item and (item.icon or 134400), item and item.quality,
        item and (item.link or item.id), item and item.count)
    return cell
end

-- Use Forever's bank button, including its modifier, split and drag
-- behavior. Keep each button tied to a single physical slot. A delayed
-- split or mouse-up after scrolling or changing sessions cannot move it.
local function Guard(fn, click)
    return function(self, ...)
        if mode ~= "bank" or target or amount < 1 or not self.inView or not self:IsVisible()
            or not Inventory.live or not Inventory:CanUseBank() then return end
        local now = C_Container.GetContainerItemInfo(self:GetBankTabID(), self:GetContainerSlotID())
        local shown = self.itemInfo
        if (now and now.isLocked) or (now and now.itemID) ~= (shown and shown.itemID)
            or (now and now.hyperlink) ~= (shown and shown.hyperlink)
            or (now and now.stackCount) ~= (shown and shown.stackCount) then return end
        if click and now and (...) == "RightButton" and IsShiftKeyDown() then
            host.Menu:Open(self, self:GetBankTabID(), self:GetContainerSlotID())
            return
        end
        return fn(self, ...)
    end
end

-- Draw the bag watermark behind the count just like an empty backpack slot.
local function PaintFree(button, entry)
    if button.freeArt then button.freeArt:Hide() end
    if not entry or not entry.freeCount then return end
    if not button.freeArt then
        local art = button:CreateTexture(nil, "ARTWORK", nil, 1)
        art:SetAllPoints(button)
        art:SetDesaturated(true)
        if EMPTY_BAG_SLOT_EFFECT_COLOR then art:SetVertexColor(EMPTY_BAG_SLOT_EFFECT_COLOR:GetRGBA())
        else art:SetVertexColor(.4, .4, .4, .65) end
        button.freeArt = art
    end
    button.freeArt:SetTexture(entry.icon or "Interface\\Icons\\ui-hud-actionbar-bag")
    button.freeArt:Show()
    SetItemButtonCount(button, entry.freeCount)
end

-- Camelot replaces the intrinsic bag bevel with a bank-only normal
-- atlas on every Refresh. Restore the same normal art and empty slot as
-- ItemButton.xml. The stock bank still owns quality, count, cooldown,
-- filtering, locks, quest markers and every live interaction.
local function RefreshLive(button, initialized)
    if not initialized then button:Refresh() end -- Init already called Refresh
    button.Background:Hide()
    local trim = button:GetNormalTexture()
    trim:SetTexture("Interface\\Buttons\\UI-Quickslot2")
    trim:SetTexCoord(0, 1, 0, 1)
    button:SetItemButtonTexture(button.itemInfo and button.itemInfo.iconFileID)
    PaintFree(button, not button.itemInfo and button.freeEntry)
end

local function LiveItem(address)
    local bag, slot = address.bag, address.slot
    live[bag] = live[bag] or {}
    local b = live[bag][slot]
    local fresh = not b
    if fresh then
        b = CreateFrame("ItemButton", nil, panel, TEMPLATE)
        b:SetSize(SLOT, SLOT)
        for _, script in ipairs({ "OnClick", "OnDragStart", "OnReceiveDrag" }) do
            b:SetScript(script, Guard(b:GetScript(script), script == "OnClick"))
        end
        b.SplitStack = Guard(b.SplitStack)
        b.emptyBackgroundAtlas = "bags-item-slot64"
        local trim = b:GetNormalTexture()
        trim:ClearAllPoints()
        trim:SetPoint("CENTER", b, "CENTER", 0, -1)
        trim:SetSize(64, 64)
        b:Init(Enum.BankType.Character, bag, slot)
        live[bag][slot] = b
    end
    b.freeEntry = address.freeCount and address or nil
    RefreshLive(b, fresh)
    return b
end

local function ReleaseOwner(cell)
    if GameTooltip:IsOwned(cell) then GameTooltip:Hide() end
    if StackSplitFrame and StackSplitFrame.owner == cell then StackSplitFrame:Hide() end
    if cell:GetScript("OnUpdate") then cell:SetScript("OnUpdate", nil) end
end

local function ClearGrid()
    for _, pool in ipairs({ headers, labels, rules }) do
        for i = 1, pool.used or 0 do pool[i]:Hide() end
        pool.used = 0
    end
    for i, cell in ipairs(visible) do
        ReleaseOwner(cell)
        cell.snapshotItem, cell.inView = nil, false
        cell:SetMouseClickEnabled(false)
        cell:SetMouseMotionEnabled(false)
        cell:Hide()
        visible[i] = nil
    end
end

-- Clipping is visual. Also disarm controls until the slide has settled,
-- including a live slot that was under the pointer when the drawer closed.
local function SetInput(ready)
    panel:EnableMouse(ready)
    for i = 1, headers.used or 0 do headers[i]:EnableMouse(ready) end
    panel:EnableMouseWheel(ready)
    for _, control in ipairs(panel.controls) do control:EnableMouse(ready and control:IsShown()) end
    panel.scroll:EnableMouseWheel(ready and panel.scroll:IsShown())
    for _, cell in ipairs(visible) do
        if not ready then ReleaseOwner(cell) end
        cell.inView = ready and not cell.snapshot
        cell:SetMouseClickEnabled(cell.inView or (ready and cell.snapshotItem ~= nil))
        cell:SetMouseMotionEnabled(ready and (not cell.snapshot or cell.snapshotItem ~= nil))
    end
end

-- Keep the backpack's packing, but scroll by complete rows so a partially
-- clipped live button never accepts a click outside the visible grid.
local gridWidth = drawerWidth - 2 * INSET
local function StorageRows(data)
    local rows, at = {}, {}
    local function band(y, height)
        if not at[y] then
            at[y] = { y = y, height = height }
            rows[#rows + 1] = at[y]
        end
        return at[y]
    end
    local function run(line, places, y)
        for i, category in ipairs(line.entries) do
            local place = places[i]
            for n, entry in ipairs(category.items) do
                local col = (n - 1) % place.cols
                local r = math.floor((n - 1) / place.cols)
                local label = r == 0 and line.labelHeight or 0
                local offset = y + place.y + line.labelHeight + r * STEP - label
                local strip = band(offset, label + SLOT)
                entry.x = place.x + col * STEP
                if col == 0 and label > 0 then entry.label = category.name end
                strip[#strip + 1] = entry
            end
        end
    end
    local function heading(line, _, y)
        if line.group then band(y, line.height).heading = line
        else band(y, line.height).divider = true end
    end
    if not data then return rows end
    local sections, free = Window.StorageSections(data)
    Window.LayoutSections(sections, gridWidth, run, heading)
    table.sort(rows, function(a, b) return a.y < b.y end)
    return rows, free
end

local function Decoration(pool, x, y)
    pool.used = pool.used + 1
    local part = pool[pool.used]
    if not part then
        if pool == headers then
            part = Window.MakeHeader(panel)
            part:SetWidth(gridWidth)
        elseif pool == rules then
            part = panel.inset:CreateTexture(nil, "ARTWORK")
            part:SetAtlas("options_horizontaldivider")
            part:SetSize(gridWidth, 1)
        else
            part = panel.inset:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            part:SetWordWrap(false)
            part:SetJustifyH("LEFT")
        end
        pool[pool.used] = part
    end
    if pool ~= labels then part:SetWidth(gridWidth) end
    part:ClearAllPoints()
    part:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -y)
    part:Show()
    return part
end

local function DrawStrip(strip, left, y, isLive)
    local line = strip.heading
    if line then
        local header = Decoration(headers, left, y)
        header.group = line.group
        Window.UpdateHeader(header, line)
    elseif strip.divider then
        Decoration(rules, left, y)
    else
        for _, entry in ipairs(strip) do
            local x = left + entry.x
            if entry.label then
                local label = Decoration(labels, x, y)
                label:SetWidth(gridWidth - entry.x)
                label:SetText(entry.label)
            end
            local cell
            if isLive then
                cell = LiveItem(entry)
            else
                cell = CachedItem(#visible + 1, entry.saved)
                PaintFree(cell, entry)
            end
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -(y + strip.height - SLOT))
            cell:Show()
            visible[#visible + 1] = cell
        end
    end
end

-- Forever stores equipped bank bags in a separate container. Index 1
-- represents the built-in bank, so the first equippable bag is index 2.
local function BankBagAction(button, click)
    if mode ~= "bank" or target or amount ~= 1 or not button:IsVisible()
        or not Inventory.live or not Inventory:CanUseBank() then return end
    local kind = Enum.BankType.Character
    local owned = C_Bank.FetchNumPurchasedBankTabs(kind)
    if owned ~= Inventory.live.purchased then return end
    if button.slot <= owned then
        C_Container.PickupContainerItem(Enum.BagIndex.Characterbanktab, button.slot)
    elseif host:Get("bankPurchase") and click == "LeftButton" and button.slot == owned + 1 and not CursorHasItem()
        and C_Bank.FetchNextPurchasableBankTabData(kind) then
        GameTooltip:Hide()
        Inventory:ShowBankPurchase()
    end
end

local function BankBagTip(button)
    if not Inventory:CanUseBank() or not Inventory.live then return end
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    if button.slot <= Inventory.live.purchased then
        if not GameTooltip:SetBagItem(Enum.BagIndex.Characterbanktab, button.slot) then
            GameTooltip:SetText("Empty bank bag slot")
        end
        GameTooltip:AddLine("Drag a bag here to equip it.", 1, 1, 1)
    elseif button.slot == Inventory.live.purchased + 1 then
        GameTooltip:SetText("Buy bank bag slot")
        if host:Get("bankPurchase") then
            GameTooltip:AddLine("Click to open the bank. Use Blizzard’s purchase button to buy the slot.", 1, 1, 1, true)
        end
        local offer = C_Bank.FetchNextPurchasableBankTabData(Enum.BankType.Character)
        if offer and offer.tabCost then GameTooltip:AddLine(Inventory.Coins(offer.tabCost), 1, 1, 1) end
    else
        GameTooltip:SetText("Buy the previous slot first.")
    end
    GameTooltip:Show()
end

local function BankBags(liveData)
    local bag = Enum.BagIndex.Characterbanktab
    local last = liveData and bag and C_Bank.FetchMaxNumBankTabs and C_Bank.FetchMaxNumBankTabs(Enum.BankType.Character) or 0
    for slot, button in pairs(panel.bankBags) do
        if slot > last then button:Hide() end
    end
    if last < 2 then return end
    local size = math.min(SLOT, math.floor((gridWidth + GAP) / (last - 1)) - GAP)
    for slot = 2, last do
        local button = panel.bankBags[slot]
        if not button then
            button = CreateFrame("ItemButton", nil, panel)
            panel.bankBags[slot] = button
            panel.controls[#panel.controls + 1] = button
            button.slot = slot
            -- Use the art from Forever's BankItemButtonBagTemplate without
            -- inheriting its native BankPanel-specific interaction scripts.
            button.emptyBackgroundAtlas = "bank-frame-bag-slot-bg"
            button:GetNormalTexture():SetAtlas("bank-frame-bag-slotframe", false, nil, true)
            button.bankLock = button:CreateTexture(nil, "ARTWORK", nil, 1)
            button.bankLock:SetAllPoints(button)
            button.bankLock:SetAtlas("bankslot-icon-lock")
            button:RegisterForDrag("LeftButton")
            button:SetScript("OnClick", BankBagAction)
            button:SetScript("OnReceiveDrag", function(self) BankBagAction(self) end)
            button:SetScript("OnDragStart", function(self) BankBagAction(self) end)
            button:SetScript("OnEnter", BankBagTip)
            button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        button:SetSize(size, size)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", panel, "TOPLEFT", INSET + (slot - 2) * (size + GAP), -33)
        local owned = slot <= liveData.purchased
        local info = owned and C_Container.GetContainerItemInfo(bag, slot)
        local icon = owned and (info and info.iconFileID or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag") or nil
        local capacity = owned and C_Container.GetContainerNumSlots(liveData.data.containers[slot].id)
        Window.PaintSlot(button, icon, info and info.quality or nil, info and info.hyperlink or nil,
            capacity and capacity > 0 and capacity or nil, nil, (info and info.isLocked) or false)
        button.bankLock:SetShown(not owned)
        button:Show()
    end
    return true
end

local function Insets()
    local top, footer
    if mode == "guild" then
        top, footer = BANK_TOP, host:Get("guildMoney") or host:Get("showTimestamps")
    elseif mode == "alt" then
        top, footer = ALT_TOP, host:Get("altMoney") or host:Get("showTimestamps")
    elseif Inventory:ReplacingBank() then
        top = host:Get("bankBagSlots") and LIVE_TOP or host:Get("bankHints") and BANK_TOP or PLAIN_TOP
    else
        top, footer = PLAIN_TOP, host:Get("showTimestamps")
    end
    return top, footer and FOOTER or BANK_BOTTOM
end

local function Grid(data, isLive, missing)
    ClearGrid()
    local items = data and data.items or {}
    local height = panel:GetHeight()
    local top, bottom = Insets()
    if not panel.money:IsShown() and not panel.seen:IsShown() then bottom = BANK_BOTTOM end
    local space = height - top - bottom
    local rows, free = StorageRows(data)
    panel.status:SetText(Window.Title(free, panel.titleName))
    local last = rows[#rows]
    local extent = last and last.y + last.height or 0
    local stops = { 0 }
    for _, strip in ipairs(rows) do
        if extent - stops[#stops] <= space + .001 then break end
        if strip.y > 0 and not strip.divider then stops[#stops + 1] = strip.y end
    end
    local limit = #stops - 1
    if panel.wasLive ~= isLive then row = 0 end
    panel.wasLive = isLive
    row = math.max(0, math.min(row, limit))
    local left = limit > 0 and INSET - 4 or INSET
    panel.inset:ClearAllPoints()
    panel.inset:SetPoint("TOPLEFT", panel, "TOPLEFT", left - 5, 6 - top)
    panel.inset:SetSize(gridWidth + 10, space + 12)
    panel.empty:SetText(not data and missing or (#items == 0 and "No items recorded on this visit."
        or "All items are hidden. Middle-click the backpack portrait to show them."))
    panel.empty:SetShown(#rows == 0)
    for _, strip in ipairs(rows) do
        local y = strip.y - stops[row + 1]
        if y + strip.height > space + .001 then break end
        if y >= 0 then DrawStrip(strip, left, top + y, isLive) end
    end

    local bar = panel.scroll
    bar.limit = limit
    bar:SetShown(limit > 0)
    if limit > 0 then
        bar:ClearAllPoints()
        bar:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -8, -top)
        bar:SetHeight(space)
        bar.thumb:SetSize(6, math.max(14, math.floor(space * space / extent)))
        -- Both calls can synchronously fire OnValueChanged.
        bar.syncing = true
        bar:SetMinMaxValues(0, limit)
        bar:SetValue(row)
        bar.syncing = nil
    end
    SetInput(amount == 1 and not target)
end

local function Saved(record, key)
    local data = record and record[key]
    if type(data) == "table" and type(data.total) == "number" and type(data.items) == "table" then return data end
end

local function Header(name, usable)
    panel.titleName = name
    panel.access:SetText(usable and "Live" or "Read only")
    if usable then panel.access:SetTextColor(.55, 1, .55) else panel.access:SetTextColor(.77, .77, .77) end
    panel.access:SetShown(host:Get("accessLabel"))
    panel.status:SetWidth(gridWidth - (host:Get("accessLabel") and 81 or 0))
end

-- One shared line below the grid. Use the selected tab's item time even
-- when the balance was updated independently.
local function Footer(when, showBalance, copper)
    local money, seen = panel.money, panel.seen
    money:SetShown(not not showBalance)
    money:SetText(showBalance and (copper and Inventory.Coins(copper) or "Balance unknown") or "")
    local width = showBalance and math.ceil(money:GetUnboundedStringWidth()) + 4 or 0
    money:SetWidth(math.max(1, math.min(gridWidth, width)))
    local available = math.max(1, gridWidth - width - 8)
    seen:SetWidth(available)
    local stamp = when and host:Get("showTimestamps") and Stamp(when)
    seen:SetShown(not not stamp)
    seen:SetText(stamp and ("Last seen " .. stamp) or "")
    if stamp and seen:GetUnboundedStringWidth() > available then seen:SetText(stamp) end
end

function Drawer:HasBankTemplate()
    return C_XMLUtil and C_XMLUtil.GetTemplateInfo and C_XMLUtil.GetTemplateInfo(TEMPLATE)
end

local function ShowBank()
    local liveData = Inventory:CanUseBank() and Inventory.live
    local record = Inventory:Character()
    local data = liveData and liveData.data or Saved(record, "bank")
    local isLive = not not (liveData and Drawer:HasBankTemplate())
    Header(record and record.label or "Character bank", isLive)
    Footer(not isLive and data and data.seen)
    panel.detail:SetShown(isLive and not panel.hasBankBags and host:Get("bankHints"))
    panel.detail:SetWidth(gridWidth)
    panel.detail:SetText("Right-click to withdraw. Drag to move.")
    Grid(data, isLive, BankFrame and BankFrame:IsShown()
        and "Open the game's character bank to record your items."
        or "Visit a banker on this character to record your bank.")
end

local function ShowAlt(alt)
    Header(alt and alt.label or "No bank alt selected")
    if not alt then
        Footer()
        Grid(nil, nil, "On your alt, click Use this character in BazBags settings, or choose it from the Bank alt list.")
        return
    end
    local data, bags = Saved(alt, source), source == "bags"
    PanelTemplates_SelectTab(bags and panel.bags or panel.bank)
    PanelTemplates_DeselectTab(bags and panel.bank or panel.bags)
    Footer(data and data.seen, host:Get("altMoney"), alt.copper)
    Grid(data, nil, bags and "Log into this alt to record their bags." or "Visit a banker as this alt to record their bank.")
end

local function GuildData(direction)
    local tabs = Inventory:GuildTabs() or {}
    local order, current = {}, 1
    for index in pairs(tabs) do order[#order + 1] = index end
    table.sort(order)
    if #order == 0 then return nil, 0 end
    for i, index in ipairs(order) do if index == guildIndex then current = i end end
    guildIndex = order[(current - 1 + (direction or 0)) % #order + 1]
    return tabs[guildIndex], #order
end

local function ShowGuild()
    local data, count = GuildData()
    Header(Inventory:GuildName() or "Guild Bank", false)
    local guild = Inventory:GuildBank()
    Footer(data and data.seen or (guild and guild.moneySeen), host:Get("guildMoney"), guild and guild.copper)
    panel.guildCycle:SetShown(count > 1)
    panel.detail:Show()
    panel.detail:SetWidth(gridWidth - (count > 1 and 88 or 0))
    panel.detail:SetText(data and data.label or "Guild Bank")
    Grid(data, false, "Visit your guild bank and open a tab to record its contents.")
end

function Drawer:UpdateGuild()
    if mode == "guild" then self:Place(true) end
end

function Drawer:Render()
    if not mode then return end
    panel.hasBankBags = BankBags(mode == "bank" and host:Get("bankBagSlots") and Inventory:ReplacingBank() and Inventory:CanUseBank() and Inventory.live)
    panel.detail:Hide()
    local alt = mode == "alt" and Inventory:Alt()
    for _, child in ipairs(panel.altWidgets) do child:SetShown(not not alt) end
    panel.guildCycle:Hide()
    if mode == "guild" then ShowGuild() elseif mode == "alt" then ShowAlt(alt) else ShowBank() end
end

function Drawer:UpdateBank(visualOnly)
    if mode ~= "bank" then return end
    if visualOnly and Inventory.live and Inventory:CanUseBank() and visible[1] and not visible[1].snapshot then
        -- Search, cooldown and lock updates leave the slot layout intact.
        for _, cell in ipairs(visible) do RefreshLive(cell) end
    else
        self:Place(true)
    end
end

local function ScrollTo(value)
    local bar = panel.scroll
    if bar.syncing or not mode or target or amount < 1 or not bar:IsVisible() then return end
    local nextRow = math.max(0, math.min(bar.limit, math.floor(value + .5)))
    if row == nextRow then return end
    row = nextRow
    Drawer:Render()
end

local function Wheel(_, delta)
    if delta ~= 0 then ScrollTo(row + (delta > 0 and -1 or 1)) end
end

-- A full MinimalScrollBar needs two steppers plus a track. A native
-- vertical slider also works when the bag fits just one complete row.
local function ScrollBar()
    local bar = CreateFrame("Slider", nil, panel)
    bar:Hide()
    bar:SetOrientation("VERTICAL")
    bar:SetSize(9, SLOT)
    bar:SetValueStep(1)
    bar:SetObeyStepOnDrag(true)
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetColorTexture(.31, .25, .18, .7)
    track:SetWidth(3)
    track:SetPoint("TOP", bar, "TOP")
    track:SetPoint("BOTTOM", bar, "BOTTOM")
    bar.thumb = bar:CreateTexture(nil, "ARTWORK")
    bar.thumb:SetColorTexture(.77, .60, .35, 1)
    bar.thumb:SetSize(6, 14)
    bar:SetThumbTexture(bar.thumb)
    bar:SetScript("OnValueChanged", function(_, value) ScrollTo(value) end)
    bar:SetScript("OnMouseWheel", Wheel)
    return bar
end
local function ViewTab(key, text)
    local b = CreateFrame("Button", nil, panel, "PanelTopTabButtonTemplate")
    b:SetText(text)
    b:SetScript("OnClick", function()
        if mode ~= "alt" or source == key then return end
        source, row = key, 0
        Drawer:Place(true)
    end)
    return b
end

local function Label(font, point, x, y, width, align)
    local label = panel:CreateFontString(nil, "OVERLAY", font)
    label:SetPoint(point, panel, point, x, y)
    label:SetWidth(width)
    label:SetJustifyH(align or "CENTER")
    label:SetWordWrap(false)
    return label
end

-- Forever's metal atlas includes transparent margins. Let the clip
-- trim those margins so the visible rim follows the drawer bounds.
local function DrawerBorder()
    panel.layoutTextureLayer = "BORDER"
    NineSliceUtil.ApplyLayoutByName(panel, "ButtonFrameTemplateNoPortrait")
    local function Corner(piece, point, x, y)
        piece:ClearAllPoints()
        piece:SetPoint(point, panel, point, x, y)
    end
    Corner(panel.TopLeftCorner, "TOPLEFT", -12, 12)
    Corner(panel.TopRightCorner, "TOPRIGHT", 12, 12)
    Corner(panel.BottomLeftCorner, "BOTTOMLEFT", -12, -7)
    Corner(panel.BottomRightCorner, "BOTTOMRIGHT", 12, -7)
end

local function Build()
    clip = CreateFrame("Frame", nil, window)
    clip:Hide()
    clip:SetClipsChildren(true)
    clip:SetFrameLevel(math.max(0, window:GetFrameLevel() - 2))
    clip.seam = clip:CreateTexture(nil, "BACKGROUND", nil, -8)
    clip.seam:SetColorTexture(.07, .07, .08, 1)
    panel = CreateFrame("Frame", "BazBagsBankDrawer", clip)
    panel:Hide()
    panel:SetWidth(drawerWidth)
    panel:SetScript("OnMouseWheel", Wheel)
    panel.bg = panel:CreateTexture(nil, "BACKGROUND", nil, -8)
    panel.bg:SetColorTexture(.07, .07, .08, 1)
    panel.bg:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -5)
    panel.bg:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -4, 4)
    panel.bg:SetAlpha(tonumber(host:Get("bgOpacity")) or 1)
    DrawerBorder()
    panel.inset = CreateFrame("Frame", nil, panel, "InsetFrameTemplate")
    panel.status = Label("GameFontNormal", "TOPLEFT", INSET, -TITLE_Y, gridWidth - 81, "LEFT")
    panel.access = Label("GameFontHighlightSmall", "TOPRIGHT", -INSET, -TITLE_Y - 1, 75, "RIGHT")
    panel.detail = Label("GameFontHighlightSmall", "TOPLEFT", INSET, -DETAIL_Y, gridWidth, "LEFT")
    panel.detail:SetTextColor(.76, .76, .76)
    panel.minTabWidth, panel.maxTabWidth = 95, 95
    panel.bags, panel.bank = ViewTab("bags", "Bags"), ViewTab("bank", "Bank")
    panel.bags:SetPoint("BOTTOMLEFT", panel.inset, "TOPLEFT", 8, 0)
    panel.bank:SetPoint("BOTTOMLEFT", panel.bags, "BOTTOMRIGHT", 4, 0)
    panel.altWidgets = { panel.bags, panel.bank }
    panel.empty = Label("GameFontHighlight", "CENTER", 0, 0, drawerWidth - 56)
    panel.empty:SetWordWrap(true)
    panel.empty:ClearAllPoints()
    panel.empty:SetPoint("CENTER", panel.inset, "CENTER")
    panel.scroll = ScrollBar()
    panel.bankBags = {}
    panel.money = Label("GameFontHighlight", "BOTTOMRIGHT", -INSET, 10, gridWidth, "RIGHT")
    panel.seen = Label("GameFontDisableSmall", "BOTTOMLEFT", INSET, 12, gridWidth, "LEFT")
    panel.guildCycle = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    panel.guildCycle:SetSize(82, 20)
    panel.guildCycle:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -INSET, -30)
    panel.guildCycle:SetText("Next tab")
    panel.guildCycle:SetScript("OnClick", function()
        GuildData(1)
        row = 0
        Drawer:Place(true)
    end)
    panel.controls = { panel.bags, panel.bank, panel.scroll, panel.guildCycle }
end

-- One moving edge. The face rides inside its clip like WoW FM's Studio
-- panel. The real tab frames remain siblings of the clip, so a tab is
-- never cut off, cloned, or left floating after a reversal.
local SLIDE = .20
local driver, started, from = CreateFrame("Frame"), nil, 0
driver:Hide()

-- Only the active pull travels. Keep the other below the sliding panel
-- and suppress it once covered, even with a translucent drawer background.
local function PositionTab(tab, distance)
    local covered = distance > 0 and tab ~= movingTab
    if tab.covered ~= covered then
        tab.covered = covered
        if covered and GameTooltip:IsOwned(tab) then GameTooltip:Hide() end
        tab:EnableMouse(not covered)
        tab:SetFrameLevel(covered and clip:GetFrameLevel() or window:GetFrameLevel() + 5)
    end
    local hidden = covered and (distance >= tabWidth or amount == 1)
    if tab.occluded ~= hidden then
        tab.occluded = hidden
        tab:SetAlpha(hidden and 0 or 1)
    end
    tab:SetSlideOffset(covered and 0 or distance)
end

local function PositionTabs(distance)
    PositionTab(bankTab, distance)
    PositionTab(altTab, distance)
    PositionTab(guildTab, distance)
end

local function Reveal(value)
    amount = value
    if amount == 0 then
        clip:Hide()
        PositionTabs(0)
        if not mode then
            SetInput(false)
            movingTab = nil
            panel:Hide()
            ClearGrid()
        end
        return
    end
    local distance = clip.span * amount
    local extent = distance + clip.overlap
    if clip.vertical then clip:SetHeight(extent) else clip:SetWidth(extent) end
    PositionTabs(clip.travel and distance or 0)
    clip:Show()
end

-- The title strip on the held-bag shell ends 27 units below its top.
-- Keep the drawer inside the visible body. Its contents never size the bag.
-- Measure actual category wrapping. Only spend screen width when it
-- saves vertical space, keeping the same icon size and tab clearance.
local function FitWidth(room, height)
    local top, bottom = Insets()
    local data, reserve = nil, top + bottom
    if mode == "guild" then
        data = GuildData()
    elseif mode == "alt" then
        data = Saved(Inventory:Alt(), source)
    else
        data = Inventory.live and Inventory.live.data or Saved(Inventory:Character(), "bank")
    end
    local best = BASE_WIDTH
    if host:Get("wideDrawers") and data and room >= BASE_WIDTH + STEP then
        local sections = Window.StorageSections(data)
        local smallest = Window.LayoutSections(sections, BASE_WIDTH - 2 * INSET)
        for candidate = BASE_WIDTH + STEP, math.min(room, BASE_WIDTH + 6 * STEP), STEP do
            if smallest <= height - reserve then break end
            local needed = Window.LayoutSections(sections, candidate - 2 * INSET)
            if needed < smallest then best, smallest = candidate, needed end
        end
    end
    if drawerWidth == best then return false end
    drawerWidth, gridWidth = best, best - 2 * INSET
    panel:SetWidth(best)
    panel.status:SetWidth(gridWidth - 81)
    panel.money:SetWidth(gridWidth)
    panel.empty:SetWidth(best - 56)
    row = 0
    return true
end

local BODY_TOP = 27
function Drawer:Place(force)
    if not mode then
        if target == 0 then self:Close(true) end
        return
    end
    local ratio = UIParent:GetEffectiveScale() / window:GetEffectiveScale()
    local w, h = UIParent:GetWidth() * ratio, UIParent:GetHeight() * ratio
    local l = window:GetLeft() or 0
    local r = window:GetRight() or (l + window:GetWidth())
    local t = window:GetTop() or ((window:GetBottom() or 0) + window:GetHeight())
    local top = math.min(h, t - BODY_TOP)
    local bottom = math.max(0, t - window:GetHeight())
    local tall = top - bottom
    if tall <= 0 then self:Close(true); return end
    local left = math.max(0, l - tabWidth - 8)
    local right = math.max(0, w - r - 8)
    if not Inventory:ReplacingBank() and BankFrame and BankFrame:IsShown() and BankFrame:GetRight() then
        local stockRight = BankFrame:GetRight() * BankFrame:GetEffectiveScale() / window:GetEffectiveScale()
        if right >= BASE_WIDTH and left - BASE_WIDTH < stockRight then left = 0 end
    end
    local room = left >= BASE_WIDTH - EDGE and left or right
    if not dragging and (force or panel.room ~= room or panel.bodyHeight ~= tall) then
        panel.room = room
        if FitWidth(room + EDGE, tall) then force = true end
    end
    -- Shrink only when needed for a complete row, header and footer, or
    -- limited screen space. A very wide bag may only have room above it.
    local head, foot = Insets()
    local reserve = head + foot
    local minimum = SLOT + Window.LABEL_HEIGHT + Window.HEADER_HEIGHT + 2 + reserve
    local side = math.max(left, right) / (drawerWidth - EDGE)
    clip.vertical = side < .65 and h - t >= tall + 8
    local horizontal = clip.vertical and (w - 8) / drawerWidth or side
    local scale = math.min(1, tall / minimum, math.max(.1, horizontal))
    local height = tall / scale
    local width = drawerWidth * scale
    local point, relative, face, x, y
    clip.travel, clip.overlap = false, OVERLAP * scale
    clip.seam:ClearAllPoints()
    if clip.vertical then
        point, relative, face = "BOTTOM", "TOP", "TOP"
        clip.span = tall - EDGE * scale
        local center = (l + r) / 2
        x = math.max(width / 2 + 4, math.min(w - width / 2 - 4, center)) - center
        y = -clip.overlap
        clip.seam:SetPoint(point, clip, point)
        clip.seam:SetSize(width - 8 * scale, EDGE * scale)
        clip:SetWidth(width)
    else
        local useLeft = left >= (drawerWidth - EDGE) * scale or left >= right
        point, relative = useLeft and "TOPRIGHT" or "TOPLEFT", useLeft and "TOPLEFT" or "TOPRIGHT"
        face = relative
        clip.travel = useLeft
        clip.span = width - EDGE * scale
        x = useLeft and clip.overlap or -clip.overlap
        y = top - t
        clip.seam:SetPoint(point, clip, point, 0, -5 * scale)
        clip.seam:SetSize(EDGE * scale, tall - 9 * scale)
        clip:SetHeight(tall)
    end
    local reflow = force or panel.bodyHeight ~= tall or panel.bodyScale ~= scale
    panel.bodyHeight, panel.bodyScale, panel.relative = tall, scale, relative
    clip:ClearAllPoints()
    clip:SetPoint(point, window, relative, x, y)
    panel:ClearAllPoints()
    panel:SetScale(scale)
    panel:SetHeight(height)
    panel:SetPoint(face, clip, face)
    if reflow then
        self:Render()
    end
    Reveal(amount)
end

local function Finish(value)
    target = nil
    if not dragging then driver:Hide() end
    Reveal(value)
    if value == 1 then SetInput(true) end
end

local function Slide(value, instant)
    -- Cancel first, even if the opposite click arrived before tick one.
    target = nil
    if not dragging then driver:Hide() end
    if instant or not host:Get("animateDrawers") or value == amount or not window:IsVisible()
        or InCombatLockdown() then
        Finish(value)
        return
    end
    SetInput(false)
    from, target, started = amount, value, GetTime()
    driver:Show()
end

driver:SetScript("OnUpdate", function()
    if dragging and mode then Drawer:Place() end
    if not target then return end
    local elapsed = (GetTime() - started) / SLIDE
    if elapsed >= 1 or InCombatLockdown() then
        Finish(target)
    else
        Reveal(from + (target - from) * (1 - (1 - elapsed)^3))
    end
end)

-- The Great Vault's unlock is a sprite-sheet effect, not a persistent
-- icon. Use Blizzard's matching static vault art when idle, play the
-- original 77-frame effect once, then return to the stable icon.
local function VaultAtlas(name)
    local query = C_Texture and C_Texture.GetAtlasInfo
    if not query then return end
    local info = query(name)
    if not info then
        name = name:lower() .. "-c60"
        info = query(name)
    end
    if info and info.width and info.height and info.width > 0 and info.height > 0 then
        return name, info
    end
end

local function BuildVaultArt(tab)
    local effect, info = VaultAtlas("greatVault-anim-unlocked-FX")
    if not effect then return end
    local file = info.file or info.filename or info.fileID
    local l, r, t, b = info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord
    if not (file and l and r and t and b) or r <= l or b <= t then return end

    -- A single sprite-sheet texture, used for both the resting and moving
    -- icon. No second texture or native animation resetting the UVs.
    local size = tab.pullArt:GetWidth()
    local texture = tab:CreateTexture(nil, "ARTWORK", nil, 1)
    texture:SetTexture(file)
    local frameW, frameH = info.width / 9, info.height / 9
    local scale = size * 1.45 / math.max(frameW, frameH)
    texture:SetSize(frameW * scale, frameH * scale)
    texture:SetPoint("CENTER", tab.Icon, "CENTER", 0, -2)
    local du, dv = (r - l) / 9, (b - t) / 9
    local state = { texture = texture, frame = -1, open = false }
    tab.vaultArt = state
    tab.pullArt:Hide()

    local driver = CreateFrame("Frame", nil, tab)
    driver:Hide()
    state.driver = driver
    local function Frame(index)
        if state.frame == index then return end
        state.frame = index
        local x, y = index % 9, math.floor(index / 9)
        texture:SetTexCoord(l + x * du, l + (x + 1) * du,
            t + y * dv, t + (y + 1) * dv)
    end
    function state:SetOpen(open)
        if self.open == open then return end
        self.open = open
        driver:Hide()
        if open and tab:IsVisible() and host:Get("animateDrawers") then
            self.started = GetTime()
            Frame(0)
            driver:Show()
        else
            Frame(open and 76 or 0)
        end
    end
    driver:SetScript("OnUpdate", function()
        local progress = math.max(0, (GetTime() - state.started) / 2.57)
        Frame(math.min(76, math.floor(progress * 77)))
        if progress >= 1 then driver:Hide() end
    end)
    tab:HookScript("OnHide", function()
        driver:Hide()
        Frame(state.open and 76 or 0)
    end)
    Frame(0)
end

-- The housing mode switch is a translucent one-shot effect. Keep the
-- Bank Alt goblin visible and play only the effect over the approved center.
local function BuildAltEffect(tab)
    local atlas, info = VaultAtlas("decor-ability-mode-fx-flipbook")
    if not atlas then return end
    local file = info.file or info.filename or info.fileID
    local l, r, t, b = info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord
    if not (file and l and r and t and b) or r <= l or b <= t then return end
    local texture = tab:CreateTexture(nil, "ARTWORK", nil, 5)
    texture:SetTexture(file)
    texture:SetBlendMode("ADD")
    local size = tab.pullArt:GetWidth() * 1.15
    local w, h = info.width / 6, info.height / 6
    local scale = size / math.max(w, h)
    texture:SetSize(w * scale, h * scale)
    texture:SetPoint("CENTER", tab.Icon, "CENTER", 0, -2)
    texture:Hide()
    local du, dv = (r-l)/6, (b-t)/6
    local driver = CreateFrame("Frame", nil, tab)
    driver:Hide()
    local state = { texture = texture, driver = driver, open = false, frame = -1 }
    tab.altEffect = state
    local function Frame(index)
        if state.frame == index then return end
        state.frame = index
        local x, y = index % 6, math.floor(index / 6)
        texture:SetTexCoord(l+x*du, l+(x+1)*du, t+y*dv, t+(y+1)*dv)
    end
    local function Stop()
        driver:Hide()
        texture:Hide()
    end
    function state:SetOpen(open)
        if self.open == open then return end
        self.open = open
        Stop()
        if open and tab:IsVisible() and host:Get("animateDrawers") then
            self.started = GetTime()
            Frame(0)
            texture:Show()
            driver:Show()
        end
    end
    driver:SetScript("OnUpdate", function()
        local elapsed = math.max(0, GetTime()-state.started)
        if elapsed >= 1 then Stop(); return end
        Frame(math.min(35, math.floor(elapsed*36)))
    end)
    tab:HookScript("OnHide", Stop)
end

-- Closed tabs should look available but inactive. Preserve guild heraldry colors.
local function MuteTabArt(tab, selected)
    local function Apply(region)
        if not region then return end
        region:SetDesaturated(not selected)
        region:SetAlpha(selected and 1 or .60)
    end
    Apply(tab.pullArt)
    for _, piece in ipairs(tab.face or {}) do Apply(piece) end
    -- Guild colors are vertex tints applied after desaturation. Replace
    -- those tints with luminance while closed, and restore the real RGB
    -- values when selected.
    local function GuildLayer(region, color)
        if not region then return end
        Apply(region)
        if color then
            local r, g, b = color:GetRGB()
            if not selected then
                local gray = .2126*r + .7152*g + .0722*b
                r, g, b = gray, gray, gray
            end
            region:SetVertexColor(r, g, b)
        end
    end
    local colors = tab.guildColors
    GuildLayer(tab.guildBackground, colors and colors.backgroundColor)
    GuildLayer(tab.guildBorder, colors and colors.borderColor)
    GuildLayer(tab.guildEmblem, colors and colors.emblemColor)
end

local function SelectTabs()
    sideTabs:SetSelected(mode)
    MuteTabArt(altTab, mode == "alt")
    MuteTabArt(guildTab, mode == "guild")
    if bankTab.vaultArt then bankTab.vaultArt:SetOpen(mode == "bank") end
    if altTab.altEffect then altTab.altEffect:SetOpen(mode == "alt") end
end

function Drawer:Close(instant)
    if not panel or (not mode and not target) then return end
    mode = nil
    SelectTabs()
    Slide(0, instant)
end

function Drawer:Open(which)
    if not window or not window:IsShown() or not host:Get("enabled") then return end
    if which == "bank" and not host:Get("useBank") then return end
    if which == "alt" and not Inventory:ShowAlt() then return end
    if which == "guild" and not guildTab:IsShown() then return end
    if not panel then Build() end
    if mode ~= which then row, source = 0, "bags" end
    mode = which
    movingTab = which == "bank" and bankTab or which == "guild" and guildTab or altTab
    SelectTabs()
    self:Place(true)
    panel:Show()
    Slide(1)
end

-- Scale the Guild & Communities list banner as one unit. The emblem
-- sits above center to leave room for the pointed bottom of the shield.
local function BuildGuildArt(tab)
    local scale = math.min(1, (tab:GetWidth() - 7) / 52, (tab:GetHeight() - 8) / 51)
    local function BannerLayer(atlas, level)
        local texture = tab:CreateTexture(nil, "ARTWORK", nil, level)
        texture:SetAtlas(atlas)
        texture:SetSize(52 * scale, 51 * scale)
        -- Compensate for the banner atlas's uneven transparent margins.
        texture:SetPoint("CENTER", tab.Icon, "CENTER", -1.5 * scale + 1, -3 * scale)
        return texture
    end
    tab.guildBackground = BannerLayer("communities-guildbanner-background", 0)
    tab.guildBorder = BannerLayer("communities-guildbanner-border", 2)
    local emblem = tab:CreateTexture(nil, "ARTWORK", nil, 1)
    emblem:SetSize(36 * scale, 42 * scale)
    emblem:SetPoint("CENTER", tab.guildBackground, "CENTER", 0, 5.5 * scale)
    tab.guildEmblem = emblem
end

local function UpdateGuildArt()
    local tab = guildTab
    local data = tab:IsShown() and host:Get("guildBanner") and SetLargeGuildTabardTextures and C_GuildInfo
        and C_GuildInfo.GetGuildTabardInfo and C_GuildInfo.GetGuildTabardInfo("player")
    local ready = not not (data and data.emblemFileID and data.emblemStyle ~= nil
        and data.emblemColor and data.backgroundColor and data.borderColor)
    tab.guildColors = ready and data or nil
    if ready then
        if not tab.guildEmblem then BuildGuildArt(tab) end
        SetLargeGuildTabardTextures("player", tab.guildEmblem, tab.guildBackground, tab.guildBorder, data)
    end
    if tab.guildEmblem then
        tab.guildBackground:SetShown(ready)
        tab.guildBorder:SetShown(ready)
        tab.guildEmblem:SetShown(ready)
    end
    tab.pullArt:SetShown(not ready)
    MuteTabArt(tab, mode == "guild")
end

local function Bounds()
    tabWidth = sideTabs:Layout()
    if not mode and not target then PositionTabs(0) end
end

function Drawer:Attach(frame)
    window = frame
    sideTabs = host:AttachWindowSideTabs(frame, {
        { id = "bank", name = "BazBagsBankTab", title = "Bank", icon = ART .. "BankVault.tga", fallback = BANK_ICON },
        { id = "alt", name = "BazBagsBankAltTab", title = "Bank Alt", icon = ART .. "BankAlt.tga", fallback = ALT_ICON, chamfer = true },
        { id = "guild", name = "BazBagsGuildBankTab", title = "Guild Bank", icon = "Interface\\Icons\\INV_Misc_Coin_01" },
    }, function(_, which)
        if mode == which then Drawer:Close() else Drawer:Open(which) end
    end)
    bankTab, altTab, guildTab = sideTabs.buttons.bank, sideTabs.buttons.alt, sideTabs.buttons.guild
    BuildVaultArt(bankTab)
    BuildAltEffect(altTab)
    guildTab:RegisterEvent("GUILDTABARD_UPDATE")
    guildTab:HookScript("OnEvent", function(_, event)
        if event == "GUILDTABARD_UPDATE" then UpdateGuildArt() end
    end)
    guildTab:HookScript("OnShow", UpdateGuildArt)
    tabWidth = bankTab:GetWidth()
    PositionTabs(0)
    frame:HookScript("OnHide", function()
        dragging = false
        driver:Hide()
        Drawer:Close(true)
    end)
    frame:HookScript("OnSizeChanged", function() tabWidth = sideTabs.width; Drawer:Place() end)
    frame:HookScript("OnDragStart", function()
        if target == 0 then Finish(0) end
        if mode and host.CanMoveWindow(host:Get("locked"), frame) then dragging = true; driver:Show() end
    end)
    frame:HookScript("OnDragStop", function()
        dragging = false
        if not target then driver:Hide() end
        Drawer:Place()
    end)
    frame:HookScript("OnShow", function()
        Inventory:ResumeBank()
        if host:Get("autoBank") and Inventory.live and Inventory:CanUseBank() then Drawer:Open("bank") end
    end)
    self:UpdateTabs()
end

function Drawer:UpdateTabs()
    if not window then return end
    local enabled = host:Get("enabled")
    bankTab:SetShown(enabled and host:Get("useBank") and (host:Get("bankSnapshot") or Inventory:CanUseBank()))
    altTab:SetShown(enabled and Inventory:ShowAlt())
    guildTab:SetShown(enabled and host:Get("showGuildBank") and Inventory:GuildName() ~= nil)
    for _, tab in ipairs({bankTab, altTab, guildTab}) do
        tab.HighlightTexture:SetAlpha(host:Get("tabHover") and 1 or 0)
        tab.SelectedTexture:SetAlpha(host:Get("tabSelection") and 1 or 0)
    end
    UpdateGuildArt()
    MuteTabArt(altTab, mode == "alt")
    if movingTab and not movingTab:IsShown() then self:Close(true) end
    Bounds()
    self:Place(true)
    self:Place()
end

local resize = CreateFrame("Frame")
resize:RegisterEvent("UI_SCALE_CHANGED")
resize:RegisterEvent("DISPLAY_SIZE_CHANGED")
resize:SetScript("OnEvent", function() Drawer:Place() end)
local drawerOptions = {
    bankSnapshot = true, bankBagSlots = true, bankPurchase = true, bankHints = true,
    altMoney = true, guildMoney = true, showGuildBank = true, guildBanner = true,
    tabHover = true, tabSelection = true, showTimestamps = true, accessLabel = true,
    wideDrawers = true, groupItems = true, sortItems = true, categoryLabels = true, sectionRules = true,
}
host:OnSettingChanged(function(key)
    if key == "animateDrawers" and target and not host:Get(key) then Finish(target) end
    if key == "titleFree" then Drawer:Render() end
    if key == "pins" or key == "custom" or key == "folded" or key == "showEmpty" or key == "pouchCategory" then
        row = 0
        Drawer:Place(true)
    end
    if drawerOptions[key] or key == "showBankAlt" or key == "bankAlt" or key == "useBank" or key == "enabled" or key == "*" then
        if key == "bankAlt" or key == "*" then source, row = "bags", 0 end
        Drawer:UpdateTabs()
    end
    if key == "scale" or key == "columns" or key == "*" then Drawer:Place() end
    if panel and (key == "bgOpacity" or key == "*") then panel.bg:SetAlpha(tonumber(host:Get("bgOpacity")) or 1) end
end)
