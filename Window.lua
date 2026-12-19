-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazBags: the window
--
-- Built from the game's own pieces so it looks like it shipped with the
-- game: the portrait frame its combined bag uses, the bag search box, the
-- money display, and the real bag slot template. Each slot hangs off a
-- small frame whose ID is its bag, as the slot template expects, and the
-- template's own scripts do the clicking: use, pick up, sell, split, link.
-- The slots are not protected, so the window opens and rearranges in
-- combat like any other.
---------------------------------------------------------------------------
local _, private = ...
local host = BazBags
local C = host.Categories

local Window = {}
host.Window = Window

local SLOT, GAP = 37, 4
Window.SLOT, Window.GAP = SLOT, GAP
local BLOCK_GAP, ROW_GAP = 14, 8
local LABEL_HEIGHT = 18
Window.LABEL_HEIGHT = LABEL_HEIGHT
local HEADER_HEIGHT = 26
Window.HEADER_HEIGHT = HEADER_HEIGHT
local INSET_LEFT, INSET_RIGHT, INSET_TOP = 12, 12, 66
local TEMPLATE = "ContainerFrameItemButtonTemplate"

local frame, content
local Place
local contexts, buttons = {}, {}
local labels, headers, dividers = {}, {}, {}
local refreshPending

-- The bag IDs to show: the backpack and the equipped bags, plus the
-- reagent bag where the game has one.
local function BagIDs()
    local ids = {}
    local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    for bag = 0, last do ids[#ids + 1] = bag end
    return ids
end
Window.BagIDs = BagIDs

local function ContentWidth(cols)
    return cols * (SLOT + GAP) - GAP
end

---------------------------------------------------------------------------
-- Slots
---------------------------------------------------------------------------

local slotType
local function SlotType()
    if not slotType then
        local info = C_XMLUtil and C_XMLUtil.GetTemplateInfo and C_XMLUtil.GetTemplateInfo(TEMPLATE)
        slotType = info and info.type or "Button"
    end
    return slotType
end

local function Context(bag)
    local ctx = contexts[bag]
    if not ctx then
        ctx = CreateFrame("Frame", nil, content)
        ctx:SetID(bag)
        ctx:SetAllPoints(content)
        ctx.IsCombinedBagContainer = function() return true end
        contexts[bag] = ctx
    end
    return ctx
end

local function Button(bag, slot)
    buttons[bag] = buttons[bag] or {}
    local button = buttons[bag][slot]
    if button then return button end
    local ctx = Context(bag)
    button = CreateFrame(SlotType(), ("BazBagsSlot%d_%d"):format(bag + 10, slot), ctx, TEMPLATE)
    if button.Initialize then button:Initialize(ctx, bag, slot) else button:SetID(slot) end
    button:SetSize(SLOT, SLOT)
    -- Shift+right-click opens the category menu; the template's own click
    -- still runs for everything else.
    button:HookScript("PreClick", function(self, mouse)
        if mouse == "RightButton" and IsShiftKeyDown() and host.Menu then host.Menu:Open(self, bag, slot) end
    end)
    buttons[bag][slot] = button
    return button
end

local function Try(button, method, ...)
    local fn = button[method]
    if fn then pcall(fn, button, ...) end
end

-- Set when an item's details were still loading, so the arrow is checked
-- again once the game has them.
local upgradesPending = false

-- The green upgrade arrow, BazLib's shared one.
local function UpdateUpgrade(button, info)
    local Upgrades = private.BazShared and private.BazShared.Upgrades
    if not Upgrades then return end
    local upgrade
    if host:Get("upgradeArrows") and info and info.hyperlink then
        upgrade = Upgrades.Check(info.hyperlink)
        if upgrade == false then upgradesPending = true end
    end
    Upgrades.Mark(button, upgrade)
end

-- A neutral item slot for a spell or equipped durability readout. Match
-- ItemButtonTemplate's masked 64-on-37 trim without giving these visuals
-- any of the bag item's input handlers. The mask is the visible square.
function Window.ToolSlot(owner, size)
    local mask = owner:CreateMaskTexture()
    mask:SetTexture("Interface\\Common\\common-iconmask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    -- Forever's 64px common-iconmask has one transparent texel on each
    -- edge. Crop that padding, keeping the visible frame on the row bounds.
    mask:SetTexCoord(1/64, 63/64, 1/64, 63/64)
    mask:SetSize(size, size)
    mask:SetPoint("TOP", owner, "TOP")
    local icon = owner:CreateTexture(nil, "ARTWORK")
    icon:SetSize(size, size)
    icon:SetPoint("CENTER", mask, "CENTER")
    icon:SetTexCoord(.06, .94, .06, .94)
    icon:AddMaskTexture(mask)
    local trim = owner:CreateTexture(nil, "OVERLAY")
    trim:SetTexture("Interface\\Buttons\\UI-Quickslot2")
    trim:SetSize(size * 64 / SLOT, size * 64 / SLOT)
    trim:SetPoint("CENTER", mask, "CENTER", 0, -size / SLOT)
    trim:AddMaskTexture(mask)
    owner.slotMask, owner.icon, owner.trim = mask, icon, trim
end

-- Also used by the drawer's intrinsic ItemButtons. Keep the artwork
-- separate from container actions, bag IDs and the player's upgrade state.
function Window.PaintSlot(button, texture, quality, link, count, bound, locked)
    if ClearItemButtonOverlay then ClearItemButtonOverlay(button) end
    Try(button, "SetHasItem", texture)
    if button.SetItemButtonTexture then button:SetItemButtonTexture(texture) else SetItemButtonTexture(button, texture) end
    Try(button, "SyncAppearanceWithHasItem")
    SetItemButtonQuality(button, quality, link, false, bound)
    SetItemButtonCount(button, count)
    SetItemButtonDesaturated(button, locked)
end

local function UpdateSlot(button, bag, slot, info, quest)
    local texture = info and info.iconFileID
    local quality = info and info.quality
    Window.PaintSlot(button, texture, quality, info and info.hyperlink, info and info.stackCount,
        info and info.isBound, info and info.isLocked)
    Try(button, "UpdateExtended")
    if not host:Get("questMarks") then quest = nil end
    Try(button, "UpdateQuestItem", quest and quest.isQuestItem, quest and quest.questID, quest and quest.isActive)
    if host:Get("newMarks") then
        Try(button, "UpdateNewItem", quality)
    else
        if button.NewItemTexture then button.NewItemTexture:Hide() end
        if button.BattlepayItemTexture then button.BattlepayItemTexture:Hide() end
    end
    Try(button, "UpdateJunkItem", quality, not host:Get("junkMarks") or (info and info.hasNoValue))
    Try(button, "UpdateItemContextMatching")
    Try(button, "UpdateCooldown", texture)
    Try(button, "SetReadable", info and info.isReadable)
    Try(button, "CheckUpdateTooltip", GameTooltip:GetOwner())
    Try(button, "SetMatchesSearch", not (info and info.isFiltered))
    UpdateUpgrade(button, info)
end

---------------------------------------------------------------------------
-- Labels, section headers and dividers, reused between refreshes
---------------------------------------------------------------------------

local function Pooled(pool, make)
    local index = (pool.used or 0) + 1
    pool.used = index
    local item = pool[index]
    if not item then item = make(); pool[index] = item end
    item:Show()
    return item
end

local function ResetPool(pool)
    for i = 1, #pool do pool[i]:Hide() end
    pool.used = 0
end

local function MakeLabel()
    local label = content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)
    return label
end

local function LabelWidth(text)
    local probe = Window.probe
    if not probe then
        probe = content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        probe:Hide()
        Window.probe = probe
    end
    probe:SetText(text)
    return math.ceil((probe.GetUnboundedStringWidth and probe:GetUnboundedStringWidth()) or probe:GetStringWidth() or 0)
end

local function MakeHeader(parent)
    local header = CreateFrame("Button", nil, parent or content)
    header:SetHeight(HEADER_HEIGHT)
    -- BazLib's collapse icon, the same in every addon.
    header.arrow = private.BazSettings.CreateCollapseIcon(header, 18, false)
    header.arrow:SetPoint("LEFT", 0, 0)
    header.text = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header.text:SetPoint("LEFT", header.arrow, "RIGHT", 6, 0)
    header.count = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    header.count:SetPoint("LEFT", header.text, "RIGHT", 6, 0)
    header:SetScript("OnClick", function(self)
        local folded = {}
        for k, v in pairs(host:Get("folded") or {}) do folded[k] = v end
        folded[self.group.section] = not C.IsFolded(self.group)
        host:Set("folded", folded)
    end)
    return header
end

Window.MakeHeader = MakeHeader

local function MakeDivider()
    local line = content:CreateTexture(nil, "ARTWORK")
    line:SetAtlas("options_horizontaldivider")
    line:SetHeight(1)
    return line
end

---------------------------------------------------------------------------
-- Laying out
---------------------------------------------------------------------------

-- Items in a category: best quality first, then like with like.
local function SortItems(list)
    if not host:Get("sortItems") then return end
    table.sort(list, function(a, b)
        local qa, qb = a.info.quality or 0, b.info.quality or 0
        if qa ~= qb then return qa > qb end
        local ia, ib = a.info.itemID or 0, b.info.itemID or 0
        if ia ~= ib then return ia < ib end
        local ca, cb = a.info.stackCount or 0, b.info.stackCount or 0
        if ca ~= cb then return ca > cb end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
end

-- Every slot, sorted into categories. Returns items[key] and the free
-- slots (the first of them is the one shown).
-- What each kind of profession bag holds, drawn grayed out on its free
-- slot so you can tell it from the free slots that take anything. The
-- game names a bag's kind by a bit in its family; a kind not listed here
-- keeps the game's own look, the bag's icon.
local FAMILY_ICONS = {
    [1] = 132382,    -- quiver: an arrow
    [2] = 132384,    -- ammo pouch: a bullet
    [4] = 134075,    -- soul bag: a soul shard
    [8] = 136247,    -- leatherworking
    [16] = 237171,   -- inscription
    [32] = 134190,   -- herb bag: an herb
    [64] = 136244,   -- enchanting
    [128] = 136243,  -- engineering
    [512] = 134071,  -- gem bag: a gem
    [1024] = 136248, -- mining
}
local function FamilyIcon(family)
    if FAMILY_ICONS[family] then return FAMILY_ICONS[family] end
    for bit, icon in pairs(FAMILY_ICONS) do
        if family % (bit * 2) >= bit then return icon end
    end
end
Window.FamilyIcon = FamilyIcon

-- A bag that only takes one kind of item (an herb pouch, an enchanting
-- bag, a quiver): the game gives it a family other than 0.
local function Family(bag)
    if bag == 0 or not C_Container.GetContainerNumFreeSlots then return 0 end
    local _, family = C_Container.GetContainerNumFreeSlots(bag)
    return family or 0
end
Window.Family = Family

local function Categorize(items, free, pouch, ownCategory, entry)
    local info, quest = entry.info, entry.quest
    local key = C.Classify(info, quest and quest.isQuestItem)
    if key == "empty" then
        table.insert(pouch and pouch.free or free, entry)
    elseif not host:Get("groupItems") and key ~= "hidden" then
        items.all = items.all or {}
        table.insert(items.all, entry)
    elseif pouch and ownCategory and not C.PinFor(info.itemID) then
        table.insert(pouch.items, entry)
    else
        items[key] = items[key] or {}
        table.insert(items[key], entry)
    end
end

-- Every slot, sorted into categories. Returns items[key], the free slots
-- that take anything, and the profession bags: a list of { key, name,
-- bag, items, free }. A profession bag's free slots are its own, never
-- counted with the rest. With "Profession bags get their own category"
-- on, what's in one shows under the bag's name; an item you moved to a
-- category of your own, or hid, still goes where you put it.
function Window:Collect()
    local items, free, pouches = {}, {}, {}
    local ownCategory = host:Get("pouchCategory")
    for _, bag in ipairs(BagIDs()) do
        local count = C_Container.GetContainerNumSlots(bag) or 0
        local pouch
        if count > 0 and Family(bag) ~= 0 then
            pouch = { key = "pouch" .. bag, bag = bag, items = {}, free = {}, icon = FamilyIcon(Family(bag)),
                name = (C_Container.GetBagName and C_Container.GetBagName(bag)) or "Profession bag" }
            pouches[#pouches + 1] = pouch
        end
        for slot = 1, count do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local quest = info and C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(bag, slot)
            Categorize(items, free, pouch, ownCategory, { bag = bag, slot = slot, info = info, quest = quest })
        end
    end
    for _, list in pairs(items) do SortItems(list) end
    for _, pouch in ipairs(pouches) do SortItems(pouch.items) end
    return items, free, pouches
end

local shown = {}

-- Build the visible groups once, including the exact label widths. The
-- sizing pass and the drawing pass walk this same list in the same order.
local function Sections(items, pouches)
    local lines, run, afterSection = {}, {}, false
    local function Divider()
        if host:Get("sectionRules") then lines[#lines + 1] = { height = 6 } end
    end
    local function Flush(noLabels)
        if #run == 0 then return end
        noLabels = noLabels or not host:Get("categoryLabels")
        if afterSection then Divider() end
        local blocks = {}
        for i, entry in ipairs(run) do
            blocks[i] = { count = #entry.items, labelWidth = noLabels and 0 or LabelWidth(entry.name) }
        end
        lines[#lines + 1] = { entries = run, blocks = blocks, labelHeight = noLabels and 0 or LABEL_HEIGHT }
        run, afterSection = {}, false
    end

    if not host:Get("groupItems") then
        local flat = items.all or {}
        if items.hidden and not C.IsFolded({section = "hidden", folded = true}) then
            for _, item in ipairs(items.hidden) do flat[#flat + 1] = item end
        end
        for _, item in ipairs(items.empty or {}) do flat[#flat + 1] = item end
        if #flat > 0 then run[1] = { items = flat } end
        Flush(true)
        return lines
    end
    for _, group in ipairs(C.Groups()) do
        -- Profession bags come just before the free slots: what's in each
        -- (when they get their own category), then one of its free slots
        -- with how many it has.
        if group.category == "empty" then
            for _, pouch in ipairs(pouches) do
                if #pouch.items > 0 then run[#run + 1] = { name = pouch.name, items = pouch.items } end
            end
        end
        if group.category then
            local list = items[group.category]
            if list and #list > 0 then run[#run + 1] = { name = C.Name(group.category), items = list } end
        else
            local entries, total = {}, 0
            for _, key in ipairs(group.categories) do
                local list = items[key]
                if list and #list > 0 then
                    entries[#entries + 1] = { name = C.Name(key), items = list }
                    total = total + #list
                end
            end
            -- Hidden is hidden: not even its header shows until you reveal
            -- it (middle-click the portrait).
            if group.section == "hidden" and C.IsFolded(group) then total = 0 end
            if total > 0 then
                Flush()
                if #lines > 0 then Divider() end
                local isFolded = C.IsFolded(group)
                lines[#lines + 1] = { group = group, total = total, folded = isFolded, height = HEADER_HEIGHT + 2 }
                if not isFolded then
                    for _, entry in ipairs(entries) do run[#run + 1] = entry end
                    Flush(group.noLabels)
                end
                afterSection = true
            end
        end
    end
    Flush()

    return lines
end

-- Use the same rules for saved items without asking the current character
-- about another character's bags. Older records only know total capacity.
function Window.StorageSections(data)
    local buckets, pouches, byBag, empty = {}, {}, {}, {}
    local ownCategory = host:Get("pouchCategory")
    local general
    for _, bag in ipairs(data.containers or {}) do
        local pouch
        if bag.family ~= 0 then
            pouch = { name = bag.name or "Profession bag", items = {} }
            pouches[#pouches + 1], byBag[bag.id] = pouch, pouch
        end
        if bag.free > 0 then
            local slot = { bag = bag.id, slot = bag.first, freeCount = bag.free }
            if pouch then
                slot.icon = FamilyIcon(bag.family)
                empty[#empty + 1] = slot
            elseif general then
                general.freeCount = general.freeCount + bag.free
            else
                general = slot
            end
        end
    end
    if not data.containers and data.total > #data.items then
        general = { freeCount = data.total - #data.items }
    end
    if general then table.insert(empty, 1, general) end
    for i, item in ipairs(data.items) do
        local info = { itemID = item.id, quality = item.quality, stackCount = item.count, hasNoValue = item.hasNoValue }
        Categorize(buckets, nil, byBag[item.bag], ownCategory, {
            bag = item.bag or 0, slot = item.slot or i, info = info, saved = item,
            quest = item.quest and { isQuestItem = true },
        })
    end
    for _, list in pairs(buckets) do SortItems(list) end
    for _, pouch in ipairs(pouches) do SortItems(pouch.items) end
    if host:Get("showEmpty") and #empty > 0 then buckets.empty = empty end
    return Sections(buckets, pouches), general and general.freeCount or 0
end

local function PlaceRun(line, places, y)
    local labelHeight = line.labelHeight
    for i, entry in ipairs(line.entries) do
        local place = places[i]
        if labelHeight > 0 then
            local label = Pooled(labels, MakeLabel)
            label:ClearAllPoints()
            label:SetPoint("TOPLEFT", content, "TOPLEFT", place.x, -(y + place.y))
            label:SetText(entry.name)
        end
        for n, item in ipairs(entry.items) do
            local col = (n - 1) % place.cols
            local row = math.floor((n - 1) / place.cols)
            local button = Button(item.bag, item.slot)
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", content, "TOPLEFT",
                place.x + col * (SLOT + GAP), -(y + place.y + labelHeight + row * (SLOT + GAP)))
            UpdateSlot(button, item.bag, item.slot, item.info, item.quest)
            if item.freeCount then SetItemButtonCount(button, item.freeCount) end
            if item.icon and button.EmptyBagIcon then
                -- Greyed out, the way the game draws an empty slot's bag.
                button.EmptyBagIcon:SetTexture(item.icon)
                button.EmptyBagIcon:SetDesaturation(1)
                if EMPTY_BAG_SLOT_EFFECT_COLOR then
                    button.EmptyBagIcon:SetVertexColor(EMPTY_BAG_SLOT_EFFECT_COLOR:GetRGBA())
                end
                button.EmptyBagIcon:Show()
            end
            button:Show()
            shown[button] = true
        end
    end
end

function Window.UpdateHeader(header, line)
    private.BazSettings.SetCollapseIcon(header.arrow, line.folded)
    header.text:SetText(line.group.label)
    header.count:SetText(line.folded and ("(" .. line.total .. ")") or "")
end

local function PlaceHeading(line, width, y)
    if line.group then
        local header = Pooled(headers, MakeHeader)
        header.group = line.group
        Window.shownSections[line.group.section] = true
        header:ClearAllPoints()
        header:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
        header:SetWidth(width)
        Window.UpdateHeader(header, line)
    else
        local rule = Pooled(dividers, MakeDivider)
        rule:ClearAllPoints()
        rule:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
        rule:SetPoint("TOPRIGHT", content, "TOPLEFT", width, -y)
    end
end

local scratch = { sized = {}, remaining = {} }
local function Layout(lines, width, draw, heading)
    local y = 0
    local opts = { width = width, slot = SLOT, gap = GAP, blockGap = BLOCK_GAP, rowGap = ROW_GAP }
    for _, line in ipairs(lines) do
        if line.blocks then
            opts.labelHeight = line.labelHeight
            local places, height = host.Pack.Layout(line.blocks, opts, not draw and scratch)
            if draw then draw(line, places, y) end
            y = y + height + ROW_GAP
        else
            if heading then heading(line, width, y) end
            y = y + line.height
        end
    end
    return math.max(y - ROW_GAP, SLOT), y
end

Window.LayoutSections = Layout

-- "Backpack - 4 Free", or "Backpack - Full" when there's no room left;
-- just "Backpack" with the count switched off.
function Window.Title(free, name)
    name = name or "Backpack"
    if free == nil or not host:Get("titleFree") then return name end
    if free == 0 then return name .. " - Full" end
    return ("%s - %d Free"):format(name, free)
end

local lastKey, lastMode, lastWidth
local function ChooseWidth(lines, top, pieces, moneyWidth)
    local mode = host:Get("layout")
    local ratio = host.Pack.Aspect[mode]
    if not ratio then
        lastKey, lastMode, lastWidth = nil, nil, nil
        return ContentWidth(tonumber(host:Get("columns")) or 10), math.huge
    end

    -- Use UI units at the backpack's own scale. Only the resting pulls
    -- count against the usable screen width, never an open drawer.
    local scale = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
    local left = frame:GetClampRectInsets() or 0
    local available = math.floor(UIParent:GetWidth() * scale + math.min(0, left) - 8)
    local limit = math.floor(UIParent:GetHeight() * scale - 8)
    local edges = INSET_LEFT + INSET_RIGHT
    local maxCols = math.max(1, math.floor((available - edges + GAP) / (SLOT + GAP)))
    local minCols = math.min(6, maxCols)

    -- Search, cooldowns, locks and stack counts do not change this key.
    -- Cache only the geometry, never the items or a copy of the inventory.
    local key = { mode, maxCols, limit, top, pieces, moneyWidth }
    for _, line in ipairs(lines) do
        key[#key + 1] = line.height or ("run" .. line.labelHeight)
        if line.blocks then
            for _, block in ipairs(line.blocks) do
                key[#key + 1] = block.count .. ":" .. block.labelWidth
                minCols = math.max(minCols, math.min(maxCols, math.ceil((block.labelWidth + GAP) / (SLOT + GAP))))
            end
        end
    end
    key = table.concat(key, "|")
    if key == lastKey then return lastWidth, limit end

    local best, bestScore, current
    for cols = minCols, maxCols do
        local width = ContentWidth(cols)
        local h = top + host.Gear.Measure(width) + Layout(lines, width)
        -- Prefer a complete fit. If none fits, keep scrolling affordable
        -- while staying close to the chosen shape of the visible window.
        local score = math.abs(math.log((width + edges) / math.min(limit, h) / ratio))
        if h > limit then score = score + 10 + (h - limit) / limit end
        if not bestScore or score < bestScore then best, bestScore = width, score end
        if width == lastWidth and mode == lastMode then current = score end
    end
    -- A small gain isn't worth moving every slot under the pointer.
    if current and current <= bestScore + .10 then best = lastWidth end
    lastKey, lastMode, lastWidth = key, mode, best
    return best, limit
end

-- If no candidate fits at the chosen scale, scroll only the inventory.
-- The search, durability strip and money stay fixed, as do the drawers.
local viewport, rail
local function BuildViewport()
    viewport = CreateFrame("ScrollFrame", nil, frame)
    viewport.child = CreateFrame("Frame", nil, viewport)
    viewport:SetScrollChild(viewport.child)
    rail = CreateFrame("Slider", nil, frame)
    rail:SetOrientation("VERTICAL")
    rail:SetWidth(9)
    local track = rail:CreateTexture(nil, "BACKGROUND")
    track:SetColorTexture(.31, .25, .18, .7)
    track:SetWidth(3)
    track:SetPoint("TOP")
    track:SetPoint("BOTTOM")
    rail.thumb = rail:CreateTexture(nil, "ARTWORK")
    rail.thumb:SetColorTexture(.77, .60, .35, 1)
    rail.thumb:SetSize(6, 14)
    rail:SetThumbTexture(rail.thumb)
    rail:SetScript("OnValueChanged", function(_, value) viewport:SetVerticalScroll(value) end)
    local function Wheel(_, delta)
        rail:SetValue(math.max(0, math.min(rail.range, rail:GetValue() - delta * (SLOT + GAP))))
    end
    for _, control in ipairs({ viewport, rail }) do
        control:EnableMouseWheel(true)
        control:SetScript("OnMouseWheel", Wheel)
    end
end

local function FitContent(width, top, view, height, y)
    content:ClearAllPoints()
    if height <= view then
        if viewport and viewport:IsShown() then
            content:SetParent(frame)
            viewport:Hide()
            rail:Hide()
        end
        content:SetPoint("TOPLEFT", INSET_LEFT, -top)
        content:SetPoint("TOPRIGHT", -INSET_RIGHT, -top)
    else
        if not viewport then BuildViewport() end
        if content:GetParent() ~= viewport.child then content:SetParent(viewport.child) end
        content:SetPoint("TOPLEFT")
        content:SetPoint("TOPRIGHT")
        viewport:ClearAllPoints()
        viewport:SetPoint("TOPLEFT", frame, "TOPLEFT", INSET_LEFT, -top)
        viewport:SetSize(width, view)
        viewport.child:SetSize(width, height)
        viewport:Show()
        rail:SetPoint("TOPLEFT", viewport, "TOPRIGHT", 1, 0)
        rail:SetHeight(view)
        rail.thumb:SetHeight(math.max(14, math.floor(view * view / height)))
        rail.range = height - view
        rail:SetMinMaxValues(0, rail.range)
        rail:SetValue(math.min(rail.range, rail:GetValue() or 0))
        viewport:SetVerticalScroll(rail:GetValue())
        rail:Show()
    end
    content:SetHeight(math.max(1, y))
end

function Window:Refresh()
    if not frame then return end
    local items, free, pouches = self:Collect()
    -- Empty: one free slot that takes anything, then one for each
    -- profession bag, each with how many free slots it stands for.
    if host:Get("showEmpty") then
        local empty = {}
        if #free > 0 then
            free[1].freeCount = #free
            empty[#empty + 1] = free[1]
        end
        for _, pouch in ipairs(pouches) do
            if #pouch.free > 0 then
                pouch.free[1].freeCount = #pouch.free
                pouch.free[1].icon = pouch.icon
                empty[#empty + 1] = pouch.free[1]
            end
        end
        if #empty > 0 then items.empty = empty end
    end
    self.free = #free
    self.pouches = pouches
    self.hiddenCount = items.hidden and #items.hidden or 0
    if frame.SetTitle then frame:SetTitle(Window.Title(#free)) end

    local rows = Sections(items, pouches)
    local search = host:Get("showSearch")
    if not search and frame.search:IsShown() then
        frame.search:ClearFocus()
        frame.search:SetText("")
    end
    frame.search:SetShown(search)
    frame.portraitButton:SetShown(host:Get("portraitShortcuts"))
    local hasTool = host.ItemTools:Layout(frame)
    local top = (search or hasTool) and INSET_TOP or 45
    if host.BagSlots then top = top + host.BagSlots:Layout(frame, INSET_LEFT, top - 4) end
    self:UpdateMoney()
    local pieces, moneyWidth = host.Gear:Prepare(frame)
    local width, limit = ChooseWidth(rows, top, pieces, moneyWidth)
    local bottom = host.Gear:Layout(frame, INSET_LEFT, width)
    ResetPool(labels); ResetPool(headers); ResetPool(dividers)
    shown, self.shownSections = {}, {}
    local height, y = Layout(rows, width, PlaceRun, PlaceHeading)
    local view = math.min(height, math.max(SLOT, limit - top - bottom))
    FitContent(width, top, view, height, y)
    for _, list in pairs(buttons) do
        for _, button in pairs(list) do
            if not shown[button] then button:Hide() end
        end
    end
    frame:SetSize(width + INSET_LEFT + INSET_RIGHT, top + view + bottom)
end

-- A dynamic layout also rechecks screen limits after a scale change.
function Window:ApplyLook()
    if not frame then return end
    frame.bg:SetAlpha(tonumber(host:Get("bgOpacity")) or 1)
    local scale = tonumber(host:Get("scale")) or 1
    if math.abs((frame:GetScale() or 1) - scale) > 0.001 then
        frame:SetScale(scale)
        Place()
    end
end

function Window:UpdateMoney()
    if frame and frame.money and MoneyFrame_UpdateMoney then pcall(MoneyFrame_UpdateMoney, frame.money) end
end

---------------------------------------------------------------------------
-- The frame
---------------------------------------------------------------------------

local function SavePosition()
    local point, _, relativePoint, x, y = frame:GetPoint(1)
    host:Set("position", { point = point, relativePoint = relativePoint, x = x, y = y })
end

function Place()
    local pos = host:Get("position")
    frame:ClearAllPoints()
    if pos and pos.point then
        frame:SetPoint(pos.point, UIParent, pos.relativePoint or pos.point, pos.x or 0, pos.y or 0)
    else
        frame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -60, 110)
    end
end

function Window.StyleFrame(frame)
    -- The combined backpack's own border: the small portrait ring, and the
    -- portrait and title placed as the game places them.
    if frame.SetBorder then frame:SetBorder("HeldBagLayout") end
    if frame.SetPortraitTextureSizeAndOffset then frame:SetPortraitTextureSizeAndOffset(36, -4, 1) end
    if frame.SetTitleOffsets then frame:SetTitleOffsets(35) end
    -- A dark disc behind the portrait. The ring's inside edge is a soft
    -- shadow meant to sit over a background, and ours starts below the
    -- ring, so without this the world shows through around the icon.
    local portrait = frame.GetPortrait and frame:GetPortrait()
    if portrait then
        local disc = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
        disc:SetColorTexture(0, 0, 0, 1)
        disc:SetSize(34, 34)
        local round = frame:CreateMaskTexture()
        round:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        round:SetAllPoints(disc)
        disc:AddMaskTexture(round)
        disc:SetPoint("CENTER", portrait, "CENTER")
        frame.portraitDisc = disc
    end
    -- Our own background in place of the game's, whose art is partly
    -- see-through on its own: one dark fill the opacity slider controls,
    -- so 100% is fully solid. The game's border stays on top of it.
    if type(frame.Bg) == "table" then frame.Bg:Hide() end
    frame.bg = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    frame.bg:SetColorTexture(0.07, 0.07, 0.08, 1)
    frame.bg:SetPoint("TOPLEFT", 2, -2)
    frame.bg:SetPoint("BOTTOMRIGHT", -2, 2)
end

function Window:Build()
    if frame then return frame end
    frame = CreateFrame("Frame", "BazBagsFrame", UIParent, "PortraitFrameFlatTemplate")
    frame:Hide()
    frame:SetFrameStrata("MEDIUM")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) if not host:Get("locked") then self:StartMoving() end end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePosition() end)
    Window.StyleFrame(frame)
    if frame.SetPortraitToAsset then frame:SetPortraitToAsset("Interface\\Icons\\INV_Misc_Bag_08") end
    if frame.CloseButton then frame.CloseButton:SetScript("OnClick", function() Window:Hide() end) end
    table.insert(UISpecialFrames, "BazBagsFrame")

    content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", INSET_LEFT, -INSET_TOP)
    content:SetPoint("TOPRIGHT", -INSET_RIGHT, -INSET_TOP)
    content:SetHeight(1)
    frame.content = content

    local search = CreateFrame("EditBox", "BazBagsSearchBox", frame, "BagSearchBoxTemplate")
    search:SetHeight(20)
    frame.search = search

    local money = CreateFrame("Frame", "BazBagsMoneyFrame", frame, "SmallMoneyFrameTemplate")
    money:SetWidth(112)
    if MoneyFrame_SetMaxDisplayWidth then MoneyFrame_SetMaxDisplayWidth(money, 168) end
    if MoneyFrame_SetType then pcall(MoneyFrame_SetType, money, "PLAYER") end
    frame.money = money

    if host.BagSlots then host.BagSlots:AttachPortrait(frame) end

    frame:SetScript("OnShow", function()
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_BACKPACK_OPEN then PlaySound(SOUNDKIT.IG_BACKPACK_OPEN) end
        Window:Refresh()
    end)
    frame:SetScript("OnHide", function()
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_BACKPACK_CLOSE then PlaySound(SOUNDKIT.IG_BACKPACK_CLOSE) end
        if frame.search then frame.search:ClearFocus() end
        -- Hidden goes back out of sight once the bag closes.
        local folded = host:Get("folded")
        if folded and folded.hidden ~= nil then
            local copy = {}
            for k, v in pairs(folded) do copy[k] = v end
            copy.hidden = nil
            host:Set("folded", copy)
        end
    end)
    host.Drawer:Attach(frame)
    Place()
    Window:ApplyLook()
    return frame
end

function Window:Show() self:Build():Show() end
function Window:Hide() if frame then frame:Hide() end end
function Window:IsShown() return frame and frame:IsShown() or false end
function Window:Toggle() if self:IsShown() then self:Hide() else self:Show() end end
function Window:Frame() return frame end

-- Many bag events arrive at once; one refresh on the next frame covers them.
function Window:QueueRefresh()
    if refreshPending or not self:IsShown() then return end
    refreshPending = true
    C_Timer.After(0, function()
        refreshPending = false
        if Window:IsShown() then Window:Refresh() end
    end)
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "BAG_UPDATE", "BAG_UPDATE_DELAYED", "BAG_UPDATE_COOLDOWN", "ITEM_LOCK_CHANGED",
    "INVENTORY_SEARCH_UPDATE", "MERCHANT_SHOW", "MERCHANT_CLOSED", "BAG_NEW_ITEMS_UPDATED", "QUEST_ACCEPTED",
    "UNIT_QUEST_LOG_CHANGED", "PLAYER_MONEY", "GET_ITEM_INFO_RECEIVED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event)
    if event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
        if host.Pack.Aspect[host:Get("layout")] then lastKey = nil; Window:QueueRefresh() end
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        -- Only worth a redraw when an arrow was waiting on it.
        if upgradesPending then upgradesPending = false; Window:QueueRefresh() end
    else Window:QueueRefresh() end
end)

local LOOK = { bgOpacity = true, scale = true, locked = true }
host:OnSettingChanged(function(key)
    Window:ApplyLook()
    if not LOOK[key] or (key == "scale" and host.Pack.Aspect[host:Get("layout")]) then Window:QueueRefresh() end
end)
