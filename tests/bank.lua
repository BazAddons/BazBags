-- Four fresh logins, sharing only the TOC's actual account SavedVariables.
local case = ...
local alt = case == "alt" or case == "alt-again"
local host, window = BazBags, BazBags.Window
host.AddToSettings = function() end
-- Two sessions with Baz's textures loaded, two with a partial install.
TestTabFiles = case == "main" or case == "alt-again"
-- Exercise native vault art on two logins and the original icon fallback
-- on the others.
local nativeVaultArt = case == "main" or case == "alt-again"
local getAtlas = C_Texture.GetAtlasInfo
C_Texture.GetAtlasInfo = function(name)
    if nativeVaultArt and (name:find("greatVault", 1, true) == 1 or name == "decor-ability-mode-fx-flipbook") then
        return { width = 1440, height = 1800, file = 1234, leftTexCoord = .1, rightTexCoord = .9, topTexCoord = .1, bottomTexCoord = .9 }
    end
    return getAtlas(name)
end
local clock = ({ alt = 100, main = 200, ["alt-again"] = 300, ["main-again"] = 400 })[case]
function time() return clock end
function date(_, when) return "stamp" .. when end
function UnitName() return "Same" end
function GetRealmName() return alt and "West" or "East" end
function UnitGUID() return alt and "Player-West-1" or "Player-East-1" end
local me, other = UnitGUID(), alt and "Player-East-1" or "Player-West-1"
local types = { Banker = 8, GuildBanker = 10, CharacterBanker = 67, AccountBanker = 68 }
Enum.PlayerInteractionType, Enum.BankType = types, { Character = 0, Account = 1 }
Enum.BagIndex.CharacterBankTab_1, Enum.BagIndex.CharacterBankTab_9 = 6, 14
StackSplitFrame = CreateFrame("Frame", nil, UIParent)
StackSplitFrame:Hide()
local open, allowed, kind, locked, tabs = false, true, 0
local reads, writes, snapshots, tip = 0, {}, 0
BankFrame = CreateFrame("Frame", "BankFrame", UIParent)
BankFrame:Hide()
local native = CreateFrame("Button", nil, BankFrame)
native:EnableMouse(true)
native:EnableMouseWheel(true)
function native:IsMouseClickEnabled() return self.canClick end
function native:IsMouseMotionEnabled() return self.canHover end
function native:IsMouseWheelEnabled() return self.wheel end
function BankFrame:GetChildren() return native end
function BankFrame:GetActiveBankType() return kind end
C_Bank = {
    CanUseBank = function(k) assert(k == 0); return open and allowed end,
    CanViewBank = function(k) return k == 0 and open end,
    FetchBankLockedReason = function(k) return locked end,
    FetchNumPurchasedBankTabs = function(k) return 3 end,
    FetchPurchasedBankTabData = function(k)
        assert(k == 0 and kind == 0 and open, "foreign or remote bank read")
        snapshots = snapshots + 1
        return tabs
    end,
}
EventRegistry = {}
function EventRegistry:RegisterCallback(event, callback) self[event] = callback end
C_CurrencyInfo = { GetCoinTextureString = function(c, height)
    assert(height == 13)
    return ("%dg %ds %dc"):format(math.floor(c / 10000), math.floor(c / 100) % 100, c % 100)
end }
local guild, guildPage, canView = nil, 1, true
function GetGuildInfo() return guild end
function GetCurrentGuildBankTab() return guildPage end
function GetNumGuildBankTabs() return 2 end
function GetGuildBankTabInfo(i) return "Page " .. i, nil, i == 1 or canView end
function GetGuildBankItemInfo(i, slot)
    assert(i == 1 or canView)
    if slot == 1 then return 123, 2, false, false, 1 end
end
function GetGuildBankItemLink(i) return "item:" .. (700 + i) end
local oldInfo = C_Container.GetContainerItemInfo
C_Container.GetContainerItemInfo = function(bag, slot)
    if bag == -2 then
        if slot == 3 then return { iconFileID = 987, quality = 2 } end
        return
    end
    if bag > 5 or bag < 0 then
        assert(open and allowed and kind == 0 and (bag == 6 or bag == 9), "illegal bank read")
        reads = reads + 1
    end
    return oldInfo(bag, slot)
