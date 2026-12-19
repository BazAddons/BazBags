-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- Bags and the personal bank, as last seen on this account. A snapshot
-- contains display data only. Real bag/slot addresses live for one bank
-- session and are never written to SavedVariables.
---------------------------------------------------------------------------
local host = BazBags
local Inventory = {}
host.Inventory = Inventory
local current, character
local atBank, opening, pending, bagPending

local function Text(value)
    if issecretvalue and issecretvalue(value) then return end
    if type(value) == "string" and value:find("%S") then return value end
end

local function RealmName(value, key)
    local realm = Text(value)
    if not realm or realm == UNKNOWN or realm == UNKNOWNOBJECT or realm == key
        or realm:match("^%d+$") or realm:match("^Realm %d+$") then return end
    if key and key:match("^Player%-") and realm:lower() == key:sub(-8):lower() then return end
    return realm
end

-- Older snapshots used the final eight GUID characters or "Realm 123"
-- when the client hadn't supplied a realm name. Only repair that exact
-- fallback. The table key, selected character and all snapshots stay put.
local function CleanLabel(key, record)
    if type(key) ~= "string" or type(record) ~= "table" then return end
    local label = Text(record.label)
    if not label or label == key then return end
    local name, suffix = label:match("^(.+) %- (.+)$")
    if suffix and not RealmName(suffix, key) then
        label = name
        record.label = label
    end
    return label
end