end
function GameTooltip:SetHyperlink(link) tip = link end
local function action(which, bag, slot, amount)
    writes[#writes + 1] = ("%s %d %d %d"):format(which, bag, slot, amount or 0)
end
-- Model CamelotBankItemButtonTemplate's stock scripts. Our code should
-- guard those scripts and never bind them to a cached view.
local create = CreateFrame
function CreateFrame(kindName, name, parent, template)
    local b = create(kindName, name, parent, template)
    if kindName == "Slider" then
        -- Fire change events synchronously, including programmatic changes.
        function b:SetOrientation(v) self.orientation = v end
        function b:SetThumbTexture(v) self.thumbTexture = v end
        function b:SetObeyStepOnDrag(v) self.snap = v end
        function b:SetValueStep(v) self.step = v end
        function b:SetValue(value)
            assert(self.kind == "Slider")
            self.value = math.max(self.low, math.min(value, self.high))
            local change = self.scripts.OnValueChanged
            if change then change(self, self.value) end
        end
        function b:SetMinMaxValues(low, high)
            assert(low < high)
            self.low, self.high = low, high
            self:SetValue(self.value or low)
        end
    end
    if name == "BazBagsFrame" then
        -- Notify the real resize hook, including ordinary packing refreshes.
        local setHeight = b.SetHeight
        function b:SetHeight(value)
            local before = self:GetHeight()
            setHeight(self, value)
            if before ~= value and self.scripts.OnSizeChanged then
                self.scripts.OnSizeChanged(self, self:GetWidth(), value)
            end
        end
    end
    if template == "CamelotBankItemButtonTemplate" then
        assert(kindName == "ItemButton")
        if TestNativeBankButton then TestNativeBankButton(b, action); return b end
        function b:Init(bankType, bag, slot)
            assert(bankType == 0 and not self.bag)
            self.bag, self.slot = bag, slot
            self:Refresh()
        end
        function b:GetBankTabID() return self.bag end
        function b:GetContainerSlotID() return self.slot end
        function b:Refresh()
            self.itemInfo = C_Container.GetContainerItemInfo(self.bag, self.slot)
            SetItemButtonQuality(self, self.itemInfo and self.itemInfo.quality)
            SetItemButtonCount(self, self.itemInfo and self.itemInfo.stackCount or 0)
            self.NormalTexture:SetAtlas("bank-frame-item-slotframe")
        end
        function b:SplitStack(n) action("split", self.bag, self.slot, n) end
        local function pick(self) action("pick", self.bag, self.slot) end
        b:SetScript("OnDragStart", pick)
        b:SetScript("OnReceiveDrag", pick)
        b:SetScript("OnClick", function(self, mouse)
            if mouse == "RightButton" then action("withdraw", self.bag, self.slot) else pick(self) end
        end)
    end
    return b
end
local function stock()
    open, allowed, kind, locked = true, true, 0, nil
    tabs = { { ID = 6, bankType = 0 }, { ID = 7, bankType = 0 }, { ID = 9, bankType = 0 } }
    BankFrame:Show()
    -- The stock window calls OpenAllBags on show.
    if TestNativeBankOnShow then TestNativeBankOnShow(BankFrame) else OpenAllBags(BankFrame) end
    TestFire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", types.Banker)
    TestFire("BANKFRAME_OPENED")
    TestAdvance(.25)
end
local function close()
    open = false
    BankFrame:Hide()
    TestFire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", types.Banker)
    TestFire("BANKFRAME_CLOSED")
    TestAdvance(.25)
end
local function checkTab(tab, title, selected)
    local custom = title == "Bank" and "BankVault.tga" or "BankAlt.tga"
    local portrait = title == "Bank" and "INV_SideTab_Bank_c60" or "Achievement_GuildPerk_MobileBanking"
    local asset = TestTabFiles and "Interface\\AddOns\\BazBags\\Skin\\Assets\\" .. custom or "Interface\\Icons\\" .. portrait
    assert(tab.template == "LargeSideTabButtonTemplate" and tab:GetWidth() == tab.Background:GetWidth()
        and tab:GetHeight() == tab.Background:GetHeight() - 5)
    assert(tab:GetScale() == 1 and not tab.label and not tab.content and tab.parent == window:Frame())
    assert(tab.tooltipText == title and tab.SelectedTexture:IsShown() == selected)
    local art = tab.pullArt
    assert(art ~= tab.Icon and not tab.Icon:IsShown() and art:GetTexture() == asset)
    if title == "Bank Alt" then
        assert(not art:IsShown() and #tab.face == 10)
        if nativeVaultArt then
            local effect = tab.altEffect
            assert(effect and effect.open == selected)
            if selected and effect.driver:IsShown() then
                assert(effect.texture:IsShown())
                assert(select(4,effect.texture:GetPoint()) == 0 and select(5,effect.texture:GetPoint()) == -2)
                TestAdvance(1.1)
                assert(not effect.driver:IsShown() and not effect.texture:IsShown(), "one-shot effect stops")
                effect:SetOpen(true)
                assert(not effect.driver:IsShown(), "same selection does not restart")
            elseif not selected then
                assert(not effect.texture:IsShown() and not effect.driver:IsShown())
            end
        end
        local width, u = 0, .03125
        for _, band in ipairs(tab.face) do
            local left, right, top, bottom = band:GetTexCoord()
            assert(band:IsVisible() and band:GetTexture() == asset and band:GetAlpha() == (selected and 1 or .60) and band.desaturated == (not selected))
            assert(select(4, band:GetPoint()) == width and band:GetHeight() == art:GetHeight() - 9 + width * 2)
            assert(math.abs(left - u) < .00001 and math.abs(top + bottom - 1) < .00001)
            assert(math.abs((bottom - top) * art:GetHeight() - band:GetHeight() * .9375) < .00001)
            width, u = width + band:GetWidth(), right
        end
        assert(width == art:GetWidth() and math.abs(u - .96875) < .00001)
    elseif nativeVaultArt then
        assert(not art:IsShown() and tab.vaultArt, "native vault replaces custom art")
        local v = tab.vaultArt
        assert(v.open == selected, "vault selection matches drawer")
        assert(v.texture:IsShown(), "one sprite always shown")
        local w, h = v.texture:GetWidth(), v.texture:GetHeight()
        if not selected then
            assert(v.frame == 0 and not v.driver:IsShown(), "closed vault holds first frame")
        elseif v.driver:IsShown() then
            local before = v.frame
            TestAdvance(.1)
            assert(v.frame > before, "animation advances on click")
            assert(v.texture:GetWidth() == w and v.texture:GetHeight() == h)
            TestAdvance(3)
            assert(v.frame == 76 and not v.driver:IsShown(), "holds final frame after playback")
            v:SetOpen(true)
            assert(v.frame == 76 and not v.driver:IsShown(), "reselect does not replay")
        else
            assert(v.frame == 76, "open vault holds final frame")
        end
    else
        assert(art:IsVisible())
    end
    assert(art.layer == "ARTWORK" and not art.mask and not tab.Mask.coords)
    assert(art:GetAlpha() == ((title == "Bank Alt" and not selected) and .60 or 1) and table.concat(art.vertex, ",") == "1,1,1")
    assert(art.parent == tab and art:GetPoint() == "CENTER" and select(2, art:GetPoint()) == tab.Icon)
    assert(art:GetWidth() >= 39 and art:GetWidth() == art:GetHeight())
    assert(art:GetWidth() + 14 <= tab:GetWidth() and art:GetHeight() + 12 <= tab:GetHeight())
    assert(table.concat(art.coords, ",") == "0.03125,0.96875,0.03125,0.96875")
    for _, part in ipairs({ tab.Background, tab.HighlightTexture, tab.SelectedTexture, tab.TabGlow }) do
        assert(part:GetWidth() == tab:GetWidth() and part:GetHeight() == tab:GetHeight() + 5)
        assert(table.concat(part.coords, ",") == "1,0,1,1,0,0,0,1")
    end
    assert(tab.SelectedTexture.atlas == "common-sidetab-selected")
    assert(tab.TabGlow.atlas == "common-sidetab-selected")
    assert(tab.HighlightTexture.atlas == "common-sidetab-hover" and not tab.HighlightTexture.vertex)
    assert(art.vertex[1] == 1 and art:GetTexture() == asset)
    tab.scripts.OnEnter(tab)
    assert(tab.SelectedTexture:IsShown() == selected and tab.HighlightTexture:IsShown())
    assert(GameTooltip:IsOwned(tab) and GameTooltip:GetText() == title and GameTooltip:IsShown())
    tab.scripts.OnLeave(tab)
    assert(not GameTooltip:IsShown())
    tab.scripts.OnMouseDown(tab, "LeftButton")
    local p = tab.Icon.points[#tab.Icon.points]
    assert(p[1] == "CENTER" and p[2] == 4 and p[3] == -1)
    tab.scripts.OnMouseUp(tab, "LeftButton", false)
    p = tab.Icon.points[#tab.Icon.points]
    assert(p[1] == "CENTER" and p[2] == 3 and p[3] == 0 and tab.SelectedTexture:IsShown() == selected)
end
local function checkSkin(b, icon, q, n)
    assert(b.kind == "ItemButton" and b:GetHeight() == 37 and b:GetWidth() == 37)
    assert(b:GetNormalTexture():GetTexture() == "Interface\\Buttons\\UI-Quickslot2")
    assert(b.NormalTexture:GetWidth() == 64 and b.NormalTexture:GetHeight() == 64)
    assert(select(5, b.NormalTexture:GetPoint()) == -1)
    local point, _, _, x, y = b.Count:GetPoint()
    assert(point == "BOTTOMRIGHT" and x == -5 and y == 2 and b.Count.inherit == "NumberFontNormal")
    assert(b.quality == q and b.icon:GetTexture() == icon)
    if TestNativeBankButton then
        assert(b.IconBorder:IsShown() == (q ~= nil and q > 0))
        if b.IconBorder:IsShown() then
            local color = ITEM_QUALITY_COLORS[q]
            assert(b.IconBorder:GetTexture() == "Interface\\Common\\WhiteIconFrame")
            assert(b.IconBorder.rgb[1] == color.r and b.IconBorder.rgb[2] == color.g and b.IconBorder.rgb[3] == color.b)
        end
    end
    assert(b.Count:IsShown() == (n > 1) and (n <= 1 or b.count == n))
    if not icon then assert(b.icon.atlas == "bags-item-slot64" and b.icon:IsShown()) end
end
local function mouse(tab)
    tab:GetScript("OnMouseUp")(tab, "LeftButton", true)
    TestAdvance(.25)
end
local function click(b)
    b:GetScript("OnClick")(b, "LeftButton")
    TestAdvance(.25)
end
local function cells()
    local active, passive, empty = {}, {}, {}
    for _, b in ipairs(TestFrames) do
        if b.parent == BazBagsBankDrawer and b:IsVisible() then
            if b.template == "CamelotBankItemButtonTemplate" then
                active[#active + 1] = b
            elseif b.snapshot then
                assert(b.kind == "ItemButton" and not b.template and b.scripts.OnClick and not b.scripts.OnDragStart
                    and not b.scripts.OnReceiveDrag and not b.scripts.OnMouseUp and not b.bag and not b.id
                    and not b.itemLocation and not b.inView, "snapshot can move items")
                if b.snapshotItem then passive[#passive + 1] = b
                else empty[#empty + 1] = b; assert(not b.canHover) end
            end
        end
    end
    return active, passive, empty
end
-- Check clipped geometry as well as visible flags. A hidden live button
-- must have neither a usable input surface nor a delayed split action.
local function checkBody()
    local f, d = window:Frame(), BazBagsBankDrawer
    local clip = d.parent
    assert(d:IsVisible() and clip.clipsChildren)
    assert(d.layoutName == "ButtonFrameTemplateNoPortrait" and d.layoutTextureLayer == "BORDER")
    assert(d.TopLeftCorner:GetPoint() == "TOPLEFT" and d.BottomRightCorner:GetPoint() == "BOTTOMRIGHT")
    local _, _, _, _, dy = clip:GetPoint()
    local height = d:GetHeight() * d:GetScale()
    assert(height <= f:GetHeight() - 27 + .0001, "drawer exceeds backpack body")
    if not clip.vertical then
        assert(math.abs(height - clip:GetHeight()) < .0001 and dy <= -27)
        assert(height - dy <= f:GetHeight() + .0001, "drawer hangs below backpack")
    end
    local _, _, _, ix, iy = d.inset:GetPoint()
    -- Account for the transparent padding in Forever's metal atlas.
    local _, _, _, x1, y1 = d.TopLeftCorner:GetPoint()
    local _, _, _, x2, y2 = d.BottomRightCorner:GetPoint()
    local _, _, _, bx, by = d.bg:GetPoint()
    local _, _, _, ex, ey = d.bg:GetPoint(2)
    assert(x1 < 0 and y1 > 0 and x2 > 0 and y2 < 0)
    assert(bx > 0 and by < 0 and ex < 0 and ey > 0)
    for _, label in ipairs({ d.status, d.access }) do
        local top = -select(5, label:GetPoint())
        assert(top >= 6 and top + label:GetStringHeight() <= 25, "text outside title bar")
    end
    local footer = d:GetHeight() + iy - d.inset:GetHeight()
    local seen = select(5, d.seen:GetPoint())
    assert(not d.summary, "slot count belongs in the title")
    if d.seen:IsShown() then
        assert(d.seen:GetPoint() == "BOTTOMLEFT" and seen >= 10 and seen + d.seen:GetStringHeight() < footer, "timestamp hits footer")
    end
    if d.money:IsShown() then
        assert(d.money:GetPoint() == "BOTTOMRIGHT" and d.money:GetWidth() + d.seen:GetWidth() + 8 <= d:GetWidth() - 32)
    end
    if d.detail:IsShown() then
        local y = -select(5, d.detail:GetPoint())
        assert(y >= 30 and y + d.detail:GetStringHeight() < -iy, "bank detail hits title or grid")
    end
    local count = 0
    for _, b in ipairs(TestFrames) do
        if b.parent == d and (b.snapshot or b.template == "CamelotBankItemButtonTemplate") then
            if b:IsVisible() then
                local _, _, _, x, y = b:GetPoint()
                assert(x >= ix and x + b:GetWidth() <= ix + d.inset:GetWidth())
                assert(-y >= -iy and -y + b:GetHeight() <= -iy + d.inset:GetHeight())
                assert(-y + b:GetHeight() < d:GetHeight() - 6, "slot hits footer")
                if d.scroll:IsShown() then assert(x + b:GetWidth() <= d:GetWidth() - 8 - d.scroll:GetWidth()) end
                count = count + 1
            else
                assert(not b.canClick and not b.canHover and not b.inView, "hidden slot kept input")
            end
        end
    end
    if d.empty:IsShown() then assert(count == 0 and not d.scroll:IsShown()) end
    if d.scroll:IsShown() then
        assert(d.scroll.canClick and d.scroll.wheel and d.scroll.step == 1 and d.scroll.snap)
        assert(d.scroll.orientation == "VERTICAL" and d.scroll.thumbTexture == d.scroll.thumb)
        assert(d.scroll.thumb:GetHeight() < d.scroll:GetHeight())
    else
        assert(not d.scroll.canClick and not d.scroll.wheel)
    end
end
local function cached(id)
    local active, saved = cells()
    assert(#active == 0 and #saved == 1 and saved[1].snapshotItem.id == id and saved[1].canHover)
    saved[1].scripts.OnEnter(saved[1])
    assert(tip == "item:" .. id)
    return saved[1]
end

TestBags[6], TestBags[7], TestBags[9] = {}, {}, {}
TestBagSize[6], TestBagSize[7], TestBagSize[9] = 48, 0, 3
TestItem(6, 2, alt and 501 or 601, 4, { stackCount = 5 })
TestItem(0, 1, alt and 502 or 602, 4)
TestMoney = alt and 0 or 700000
-- Match the nested calls in Forever's OpenAllBagsInternal, including
-- the combined backpack's public OpenBag call. Track the stock path.
local stockCalls = 0
function OpenBag() stockCalls = stockCalls + 1 end
function OpenBackpack() OpenBag(0) end
function OpenAllBags(opener, force)
    TestStockBags = "opened"
    if opener == BankFrame then
        if TestNativeStockBags then TestNativeStockBags(opener, force) else OpenBackpack(); OpenBag(1) end
    end
    return "stock", nil, force
end
TestFire("ADDON_LOADED", "BazBags")
TestFire("PLAYER_LOGIN")
TestFire("PLAYER_ENTERING_WORLD")
local player = BazBagsInventory[me]
assert(player.bags.items[1].id == (alt and 502 or 602))
local options = host._optionsTables["BazBags-Bank"].func().args
local show, choose, use = options.showBankAlt, options.bankAlt, options.useBank
assert(use.get() == (case ~= "main-again") and not options.slideDrawers)
assert(not choose.values()[me])
if case == "alt" then
    assert(not show.get() and choose.disabled() and player.copper == 0)
    ToggleAllBags()
    assert(not BazBagsBankAltTab:IsShown())
    checkTab(BazBagsBankTab, "Bank", false)
    local tab = BazBagsBankTab
    assert(window:Frame().bazSideTabs.buttons.bank == tab and select(4, tab:GetPoint()) == 0)
    assert(window:Frame().clamp[1] == -tab:GetWidth()*tab:GetScale())
    mouse(BazBagsBankTab)
    checkTab(tab, "Bank", true)
    local d = BazBagsBankDrawer
    assert(d.status:GetText() == player.label and d.empty:GetText():find("Visit a banker") and reads == 0)
    checkBody()
    clock = 101
    stock()
    assert(window:IsShown() and BazBagsBankTab.SelectedTexture:IsShown() and d.access:GetText() == "Live" and d:IsVisible() and snapshots == 1)
    assert(#cells() >= 1 and #cells() <= 2 and player.bank.total == 51)
    checkBody()
    close()
elseif case == "main" then
    assert(choose.values()[other] == "Same - West" and not player.bank)
    -- The banker interaction alone must open both panels even if a later
    -- bag addon owns OpenAllBags and doesn't call our wrapper.
    open, tabs = true, { { ID = 6 }, { ID = 7 }, { ID = 9 } }
    BankFrame:Show()
    TestFire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", types.CharacterBanker)
    TestAdvance(.25)
    local d, f = BazBagsBankDrawer, window:Frame()
    assert(d:IsVisible() and BazBagsBankTab.SelectedTexture:IsShown() and d.access:GetText() == "Live" and f:IsShown() and BazBagsSlot10_1:IsVisible())
    assert(d:GetAlpha() == 1 and not d:GetScript("OnUpdate"))
    f:SetHeight(350)
    checkBody()
    local b, free = cells()[1], cells()[2]
    assert(#cells() == 2 and free:GetContainerSlotID() == 1 and free.freeEntry.freeCount == 50)
    assert(b:GetBankTabID() == 6 and b:GetContainerSlotID() == 2)
    assert(not d.template and not rawget(d, "CloseButton") and not d.title and not d.portraitAsset)
    assert(f.NineSlice.layoutName == "HeldBagLayout" and f.bazIcon.portrait.texture:find("INV_Misc_Bag_08") and not d.money:IsShown() and f.bazClose.scripts.OnClick)
    assert(d.status:GetText() == "Same - East - 50 Free" and not d.scroll:IsVisible())
    checkSkin(BazBagsSlot10_1, 602, 1, 1)
    checkSkin(b, 601, 1, 5)
    checkSkin(free, nil, nil, 50)
    assert(not b.Background:IsShown() and b.canClick and b.canHover)
    local bankTab = BazBagsBankTab
    bankTab.scripts.OnMouseUp(bankTab, "LeftButton", true)
    TestAdvance(.05)
    assert(not b.canClick and not b.canHover and d:IsVisible() and not d.scroll.canClick)
    d.scripts.OnMouseWheel(d, -1)
    assert(not d.scroll:IsShown())
    b.scripts.OnClick(b, "RightButton")
    b:SplitStack(1)
    bankTab.scripts.OnMouseUp(bankTab, "LeftButton", true)
    b.scripts.OnDragStart(b)
    assert(#writes == 0 and not b.canClick)
    TestAdvance(.25)
    assert(b.canClick and b.canHover)
    b.scripts.OnClick(b, "RightButton")
    b.scripts.OnDragStart(b)
    b:SplitStack(2)
    free.scripts.OnReceiveDrag(free)
    assert(table.concat(writes, ",") == "withdraw 6 2 0,pick 6 2 0,split 6 2 2,pick 6 1 0")
    TestShift, TestMenu = true, nil
    b.scripts.OnClick(b, "RightButton")
    TestShift = false
    assert(TestMenuEntry("Hide it") and #writes == 4)
    -- Fill every address for the scrolling and stale-button checks.
    for _, bag in ipairs({6, 9}) do
        for i = 1, TestBagSize[bag] do
            if not TestBags[bag][i] then TestItem(bag, i, 1000 + bag * 100 + i, 4) end
        end
    end
    TestFire("BAG_UPDATE", 6)
    TestAdvance(.1)
    f:SetHeight(156)
    local columns = (d:GetWidth() - 32 + 4) / 41
    assert(columns > 8 and columns <= 14, "bank did not widen for a full grid")
    host:Set("wideDrawers", false)
    assert(d:GetWidth() == 8 * 41 - 4 + 32)
    host:Set("wideDrawers", true)
    assert(#cells() == columns and d.scroll:IsShown() and b:IsVisible() and not free.freeArt:IsShown())
    StackSplitFrame.owner = b
    StackSplitFrame:Show()
    TestFire("INVENTORY_SEARCH_UPDATE")
    TestFire("ITEM_LOCK_CHANGED", 6, 2)
    assert(StackSplitFrame:IsShown(), "visual updates interrupted the split")
    GameTooltip:SetOwner(b)
    GameTooltip:Show()
    d.scripts.OnMouseWheel(d, -1)
    assert(not StackSplitFrame:IsShown() and not GameTooltip:IsShown(), "scroll left a live popup")
    if b:IsVisible() then d.scripts.OnMouseWheel(d, -1) end
    assert(d.scroll.value > 0 and not b:IsVisible())
    checkBody()
    b.scripts.OnClick(b, "RightButton")
    b.scripts.OnDragStart(b)
    b.scripts.OnReceiveDrag(b)
    b:SplitStack(1)
    assert(#writes == 4)
    d.scroll:SetValue(d.scroll.high)
    local last
    for _, cell in ipairs(cells()) do
        if cell:GetBankTabID() == 9 and cell:GetContainerSlotID() == 3 then last = cell end
    end
    assert(last and last.canClick)
    d.scroll.scripts.OnMouseWheel(d.scroll, -1)
    assert(d.scroll.value == d.scroll.high)
    checkBody()
    StackSplitFrame.owner = BazBagsSlot10_1
    StackSplitFrame:Show()
    d.scroll:SetValue(0)
    assert(StackSplitFrame:IsShown(), "unrelated split interrupted")
    StackSplitFrame:Hide()
    -- Grow from one row to every bank slot and shrink again while open.
    f:SetHeight(480)
    checkBody()
    assert(#cells() == 51 and not d.scroll:IsShown() and last.canClick)
    f:SetHeight(208)
    checkBody()
    assert(#cells() == columns and d.scroll.high > 0 and not last.canClick)
    last.scripts.OnClick(last, "RightButton")
    assert(#writes == 4)
    d.scripts.OnMouseWheel(d, -1)
    d.scripts.OnMouseWheel(d, 1)
    assert(d.scroll.value == 0 and b:IsVisible())
    TestBags[6], TestBags[9] = {}, {}
    TestItem(6, 2, 603, 4)
    b.scripts.OnClick(b, "RightButton")
    assert(#writes == 4, "old stack or changed slot was acted on")
    local before = snapshots
    clock = 202
    for i = 1, 10 do TestFire("BAG_UPDATE", 6); TestFire("PLAYERBANKSLOTS_CHANGED") end
    TestAdvance(.1)
    assert(snapshots == before + 1 and b.itemInfo.itemID == 603)
    local previous = player.bank
    tabs = {}
    TestFire("BANK_TABS_CHANGED", 0)
    TestAdvance(.1)
    assert(player.bank == previous and BazBagsBankTab.SelectedTexture:IsShown() and d.access:GetText() == "Read only")
    cached(603)
    tabs = { { ID = 6 }, { ID = 7 }, { ID = 15 } }
    TestFire("BANK_TABS_CHANGED", 0)
    TestAdvance(.05)
    assert(not host.Inventory.live and player.bank == previous, "account tab leaked into character bank")
    tabs[3].ID = 9
    C_Container.GetContainerItemID = function(bag, slot) if bag == 6 and slot == 1 then return 900 end end
    TestFire("BAG_UPDATE_DELAYED")
    TestAdvance(.05)
    assert(not host.Inventory.live and player.bank == previous, "partially loaded snapshot overwrote a full one")
    C_Container.GetContainerItemID = nil
    stock()
    kind = 1
    b.scripts.OnDragStart(b)
    EventRegistry["BankPanelMixin.TriggerSetTabEffects"]()
    TestAdvance(.1)
    cached(603)
    assert(#writes == 4)
    kind, locked = 0, 1
    TestFire("BANK_TABS_CHANGED", 0)
    TestAdvance(.1)
    cached(603)
    locked = nil
    TestFire("BAG_CONTAINER_UPDATE")
    TestAdvance(.1)
    assert(#cells() == 1 and d.scroll:IsShown())
    checkBody()
    TestFire("BAG_UPDATE", 6)
    close()
    assert(not window:IsShown() and not d:IsVisible() and not host.Inventory.live)
    local oldReads = reads
    OpenAllBags()
    mouse(BazBagsBankTab)
    assert(d.seen:GetText():find("stamp202"))
    cached(603)
    b.scripts.OnReceiveDrag(b)
    assert(#writes == 4 and reads == oldReads)
    mouse(BazBagsBankTab)
    assert(not d:IsShown() and f:IsShown())
    -- Position near each screen edge and a scaled, very wide bag.
    function f:GetEffectiveScale() return self:GetScale() end
    function f:GetLeft() return self.left end
    function f:GetRight() return self.right end
    function f:GetTop() return self.top end
    function f:GetBottom() return self.bottom end
    f.left, f.right, f.top, f.bottom = 55, 485, 800, 450
    f:SetHeight(350)
    mouse(BazBagsBankTab)
    assert(d.relative == "TOPRIGHT" and BazBagsBankTab.offset == 0 and not d.parent.travel)
    f.left, f.right = 1350, 1780
    f.scripts.OnDragStop(f)
    assert(d.relative == "TOPLEFT")
    local bank, altTab, clip = BazBagsBankTab, BazBagsBankAltTab, d.parent
    local function press(tab) tab.scripts.OnMouseUp(tab, "LeftButton", true) end
    local function seam(moving)
        local point, parent, relative, dx = clip:GetPoint()
        assert(point == "TOPRIGHT" and parent == f and relative == "TOPLEFT" and dx > 0 and dx <= 2)
        assert(d:GetPoint() == "TOPLEFT" and select(2, d:GetPoint()) == clip)
        assert(clip.travel and clip.clipsChildren and clip.seam.rgba[4] == 1 and clip.seam:IsVisible())
        assert(clip:GetWidth() - dx == moving.offset and moving.offset + moving:GetWidth() < f.left)
        assert(clip:GetWidth() < d:GetWidth() * d:GetScale() and math.abs(d:GetWidth() - clip.span / d:GetScale() - 8) < .001)
        assert(not rawget(d, "CloseButton") and not clip.joint)
        assert(select(5, clip:GetPoint()) == -27 and math.abs(clip:GetHeight() + 27 - f:GetHeight()) < .0001)
        checkBody()
    end
    seam(bank)
    f.scripts.OnDragStart(f)
    f.left, f.right = 90, 520
    TestAdvance(.03)
    assert(not clip.travel and d.relative == "TOPRIGHT" and bank.offset == 0)
    f.left, f.right = 1350, 1780
    f.scripts.OnDragStop(f)
    assert(clip.travel and bank.offset == clip.span)
    press(bank)
    TestAdvance(.04)
    f.scripts.OnDragStart(f)
    assert(not d:IsShown() and bank.offset == 0)
    f.scripts.OnDragStop(f)
    show.set(nil, true)
    assert(bank.offset == 0 and altTab.offset == 0)
    -- Closing before tick one must cancel the old driver even at width 0.
    press(bank)
    assert(not d:IsVisible() and not clip:IsShown())
    press(bank)
    TestAdvance(.35)
    assert(not d:IsShown() and not clip:IsShown() and bank.offset == 0 and not d.canClick)
    -- At 50 ms a 200 ms cubic ease-out has covered just over half the span.
    press(bank)
    local start = GetTime()
    TestAdvance(.05)
    local fraction = 1 - (1 - (GetTime() - start) / .2)^3
    assert(clip.clipsChildren and math.abs((clip:GetWidth() - clip.overlap) / clip.span - fraction) < .0001)
    assert(bank.offset == clip:GetWidth() - clip.overlap and bank.offset > 0 and altTab.offset == 0)
    assert(not d.wheel and not d.canClick and not d.bags.canClick and not d.scroll.canClick)
    local previousWidth = bank.offset
    press(bank)
    TestAdvance(.05)
    assert(bank.offset > 0 and bank.offset < previousWidth and d:IsVisible())
    press(altTab)
    assert(altTab.offset > 0 and bank.offset == 0 and altTab.SelectedTexture:IsShown())
    press(bank)
    press(altTab)
    TestAdvance(.3)
    assert(clip.travel and altTab.offset == clip.span and bank.offset == 0)
    assert(altTab.parent == f and bank.parent == f and d.wheel and d.canClick)
    seam(altTab)
    assert(bank.topOffset == bank.restY and altTab.topOffset == altTab.restY and d.empty:IsVisible())
    assert(d.status:GetWidth() + d.access:GetWidth() + 6 + 32 == d:GetWidth())
    checkTab(altTab, "Bank Alt", true)
    checkTab(bank, "Bank", false)
    press(altTab)
    TestAdvance(.05)
    show.set(nil, false)
    TestAdvance(.25)
    assert(not clip:IsShown() and not altTab:IsShown() and altTab.offset == 0)
    TestCombat = true
    press(bank)
    assert(d:IsVisible() and d.canClick and bank.offset == clip.span)
    press(bank)
    assert(not d:IsShown() and bank.offset == 0)
    TestCombat = false
    -- A stale setting from the previous Mac build cannot suppress motion.
    BazBagsDB.slideDrawers = false
    press(bank)
    TestAdvance(.04)
    assert(not d.canClick and bank.offset > 0 and bank.offset < clip.span)
    TestAdvance(.25)
    assert(d.canClick and bank.offset == clip.span)
    press(bank)
    TestAdvance(.04)
    assert(not d.canClick and bank.offset > 0 and bank.offset < clip.span)
    TestAdvance(.25)
    assert(not d:IsShown() and not clip:IsShown() and bank.offset == 0)
    press(bank)
    TestAdvance(.05)
    ToggleAllBags()
    TestAdvance(.25)
    assert(not clip:IsShown() and not d:IsShown() and bank.offset == 0)
    ToggleAllBags()
    mouse(bank)
    f.left, f.right, f.top, f.bottom = 220, 1060, 350, 50
    f:SetHeight(300)
    host:Set("scale", 1.5)
    TestAdvance(.1)
    assert(d.relative == "TOP" and d:GetScale() * d:GetHeight() <= 720 and bank.offset == 0)
    assert(clip.vertical and clip:GetHeight() == clip.span + clip.overlap and not clip.travel)
    host:Set("scale", .6)
    TestFire("UI_SCALE_CHANGED")
    assert(d.relative == "TOPRIGHT")
    -- A small, high-scale viewport must fit all visible bank rows.
    UIParent:SetSize(800, 480)
    host:Set("scale", 1.5)
    TestAdvance(.1)
    show.set(nil, true)
    assert(BazBagsBankAltTab:IsShown() and not choose.disabled())
    checkTab(BazBagsBankAltTab, "Bank Alt", false)
    assert(BazBagsBankAltTab.restY == BazBagsBankTab.restY + BazBagsBankTab:GetHeight() + 2)
    mouse(BazBagsBankAltTab)
    checkTab(BazBagsBankAltTab, "Bank Alt", true)
    checkTab(BazBagsBankTab, "Bank", false)
    assert(d.empty:GetText():find("choose it"))
    choose.set(nil, other)
    assert(choose.get() == other and d.status:GetText() == "Same - West - 23 Free")
    assert(d.money:GetText():find("0g 0s 0c") and d.seen:GetText():find("stamp101"))
    assert(d.money:GetPoint() == "BOTTOMRIGHT" and d.seen:GetPoint() == "BOTTOMLEFT")
    host:Set("altMoney", false)
    assert(not d.money:IsShown() and d.seen:IsVisible() and d.bank:IsVisible())
    host:Set("altMoney", true)
    assert(BazBagsBankAltTab.SelectedTexture:IsShown() and d.access:GetText() == "Read only" and d.money:IsShown())
    assert(d.bags.MiddleActive:IsShown() and d.bags.disabled and not d.bank.disabled and d.bank.Middle:IsShown())
    assert(d.bags.template == "PanelTopTabButtonTemplate" and d.bank.template == d.bags.template)
    checkSkin(cached(502), 502, 1, 1)
    TestItems[502] = 4 -- the local item database also knows the altÃ¢â‚¬â„¢s armor
    local key = host.Categories.Create("Drawer supplies")
    local item = cached(502)
    local before = #writes
    TestMenu, TestShift = nil, false
    item.scripts.OnClick(item, "RightButton")
    assert(not TestMenu and #writes == before)
    TestShift = true
    item.scripts.OnClick(item, "RightButton")
    TestShift = false
    TestMenuEntry("Drawer supplies").fn()
    assert(host.Categories.PinFor(502) == key and #writes == before)
    local sections = window.StorageSections(host.Inventory:Alt().bags)
    assert(sections[1].entries[1].name == "Drawer supplies")
    host.Categories.Delete(key)
    -- Old records can be classified by ID. New records also carry quest,
    -- bag-family and physical slot metadata.
    local layout = window.StorageSections({ total = 4, items = {
        { id = 502, quality = 1, quest = true },
        { id = 602, quality = 1, bag = 2, slot = 1 },
    }, containers = {
        { id = 0, family = 0, free = 1, first = 2 },
        { id = 2, family = 32, name = "Herb Pouch", free = 1, first = 2 },
    } })
    assert(layout[1].entries[1].name == "Quest" and layout[1].entries[2].name == "Herb Pouch")
    local armor
    for _, h in ipairs(TestFrames) do
        if h.parent == d and h.group and h.group.section == "equipment" and h:IsVisible() then armor = h end
    end
    assert(armor and armor.canClick)
    armor.scripts.OnClick(armor)
    assert(#select(2, cells()) == 0 and host:Get("folded").equipment)
    armor.scripts.OnClick(armor)
    assert(cached(502) and not host:Get("folded").equipment)
    host.Categories.Hide(502)
    assert(#select(2, cells()) == 0)
    host.BagSlots:OnPortraitClick("MiddleButton")
    assert(cached(502))
    host.BagSlots:OnPortraitClick("MiddleButton")
    host.Categories.Unpin(502)
    assert(cached(502) and #writes == before)
    local freeBags = select(3, cells())
    assert(#freeBags == 2 and d.status:GetText():match(" - 23 Free$"))
    assert(freeBags[1].count == 23 and freeBags[2].count == 4 and freeBags[2].freeArt:GetTexture() == 134190)
    checkBody()
    click(d.bank)
    assert(d.bank.MiddleActive:IsShown() and d.bank.disabled and not d.bags.disabled and d.bags.Middle:IsShown())
    assert(d.seen:GetText():find("stamp101"))
    checkSkin(cached(501), 501, 1, 5)
    local recorded = BazBagsInventory[other]
    local oldBank = recorded.bank
    recorded.bank = { items = {
        { id = 7, icon = 70, count = 4, quality = 4 }, { id = 8, icon = 80, count = 1, quality = 0 },
    }, total = 20, seen = 101 }
    host.Drawer:Render()
    local _, loaded, empty = cells()
    assert(#loaded == 2 and #empty == 1 and d.status:GetText():match(" - 18 Free$"))
    assert(not d.scroll:IsVisible())
    checkBody()
    checkSkin(loaded[1], 70, 4, 4)
    checkSkin(loaded[2], 80, 0, 1)
    checkSkin(empty[1], nil, nil, 18)
    host:Set("titleFree", false)
    assert(d.status:GetText() == "Same - West")
    host:Set("titleFree", true)
    assert(d.status:GetText() == "Same - West - 18 Free")
    recorded.bank.total = 2
    host.Drawer:Render()
    assert(d.status:GetText() == "Same - West - Full")
    recorded.bank = { items = {}, total = 20, seen = 101 }
    host.Drawer:Render()
    assert(not d.empty:IsVisible() and d.status:GetText():match(" - 20 Free$"))
    assert(select(3, cells())[1].count == 20)
    host:Set("showEmpty", false)
    assert(#select(3, cells()) == 0 and #select(2, cells()) == 0)
    checkBody()
    host:Set("showEmpty", true)
    local many = {}
    for n = 1, 137 do many[n] = { id = 1000 + n, count = n, quality = 1 } end
    recorded.bank = { items = many, total = 140, seen = 101 }
    click(d.bags)
    click(d.bank)
    assert(d:GetHeight() * d:GetScale() <= 480 / 1.5 and d:GetWidth() * d:GetScale() <= 800 / 1.5)
    assert(d.scroll:IsShown() and d.scroll.value == 0)
    d.scroll:SetValue(d.scroll.high)
    local reached = false
    for _, cell in ipairs(select(2, cells())) do
        if cell.snapshotItem.id == 1137 then assert(cell.Count:GetText() == 137); reached = true end
        assert(not cell.inView and not cell.scripts.OnReceiveDrag)
    end
    assert(reached)
    checkBody()
    recorded.bank = oldBank
    UIParent:SetSize(1920, 1080)
    TestFire("DISPLAY_SIZE_CHANGED")
    local partial = { label = "Same - West" }
    BazBagsInventory[other] = partial
    click(d.bags)
    assert(d.money:GetText() == "Balance unknown" and d.empty:GetText():find("Log into this alt"))
    click(d.bank)
    assert(d.empty:GetText():find("Visit a banker as this alt"))
    BazBagsInventory[other] = recorded
    show.set(nil, false)
    assert(not BazBagsBankAltTab:IsShown() and not d:IsShown() and f:IsShown())
    show.set(nil, true)
    mouse(BazBagsBankAltTab)
    stock()
    assert(BazBagsBankTab.SelectedTexture:IsShown() and d.access:GetText() == "Live" and not BazBagsBankAltTab.SelectedTexture:IsShown())
    mouse(BazBagsBankAltTab)
    cached(502)
    b.scripts.OnClick(b, "RightButton")
    b.scripts.OnDragStart(b)
    b:SplitStack(1)
    assert(#writes == 4 and player.copper == 700000 and recorded.copper == 0)
    close()
    -- Opting out hands the complete bank visit back to Blizzard. Existing
    -- snapshots, the alt picker, and manually opened bags are independent.
    local lastBank, lastAlt = player.bank, BazBagsInventory[other]
    local beforeReads, beforeCalls = reads, stockCalls
    use.set(nil, false)
    assert(not bank:IsShown() and altTab:IsShown() and altTab.restY == 47 and altTab.topOffset == 47)
    stock()
    assert(BankFrame:IsShown() and stockCalls == beforeCalls + 2 and not window:IsShown() and not host.Inventory.live)
    assert(reads == beforeReads and player.bank == lastBank)
    ToggleAllBags()
    assert(window:IsShown() and not bank:IsVisible() and not d:IsVisible())
    host.Drawer:Open("bank")
    TestAdvance(.3)
    assert(not d:IsVisible())
    mouse(altTab)
    cached(502)
    click(d.bank)
    cached(501)
    close()
    assert(window:IsShown() and d:IsVisible() and altTab.SelectedTexture:IsShown())
    show.set(nil, false)
    assert(not d:IsShown() and not bank:IsShown() and not altTab:IsShown() and f.clamp[1] == 0)
    assert(choose.get() == other and BazBagsInventory[other] == lastAlt and player.bank == lastBank)
    show.set(nil, true)
    assert(f.clamp[1] == -altTab:GetWidth() and altTab.topOffset == 47)
    mouse(altTab)
    click(d.bank)
    use.set(nil, true)
    assert(d.bank.disabled and altTab.SelectedTexture:IsShown() and bank:IsShown())
    assert(altTab.restY == bank.restY + bank:GetHeight() + 2)
    cached(501)
    mouse(bank)
    cached(603)
    use.set(nil, false)
    assert(not d:IsVisible() and not bank:IsShown() and altTab.offset == 0)
    stock()
    assert(not d:IsVisible() and BankFrame:IsShown())
    use.set(nil, true)
    TestAdvance(.3)
    assert(BankFrame:IsShown() and d:IsVisible() and d.access:GetText() == "Live")
    local oldCell = cells()[1]
    TestFire("BAG_UPDATE", 6)
    use.set(nil, false)
    TestAdvance(.3)
    oldCell.scripts.OnClick(oldCell, "RightButton")
    assert(#writes == 4 and BankFrame:IsShown() and not d:IsVisible() and not host.Inventory.live)
    assert(not bank:IsShown() and altTab:IsShown() and choose.get() == other)
    close()
    assert(window:IsShown())
    local savedScale = host:Get("scale")
    host:Set("scale", 1)
    use.set(nil, true)
    show.set(nil, false)
    TestAdvance(.25) -- drain the settings-triggered pack before fixing the screenshot size
    local prior, altPrior = player.bank, recorded.bank
    -- Windows screenshot proportions. Before the fix this unvisited
    -- drawer was 194 high at offset 38, overshooting a 208-high bag.
    UIParent:SetSize(1120, 650)
    f.left, f.right, f.top, f.bottom = 418, 1094, 618, 410
    f:SetWidth(676)
    f:SetHeight(208)
    player.bank = nil
    mouse(bank)
    seam(bank)
    assert(f:GetHeight() == 208 and clip:GetHeight() == 181 and d.empty:IsVisible(),
        ("screenshot changed: %.2f / %.2f / %s"):format(f:GetHeight(), clip:GetHeight(), tostring(d.empty:IsVisible())))
    assert(not d.scroll:IsShown() and d.empty:GetText():find("Visit a banker"))
    checkTab(bank, "Bank", true)
    show.set(nil, true)
    local function fit(pull)
        for _, height in ipairs({ 137, 150, 156, 174, 198, 208, 285, 420, 570, 208 }) do
            f.bottom = f.top - height
            f:SetHeight(height)
            assert(f:GetHeight() == height and pull.topOffset + pull:GetHeight() <= height)
            seam(pull)
            if d.scroll:IsShown() then
                local found, empty = {}, false
                for step = 0, d.scroll.high do
                    d.scroll:SetValue(step)
                    checkBody()
                    for _, cell in ipairs(select(2, cells())) do
                        found[cell.snapshotItem.id] = true
                    end
                    if #select(3, cells()) == 1 then empty = true end
                end
                for id = 1001, 1137 do assert(found[id], "unreachable item " .. id) end
                assert(empty and d.access:GetText() == "Read only")
                d.scroll:SetValue(0)
            end
        end
    end
    fit(bank)
    player.bank = { items = many, total = 140, seen = 202 }
    host.Drawer:Render()
    fit(bank)
    recorded.bank = player.bank
    mouse(altTab)
    click(d.bank)
    fit(altTab)
    assert(d.money:IsVisible() and d.seen:IsVisible())
    recorded.bank = nil
    host.Drawer:Render()
    assert(d.empty:IsVisible() and d.empty:GetText():find("Visit a banker as this alt"))
    fit(altTab)
    assert(#writes == 4)
    mouse(altTab)
    player.bank, recorded.bank = prior, altPrior
    UIParent:SetSize(1920, 1080)
    f.left, f.right, f.top, f.bottom = 465, 895, 640, 200
    f:SetWidth(430)
    f:SetHeight(440)
    mouse(bank)
    seam(bank)
    assert(altTab.offset == 0 and altTab.topOffset == altTab.restY)
    assert(altTab:GetAlpha() == 0 and not altTab.canClick and not altTab.canHover)
    assert(bank:GetAlpha() == 1 and bank.canClick and bank.canHover)
    checkTab(bank, "Bank", true)
    checkTab(altTab, "Bank Alt", false)
    mouse(altTab)
    seam(altTab)
    checkTab(altTab, "Bank Alt", true)
    checkTab(bank, "Bank", false)
    mouse(altTab)
    assert(altTab.topOffset == altTab.restY and bank.topOffset == bank.restY)
    -- Recheck both pulls on every tick through a normal open and close.
    local bankY, altY = bank.restY, altTab.restY
    local function track(active, other)
        for i = 1, 15 do
            TestAdvance(.01)
            assert(bank.offset + bank:GetWidth() <= f.left and altTab.offset + altTab:GetWidth() <= f.left)
            assert(other.offset == 0 and active.canClick and active:GetAlpha() == 1)
            if active.offset > 0 then
                assert(not other.canClick and not other.canHover and other:GetFrameLevel() < d:GetFrameLevel())
                if active.offset >= other:GetWidth() then assert(other:GetAlpha() == 0) end
            else
                assert(other.canClick and other.canHover and other:GetAlpha() == 1)
            end
            assert(bank.topOffset == bankY and altTab.topOffset == altY)
            assert(select(5, bank:GetPoint()) == -bankY and select(5, altTab:GetPoint()) == -altY)
            if clip:IsShown() then
                assert(clip:GetWidth() > clip.overlap and clip:GetWidth() <= clip.span + clip.overlap)
                assert(clip.clipsChildren and clip.seam:IsVisible())
            end
        end
    end
    press(bank)
    track(bank, altTab)
    seam(bank)
    press(bank)
    track(bank, altTab)
    assert(not d:IsShown() and not clip:IsVisible() and not d.canClick)
    press(altTab)
    track(altTab, bank)
    seam(altTab)
    press(altTab)
    track(altTab, bank)
    assert(not clip:IsVisible() and not d.canClick)
    -- Even at small scales the unused tab stays behind the panel.
    UIParent:SetSize(800, 480)
    f.left, f.right, f.top, f.bottom = 340, 770, 474, 4
    f:SetHeight(470)
    mouse(altTab)
    assert(clip.travel and bank.offset == 0 and altTab.offset > 0 and bank:GetAlpha() == 0)
    assert(bank.offset + bank:GetWidth() < f.left and d:GetScale() < .95)
    assert(altTab.topOffset + altTab:GetHeight() <= d:GetHeight() * d:GetScale() - select(5, clip:GetPoint()))
    assert(bank.topOffset >= 0 and bank.topOffset + bank:GetHeight() + 2 == altTab.topOffset)
    mouse(altTab)
    UIParent:SetSize(1920, 1080)
    host:Set("scale", savedScale)
    f.bazClose.scripts.OnClick(f.bazClose)
    assert(not f:IsShown())
elseif case == "alt-again" then
    assert(show.get() and choose.get() == "" and host:Get("bankAlt") == me)
    OpenAllBags()
    assert(not BazBagsBankAltTab:IsShown())
    assert(player.bank.seen == 101 and BazBagsInventory[other].bank.items[1].id == 603)
    clock, TestMoney = 301, 123456
    TestFire("PLAYER_MONEY")
    assert(player.copper == 123456 and player.moneySeen == 301 and BazBagsInventory[other].copper == 700000)
    TestItem(0, 1, 555, 4)
    TestFire("BAG_UPDATE", 0)
    TestAdvance(.35)
    assert(player.bags.items[1].id == 555)
    -- A designated alt can still record a visit in the stock bank alone.
    use.set(nil, false)
    window:Hide()
    clock = 302
    stock()
    assert(not window:IsShown() and not host.Inventory.live and player.bank.seen == 302)
    assert(BankFrame:IsShown() and player.bank.items[1].id == 501 and #writes == 0)
    clock = 303
    TestItem(6, 2, 777, 4, { stackCount = 3 })
    TestFire("BAG_UPDATE", 6)
    TestFire("PLAYERBANKSLOTS_CHANGED", 2)
    TestAdvance(.1)
    assert(player.bank.seen == 303 and player.bank.items[1].id == 777 and player.bank.items[1].count == 3)
    assert(not window:IsShown() and BankFrame:IsShown() and not host.Inventory.live and #writes == 0)
    close()
    clock = 304 -- logout refreshes money and bags, never the bank
else
    assert(show.get() and choose.get() == other)
    ToggleAllBags()
    mouse(BazBagsBankAltTab)
    local d = BazBagsBankDrawer
    cached(555)
    assert(not BazBagsBankTab:IsShown() and BazBagsBankAltTab:IsVisible())
    assert(d.money:GetText():find("12g 34s 56c") and d.seen:GetText():find("stamp304"))
    click(d.bank)
    local snapshot = cached(777)
    assert(snapshot.Count:GetText() == 3 and not snapshot.inView and not snapshot.scripts.OnReceiveDrag and d.access:GetText() == "Read only")
    assert(d.seen:GetText():find("stamp303"))
    use.set(nil, true)
    mouse(BazBagsBankTab)
    cached(603)
    assert(#writes == 0 and reads == 0)
    host:Set("enabled", false)
    stock()
    assert(not window:IsShown() and not d:IsShown() and reads == 0 and TestStockBags == "opened")
    close()
    host:Set("enabled", true)
    TestFire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", types.GuildBanker)
    TestAdvance(.25)
    assert(not window:IsShown())
    OpenAllBags()
    assert(not d:IsShown())
    open, tabs = true, nil
    BankFrame:Show()
    TestFire("BANKFRAME_OPENED")
    TestAdvance(.05)
    assert(not d:IsShown(), "live view shown before tab data")
    assert(BankFrame:GetAlpha() == 1 and native.canClick)
    Enum.BagIndex.Characterbanktab = -2
    C_Bank.FetchMaxNumBankTabs = function() return 9 end
    C_Bank.FetchNextPurchasableBankTabData = function() return { tabCost = 500 } end
    tabs = { { ID = 6 }, { ID = 7 }, { ID = 9 } }
    TestAdvance(.35)
    assert(window:IsShown() and d:IsVisible() and BazBagsBankTab.SelectedTexture:IsShown() and d.access:GetText() == "Live")
    ToggleAllBags()
    ToggleAllBags()
    TestAdvance(.25)
    assert(d:IsVisible() and BazBagsBankTab.SelectedTexture:IsShown() and d.access:GetText() == "Live", "B did not restore the open bank")
    host:Set("enabled", false)
    assert(not d:IsVisible() and not host.Inventory.live and BankFrame:IsShown())
    host:Set("enabled", true)
    TestAdvance(.25)
    assert(d:IsVisible() and BazBagsBankTab.SelectedTexture:IsShown() and d.access:GetText() == "Live")
    assert(BankFrame:GetAlpha() == 0 and not native.canClick and not native.canHover and not native.wheel)
    local pickup
    function StaticPopup_Show() error("addon opened the protected purchase prompt") end
    function C_Bank.PurchaseBankTab() error("addon attempted a protected purchase") end
    local bags = d.bankBags
    host:Set("bankBagSlots", false)
    assert(not bags[2]:IsShown() and d.detail:IsVisible())
    host:Set("bankHints", false)
    assert(not d.detail:IsShown())
    host:Set("bankHints", true)
    host:Set("bankBagSlots", true)
    host:Set("bankPurchase", false)
    bags[4].scripts.OnClick(bags[4], "LeftButton")
    assert(d:IsVisible() and BankFrame:GetAlpha() == 0)
    host:Set("bankPurchase", true)
    assert(not bags[1] and bags[2]:IsVisible() and bags[3].icon:GetTexture() == 987 and bags[9]:IsVisible())
    assert(not bags[2].bankLock:IsShown() and not bags[3].bankLock:IsShown())
    for slot = 4, 9 do
        local button = bags[slot]
        assert(button.bankLock:IsVisible() and button.bankLock.atlas == "bankslot-icon-lock")
        assert(button.icon.atlas == "bank-frame-bag-slot-bg")
        assert(button:GetNormalTexture().atlas == "bank-frame-bag-slotframe")
    end
    function C_Container.PickupContainerItem(bag, slot) assert(bag == -2); pickup = slot end
    bags[2].scripts.OnReceiveDrag(bags[2])
    bags[5].scripts.OnClick(bags[5], "LeftButton")
    assert(pickup == 2 and BankFrame:GetAlpha() == 0)
    bags[4].scripts.OnClick(bags[4], "LeftButton")
    assert(BankFrame:IsShown() and BankFrame:GetAlpha() == 1 and native.canClick and native.canHover)
    assert(not d:IsVisible() and not window:IsShown() and not host.Inventory.live)
    TestFire("BAG_UPDATE_DELAYED")
    TestFire("BANKFRAME_OPENED")
    TestAdvance(.35)
    assert(BankFrame:GetAlpha() == 1 and not window:IsShown(), "refresh interrupted native purchase")
    -- Simulate Blizzard confirming the purchase and delivering the new slot.
    tabs[4] = { ID = 10 }
    C_Bank.FetchNumPurchasedBankTabs = function() return #tabs end
    TestBagSize[10] = 0
    TestFire("BANK_TABS_CHANGED")
    TestAdvance(.35)
    assert(BankFrame:GetAlpha() == 0 and not native.canClick and d:IsVisible())
    bags[4].scripts.OnClick(bags[4], "LeftButton")
    assert(pickup == 4)
    assert(not bags[4].bankLock:IsShown() and bags[5].bankLock:IsVisible())
    bags[5].scripts.OnClick(bags[5], "LeftButton")
    assert(BankFrame:GetAlpha() == 1 and not window:IsShown())
    -- Cancel in the native panel, then return with the normal bag key.
    ToggleAllBags()
    TestAdvance(.35)
    assert(d:IsVisible() and BankFrame:GetAlpha() == 0 and bags[5].bankLock:IsVisible())
    local template = C_XMLUtil.GetTemplateInfo
    C_XMLUtil.GetTemplateInfo = function(name)
        if name ~= "CamelotBankItemButtonTemplate" then return template(name) end
    end
    TestFire("BANK_TABS_CHANGED")
    TestAdvance(.1)
    assert(BazBagsBankTab.SelectedTexture:IsShown() and d.access:GetText() == "Read only" and BankFrame:IsShown())
    assert(d.seen:GetText():find("Last seen stamp400"))
    assert(BankFrame:GetAlpha() == 1 and native.canClick and native.canHover and native.wheel and not bags[2]:IsVisible())
    cached(601)
    C_XMLUtil.GetTemplateInfo = template
    TestFire("BANK_TABS_CHANGED")
    TestAdvance(.1)
    assert(BazBagsBankTab.SelectedTexture:IsShown() and d.access:GetText() == "Live")
    mouse(BazBagsBankTab)
    TestFire("BANKFRAME_OPENED")
    TestFire("BAG_UPDATE", 6)
    TestAdvance(.1)
    assert(not d:IsShown() and window:IsShown(), "duplicate event contradicted manual close")
    mouse(BazBagsBankTab)
    TestBags[6] = {}
    TestFire("BAG_UPDATE", 6)
    TestAdvance(.1)
    close()
    OpenAllBags()
    mouse(BazBagsBankTab)
    assert(not d.empty:IsShown() and select(3, cells())[1].count == 51 and player.bank.total == 51)
    assert(d.status:GetText():match(" - 51 Free$") and #select(3, cells()) == 1 and not d.money:IsShown())
    checkBody()
    assert(BankFrame:GetAlpha() == 1 and native.canClick)
    host:Set("bankSnapshot", false)
    host:Set("autoBank", false)
    assert(not BazBagsBankTab:IsShown())
    stock()
    assert(BazBagsBankTab:IsShown() and window:IsShown() and not d:IsVisible())
    mouse(BazBagsBankTab)
    assert(d:IsVisible() and d.access:GetText() == "Live")
    close()
    assert(not BazBagsBankTab:IsShown())
    host:Set("bankSnapshot", true)
    host:Set("autoBank", true)
    OpenAllBags()
    local balance = 123456
    function GetGuildBankMoney() return balance end
    guild = "Guild"
    local guildButton = BazBagsGuildBankTab
    local color = { GetRGB = function() return .25, .5, 1 end }
    local design
    C_GuildInfo = { GetGuildTabardInfo = function(unit) assert(unit == "player"); return design end }
    SetLargeGuildTabardTextures = SetLargeGuildTabardTextures or function(unit, emblem, bg, border, data)
        assert(unit == "player" and data == design and bg == guildButton.guildBackground and border == guildButton.guildBorder)
        bg:SetVertexColor(data.backgroundColor:GetRGB())
        border:SetVertexColor(data.borderColor:GetRGB())
        emblem:SetWidth(emblem:GetHeight() * 7 / 8)
        emblem:SetVertexColor(data.emblemColor:GetRGB())
    end
    GuildBankFrame = CreateFrame("Frame", nil, UIParent)
    GuildBankFrame:Show()
    TestFire("PLAYER_GUILD_UPDATE")
    assert(guildButton.pullArt:IsShown())
    design = { emblemFileID = 10, emblemStyle = 0, backgroundColor = color, borderColor = color, emblemColor = color }
    TestFire("GUILDTABARD_UPDATE")
    local emblem = guildButton.guildEmblem
    assert(emblem:IsShown() and emblem.vertex[1] == emblem.vertex[2] and emblem.vertex[2] == emblem.vertex[3] and not guildButton.pullArt:IsShown())
    local bg, border = guildButton.guildBackground, guildButton.guildBorder
    assert(bg.atlas == "communities-guildbanner-background" and border.atlas == "communities-guildbanner-border")
    assert(bg:IsShown() and border:IsShown() and bg.vertex[1] == bg.vertex[2] and border.vertex[2] == border.vertex[3])
    local scale = bg:GetHeight() / 51
    assert(bg:GetWidth() == border:GetWidth() and bg:GetHeight() == border:GetHeight())
    assert(bg:GetWidth() < guildButton:GetWidth() and bg:GetHeight() < guildButton:GetHeight())
    for _, layer in ipairs({ bg, border }) do
        local _, anchor, _, x, y = layer:GetPoint()
        assert(anchor == guildButton.Icon and math.abs(x + 1.5 * scale - 1) < .001 and math.abs(y + 3 * scale) < .001)
    end
    assert(select(2, emblem:GetPoint()) == bg and math.abs(select(5, emblem:GetPoint()) - 5.5 * scale) < .001)
    assert(math.abs(emblem:GetHeight() - 42 * scale) < .001 and emblem:GetWidth() == emblem:GetHeight() * 7 / 8)
    design = nil
    TestFire("GUILDTABARD_UPDATE")
    assert(guildButton.pullArt:IsShown() and not emblem:IsShown() and not bg:IsShown() and not border:IsShown())
    design = { emblemFileID = 11, emblemStyle = 17, backgroundColor = color, borderColor = color, emblemColor = color }
    TestFire("PLAYER_GUILD_UPDATE")
    assert(emblem == guildButton.guildEmblem and emblem:IsShown() and not guildButton.pullArt:IsShown())
    TestFire("GUILDBANKBAGSLOTS_CHANGED")
    guildPage = 2
    TestFire("GUILDBANKBAGSLOTS_CHANGED")
    GuildBankFrame:Hide()
    mouse(BazBagsGuildBankTab)
    assert(d.money:IsVisible() and d.money:GetText() == "12g 34s 56c")
    assert(d.seen:GetText() == "Last seen stamp400")
    assert(d.seen:GetPoint() == "BOTTOMLEFT" and d.money:GetPoint() == "BOTTOMRIGHT")
    assert(select(5, d.seen:GetPoint()) == 12 and select(5, d.money:GetPoint()) == 10)
    assert(d.money:GetWidth() + d.seen:GetWidth() + 8 <= d:GetWidth() - 32)
    assert(d.guildCycle:IsVisible() and d.detail:GetText() == "Page 1" and d.access:GetText() == "Read only")
    local gridHeight = d.inset:GetHeight()
    for _, key in ipairs({"guildMoney","showTimestamps","accessLabel","guildBanner","tabSelection","tabHover"}) do host:Set(key,false) end
    assert(not d.money:IsShown() and not d.seen:IsShown() and not d.access:IsShown())
    assert(d.inset:GetHeight() > gridHeight and guildButton.pullArt:IsShown() and not emblem:IsShown())
    assert(guildButton.HighlightTexture:GetAlpha() == 0 and guildButton.SelectedTexture:GetAlpha() == 0)
    for _, key in ipairs({"guildMoney","showTimestamps","accessLabel","guildBanner","tabSelection","tabHover"}) do host:Set(key,true) end
    host:Set("showGuildBank", false)
    assert(not guildButton:IsShown() and not d:IsVisible())
    host:Set("showGuildBank", true)
    host:Set("animateDrawers", false)
    host.Drawer:Open("guild")
    assert(d:IsVisible() and d.money:IsShown() and d.seen:IsShown())
    host:Set("animateDrawers", true)
    d.guildCycle.scripts.OnClick()
    assert(d.detail:GetText() == "Page 2")
    GuildBankFrame:Show()
    assert(d.money:GetText() == "12g 34s 56c")
    balance, clock = 0, 401
    TestFire("GUILDBANK_UPDATE_MONEY")
    assert(d.money:GetText() == "0g 0s 0c" and d.seen:GetText() == "Last seen stamp400")
    assert(d.seen:GetText():find("stamp400"))
    balance, clock = nil, 402
    TestFire("GUILDBANK_UPDATE_MONEY")
    assert(d.seen:GetText() == "Last seen stamp400")
    canView = false
    TestFire("GUILDBANK_UPDATE_TABS")
    assert(not d.guildCycle:IsVisible() and d.detail:GetText() == "Page 1")
    guild = "Another Guild"
    design.emblemColor = { GetRGB = function() return 1, .75, 0 end }
    design.backgroundColor = { GetRGB = function() return 0, .35, .8 end }
    TestFire("PLAYER_GUILD_UPDATE")
    assert(bg.vertex[2] == .35 and emblem.vertex[2] == .75 and not host.Inventory:GuildTabs() and d.empty:IsShown())
    assert(d.money:GetText() == "Balance unknown" and d.seen:GetText() == "")
    -- Membership can change before the cached guild name clears.
    function IsInGuild() return false end
    TestFire("PLAYER_GUILD_UPDATE")
    assert(not guildButton:IsShown() and not d:IsVisible())
    guild = nil
    TestFire("PLAYER_GUILD_UPDATE")
    assert(not BazBagsGuildBankTab:IsShown() and not d:IsVisible())
    host:ResetSettings()
    assert(not BazBagsBankAltTab:IsShown() and BazBagsInventory[other].copper == 123456)
end
print("bank tests passed (" .. case .. ")")