local function Identify()
    -- In Forever, the second part of a unit name can be a surname.
    -- The player's GUID is stable even when the realm display name is blank.
    local name, surname = (UnitNameUnmodified or UnitName)("player")
    name = Text(name)
    if not name or name == UNKNOWN or name == UNKNOWNOBJECT then return end
    if NameUtil and NameUtil.GetFullNameWithoutRealm then
        name = NameUtil.GetFullNameWithoutRealm(name, Text(surname))
    end
    local guid = Text(UnitGUID and UnitGUID("player"))
    local realm = RealmName(GetRealmName and GetRealmName(), guid)
        or RealmName(GetNormalizedRealmName and GetNormalizedRealmName(), guid)
    local legacy = realm and (name .. "-" .. realm)
    if not realm then
        -- A numeric realm is useful for matching a pre-GUID record only.
        local id = GetNativeRealmID and GetNativeRealmID()
        if not id or id == 0 then id = GetRealmID and GetRealmID() end
        if type(id) == "number" and id > 0 then legacy = name .. "-Realm " .. id end
    end
    local key = guid or current or legacy
    if not key then return end
    if type(BazBagsInventory) ~= "table" then BazBagsInventory = {} end
    local records = BazBagsInventory
    -- A GUID may become available after the first login event. Keep an
    -- earlier name-realm entry and its selection attached to this player.
    local old = current or legacy
    if guid and old and old ~= guid and not records[guid] and type(records[old]) == "table" then
        records[guid], records[old] = records[old], nil
    end
    local previous = current
    current = key
    if type(records[key]) ~= "table" then records[key] = {} end
    character = records[key]
    local oldLabel = character.label
    local clean = CleanLabel(key, character)
    local prefix = name .. " - "
    local label = realm and (prefix .. realm) or name
    if not realm and clean and clean:sub(1, #prefix) == prefix then label = clean end
    local changed = previous ~= key or label ~= oldLabel
    character.label = label
    if guid and old and old ~= guid and host:Get("bankAlt") == old and not records[old] then
        host:Set("bankAlt", guid)
    end
    return changed
end

function Inventory:Character() return character end

function Inventory:Choices()
    local values = {}
    for key, record in pairs(BazBagsInventory or {}) do
        if key ~= current then values[key] = CleanLabel(key, record) end
    end
    values[""] = self:IsBankAlt() and "This is your bank alt"
        or (next(values) and "Choose a character" or "No other characters recorded")
    return values
end

function Inventory:Alt()
    local key = host:Get("bankAlt")
    local alt = key ~= current and BazBagsInventory and BazBagsInventory[key]
    if CleanLabel(key, alt) then return alt end
end

function Inventory:ShowAlt()
    return current ~= nil and host:Get("showBankAlt") and host:Get("bankAlt") ~= current
end

-- The saved label is the client's full character name, including a
-- Forever surname when present. Only the optional " - realm" is ours.
-- A GUID identifies the record but is never a source of address text.
local function MailName(record)
    local label = type(record) == "table" and Text(record.label)
    if not label then return end
    local name, realm = label:match("^(.+) %- (.+)$")
    return name or label, realm
end

function Inventory:MailRecipient()
    if not host:Get("enabled") or not self:ShowAlt() then return end
    local key = host:Get("bankAlt")
    if not Text(key) then return end
    local alt = self:Alt()
    local name, realm = MailName(alt)
    local me, here = MailName(character)
    if not name or not me or not RealmName(name, key) or name:lower() == me:lower() then return end
    -- Allow a recorded first name and optional surname. Reject markup,
    -- placeholder IDs and anything the 77-letter To field might truncate.
    local word = "[%a\128-\255][%a\128-\255']*"
    if #name > 77 or not (name:match("^" .. word .. "$") or name:match("^" .. word .. " " .. word .. "$")) then return end
    -- Do not silently address a local namesake of a foreign character, or
    -- resolve ambiguous old records by dropping the distinguishing realm.
    if realm and realm ~= here then return end
    for other, record in pairs(BazBagsInventory) do
        if other ~= key then
            local candidate, origin = MailName(record)
            if candidate and candidate:lower() == name:lower()
                and (not origin or not realm or origin == realm) then return end
        end
    end
    return name
end

local function Money()
    if not character or not GetMoney then return end
    local value = GetMoney()
    if type(value) == "number" and value >= 0 then
        character.copper, character.moneySeen = math.floor(value), time()
    end
end

function Inventory.Coins(copper)
    if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
        local text = C_CurrencyInfo.GetCoinTextureString(copper, 13)
        if text and text ~= "" then return text end
    end
    return ("%dg %ds %dc"):format(math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
end

-- Never overwrite a previous visit with a half-loaded or inaccessible
-- inventory. An equipped bank bag can legitimately have zero slots.
local function Scan(ids, bank)
    local items, containers, total = {}, {}, 0
    for _, bag in ipairs(ids) do
        local size = C_Container.GetContainerNumSlots(bag)
        if not size or (total == 0 and size == 0) then return end
        total = total + size
        local family = size > 0 and host.Window.Family(bag) or 0
        local container = { id = bag, family = family, free = 0 }
        if family ~= 0 and C_Container.GetBagName then container.name = C_Container.GetBagName(bag) end
        containers[#containers + 1] = container
        for slot = 1, size do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info then
                if not info.itemID then return end
                local quest = C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(bag, slot)
                items[#items + 1] = { id = info.itemID, icon = info.iconFileID, count = info.stackCount,
                    link = info.hyperlink, quality = info.quality, bag = bag, slot = slot,
                    quest = quest and quest.isQuestItem, hasNoValue = info.hasNoValue }
            else
                if bank and C_Container.GetContainerItemID then
                    local id = C_Container.GetContainerItemID(bag, slot)
                    if id and id > 0 then return end -- item data still loading
                end
                container.first = container.first or slot
                container.free = container.free + 1
            end
        end
    end
    if total > 0 then return { items = items, containers = containers, total = total, seen = time() } end
end

local function Bags()
    if not character then return end
    local data = Scan(host.Window.BagIDs())
    if data then character.bags = data end
end

local function RecordPlayer()
    if not host:Get("enabled") then return end
    local changed = Identify()
    Money()
    Bags()
    if changed then
        host.Drawer:UpdateTabs()
        host.Hooks:UpdateMailTab()
        if host.RefreshVisibleOptions then host:RefreshVisibleOptions() end
    end
end

function Inventory:UseCurrent()
    if not host:Get("enabled") then return end
    RecordPlayer()
    if not character then
        host:Print("Character details aren't ready. Try again after entering the world.")
        return
    end
    host:Set("bankAlt", current)
    host:Set("showBankAlt", true)
    host:Print("Bank alt set to " .. character.label .. ".")
end

function Inventory:IsBankAlt()
    return current ~= nil and host:Get("bankAlt") == current
end

-- Forever's stock bank closes the session in OnHide. Its active bank
-- type also determines where right-clicks on backpack items will go.
local function BankAccessible()
    local kind = Enum.BankType and Enum.BankType.Character
    return atBank and host:Get("enabled") and kind and BankFrame and BankFrame:IsShown()
        and BankFrame.GetActiveBankType and BankFrame:GetActiveBankType() == kind
        and C_Bank and C_Bank.FetchPurchasedBankTabData
        and C_Bank.CanViewBank and C_Bank.CanViewBank(kind)
        and C_Bank.CanUseBank and C_Bank.CanUseBank(kind)
        and not (C_Bank.FetchBankLockedReason and C_Bank.FetchBankLockedReason(kind))
end

function Inventory:CanUseBank()
    return host:Get("useBank") and BankAccessible()
end

local function ReadBank()
    if not BankAccessible() then return end
    local kind = Enum.BankType.Character
    local tabs = C_Bank.FetchPurchasedBankTabData(kind)
    if not tabs or #tabs == 0 then return end
    if C_Bank.FetchNumPurchasedBankTabs and #tabs ~= C_Bank.FetchNumPurchasedBankTabs(kind) then return end
    local ids, seen = {}, {}
    local first, last = Enum.BagIndex.CharacterBankTab_1, Enum.BagIndex.CharacterBankTab_9
    for i, tab in ipairs(tabs) do
        local id = tab.ID
        if (tab.bankType and tab.bankType ~= kind) or not id or seen[id] then return end
        if first and last and (id < first or id > last) then return end
        ids[i], seen[id] = id, true
    end
    local data = Scan(ids, true)
    if not data then return end
    if character then character.bank = data end
    return { data = data, purchased = #tabs }
end

-- Hiding BankFrame closes the banker session. Leave it running, but
-- silence its input tree (including newly pooled item buttons) while live.
local stockAlpha, inputs, purchaseStart
local function Silence(frame)
    local click, motion, wheel = frame:IsMouseClickEnabled(), frame:IsMouseMotionEnabled(), frame:IsMouseWheelEnabled()
    if click or motion or wheel then
        inputs[frame] = inputs[frame] or { click, motion, wheel }
        frame:EnableMouse(false)
        if wheel then frame:EnableMouseWheel(false) end
    end
    for _, child in ipairs({ frame:GetChildren() }) do Silence(child) end
end

local function SetReplacement(active)
    if active then
        if not inputs then
            stockAlpha, inputs = BankFrame:GetAlpha(), {}
            BankFrame:SetAlpha(0)
        end
        Silence(BankFrame)
    elseif inputs then
        for frame, state in pairs(inputs) do
            frame:SetMouseClickEnabled(state[1])
            frame:SetMouseMotionEnabled(state[2])
            frame:EnableMouseWheel(state[3])
        end
        BankFrame:SetAlpha(stockAlpha)
        stockAlpha, inputs = nil, nil
    end
end

function Inventory:ReplacingBank()
    return inputs ~= nil
end

-- The protected purchase and its confirmation must both originate from
-- Blizzard's own button. Keep the native panel accessible until the
-- purchased count changes, the player reopens their bags, or they leave.
function Inventory:ShowBankPurchase()
    if not inputs or not self.live or not self:CanUseBank() then return end
    purchaseStart = self.live.purchased
    self.live, opening = nil, nil
    SetReplacement(false)
    host.Window:Hide()
end

local function UpdateBank()
    pending = nil
    if not atBank or not host:Get("enabled") then return end
    -- Recording the designated alt is independent of showing our bank UI.
    if not host:Get("useBank") then
        if Inventory:IsBankAlt() then ReadBank() end
        return
    end
    local live = ReadBank()
    if purchaseStart then
        if not live or live.purchased <= purchaseStart then return end
        purchaseStart, opening = nil, "resume"
    end
    Inventory.live = live
    SetReplacement(Inventory.live and host.Drawer:HasBankTemplate())
    if not host:Get("bankSnapshot") then host.Drawer:UpdateTabs() end
    if opening and Inventory.live then
        local auto = host:Get("autoBank") or opening == "resume"
        opening = nil
        local wasShown = host.Window:IsShown()
        if not wasShown then host.Window:Show() end
        if auto and (wasShown or not host:Get("autoBank")) then host.Drawer:Open("bank") end
    else
        host.Drawer:UpdateBank()
    end
end

local function QueueBank()
    if pending or not atBank or not (host:Get("useBank") or Inventory:IsBankAlt()) then return end
    pending = true
    C_Timer.After(0, UpdateBank)
end

function Inventory:ResumeBank()
    if not purchaseStart or not self:CanUseBank() then return end
    purchaseStart, opening = nil, "resume"
    QueueBank()
end

local function StartBank()
    if not atBank then
        atBank, opening = true, host:Get("useBank")
        -- On first use the stock UI can still be acquiring the free tab.
        C_Timer.After(.25, function() if opening then QueueBank() end end)
    end
    QueueBank() -- let the stock window choose its bank type first
end

local function EndBank()
    purchaseStart = nil
    SetReplacement(false)
    atBank, opening, Inventory.live = nil, nil, nil
    if host:Get("useBank") then host.Drawer:Close(true) end
    if not host:Get("bankSnapshot") then host.Drawer:UpdateTabs() end
end

-- Store only tabs this character actually viewed. The native guild
-- bank remains responsible for transactions and withdrawal limits.
function Inventory:GuildName()
    if IsInGuild and not IsInGuild() then return end
    if GetGuildInfo and GetGuildBankItemInfo and GetGuildBankTabInfo then
        return Text(GetGuildInfo("player"))
    end
end

function Inventory:GuildBank()
    local guild = character and character.guildBank
    if guild and guild.name == self:GuildName() then return guild end
end

function Inventory:GuildTabs()
    local guild = self:GuildBank()
    return guild and guild.tabs
end

local function RecordGuild(event)
    if not host:Get("showGuildBank") then return end
    local name = Inventory:GuildName()
    if not name or not character or not GuildBankFrame or not GuildBankFrame:IsShown() then return end
    local guild = Inventory:GuildBank() or { name = name, tabs = {} }
    character.guildBank = guild
    -- The balance belongs to the whole vault and can change independently
    -- of the item list or the player's remaining withdrawal allowance.
    if GetGuildBankMoney and event ~= "GUILDBANK_UPDATE_TABS" then
        local value = GetGuildBankMoney()
        if type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value >= 0 then
            guild.copper, guild.moneySeen = math.floor(value), time()
        end
    end
    if event == "GUILDBANK_UPDATE_MONEY" then
        host.Drawer:UpdateGuild()
        return
    end
    local tabs = guild.tabs
    for index in pairs(tabs) do
        if index > GetNumGuildBankTabs() or not select(3, GetGuildBankTabInfo(index)) then tabs[index] = nil end
    end
    local index = GetCurrentGuildBankTab()
    if event == "GUILDBANKBAGSLOTS_CHANGED" and index and index > 0 then
        local label, _, allowed = GetGuildBankTabInfo(index)
        if allowed then
            local items = {}
            for slot = 1, 98 do
                local icon, count, _, _, quality = GetGuildBankItemInfo(index, slot)
                if icon then
                    local link = GetGuildBankItemLink(index, slot)
                    local id = link and tonumber(link:match("item:(%d+)"))
                    if not id then return end
                    items[#items + 1] = { icon = icon, count = count, id = id, link = link, quality = quality }
                end
            end
            tabs[index] = { label = label, items = items, total = 98, seen = time() }
        end
    end
    host.Drawer:UpdateGuild()
end

local function Banker(kind)
    local types = Enum.PlayerInteractionType
    return kind and types and (kind == types.Banker or kind == types.CharacterBanker)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_GUILD_UPDATE")
events:RegisterEvent("GUILDBANKBAGSLOTS_CHANGED")
events:RegisterEvent("GUILDBANK_UPDATE_TABS")
events:RegisterEvent("GUILDBANK_UPDATE_MONEY")
for _, event in ipairs({ "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "BANK_TABS_CHANGED",
    "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
    "BAG_UPDATE", "BAG_UPDATE_DELAYED", "BAG_CONTAINER_UPDATE", "PLAYERBANKSLOTS_CHANGED", "ITEM_LOCK_CHANGED",
    "INVENTORY_SEARCH_UPDATE", "BAG_UPDATE_COOLDOWN", "PLAYER_MONEY", "PLAYER_ENTERING_WORLD",
    "PLAYER_LOGOUT", "UNIT_NAME_UPDATE" }) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, arg)
    if not host:IsReady() or not host:Get("enabled") then return end
    if not character and (event == "BAG_UPDATE_DELAYED" or event == "BANKFRAME_OPENED") then RecordPlayer() end
    if event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_LOGOUT"
        or (event == "UNIT_NAME_UPDATE" and arg == "player") then
        RecordPlayer()
    elseif event == "PLAYER_GUILD_UPDATE" then
        host.Drawer:UpdateTabs()
    elseif event == "GUILDBANKBAGSLOTS_CHANGED" or event == "GUILDBANK_UPDATE_TABS" or event == "GUILDBANK_UPDATE_MONEY" then
        RecordGuild(event)
    elseif event == "PLAYER_MONEY" then
        Money()
    elseif event == "BANKFRAME_OPENED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and Banker(arg)) then
        StartBank()
    elseif event == "BANKFRAME_CLOSED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" and Banker(arg)) then
        EndBank()
    elseif event == "BAG_UPDATE" and arg and arg >= 0 and arg <= (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) then
        -- Only the selected alt needs ongoing bag scans. Login and logout
        -- also seed the picker for characters played before being chosen.
        if current == host:Get("bankAlt") and not bagPending then
            bagPending = true
            C_Timer.After(0.25, function()
                bagPending = nil
                if host:Get("enabled") then Bags() end
            end)
        end
    elseif atBank then
        if event == "BAG_UPDATE" or event == "BAG_UPDATE_DELAYED" or event == "PLAYERBANKSLOTS_CHANGED"
            or event == "BANK_TABS_CHANGED" or event == "BAG_CONTAINER_UPDATE" then
            QueueBank()
        elseif event == "ITEM_LOCK_CHANGED" or event == "INVENTORY_SEARCH_UPDATE" or event == "BAG_UPDATE_COOLDOWN" then
            host.Drawer:UpdateBank(true)
        end
    end
end)

local function Initialize()
    if type(BazBagsInventory) == "table" then
        for key, record in pairs(BazBagsInventory) do CleanLabel(key, record) end
    end
    RecordPlayer()
    if host:Get("enabled") and BankFrame and BankFrame:IsShown() then StartBank() end
end

host:OnInitialize(function()
    Initialize()
    if EventRegistry then
        EventRegistry:RegisterCallback("BankPanelMixin.TriggerSetTabEffects", QueueBank, Inventory)
    end
end)
host:OnSettingChanged(function(key)
    if key == "enabled" or key == "*" then
        if not host:Get("useBank") then
            purchaseStart = nil
            SetReplacement(false)
        end
        if host:Get("enabled") then Initialize() else EndBank() end
    elseif key == "useBank" then
        purchaseStart, opening, Inventory.live = nil, nil, nil
        SetReplacement(false)
        if host:Get("enabled") and host:Get("useBank") and BankFrame and BankFrame:IsShown() then
            opening = true
            StartBank()
        end
    end
end)
