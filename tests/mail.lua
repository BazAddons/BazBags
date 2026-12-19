-- Drive the native mailbox buttons, including late loading and reopen.
-- No outgoing mail or inventory changes are allowed in this fixture.
local case = ...
MAIL_TO_LABEL, SENDMAIL = "To:", "Send Mail"
local host, make = BazBags, CreateFrame
host.AddToSettings = function() end
local me, alt = "Player-7-ABC00001", "Player-7-0686D330"
local limited, cost, attachments, notices = false, 0, {}, {}
local player = case == "self" and alt or me
local friendTabs, writes, nativeChanges = 0, 0, 0
Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = " " } }
function UnitNameUnmodified()
    if player == alt then return "Fobbit", "Mcloot" end
    return "Main", "Mage"
end
function UnitGUID() return player end
local home = ""
function GetRealmName() return home end
function time() return 810 end
function date() return "today" end
NameUtil = NameUtil or { GetFullNameWithoutRealm = function(a,b) return a .. " " .. b end }
function host:Print(text) notices[#notices + 1] = text end
BazBagsDB = { showBankAlt = true, useBank = false, bankAlt = alt }
BazBagsInventory = { [alt] = { label = "Fobbit Mcloot - 0686D330", copper = 713 } }
if case == "empty" then BazBagsDB.bankAlt, BazBagsInventory[alt] = "", nil end
function GameTooltip:AddLine(text) self.help = text end
local function forbidden() error("unexpected mail or item action") end
SendMail, SendMailFrame_SendMail, SetSendMailMoney, SetSendMailCOD = forbidden, forbidden, forbidden, forbidden
ClickSendMailItemButton, MoneyInputFrame_SetCopper, PickupContainerItem = forbidden, forbidden, forbidden
C_Container.UseContainerItem, C_Container.PickupContainerItem = forbidden, forbidden

-- Client calls used by the stock handler, including all 12 send slots.
ATTACHMENTS_MAX_SEND, ATTACHMENTS_MAX = ATTACHMENTS_MAX_SEND or 12, ATTACHMENTS_MAX or 16
assert(ATTACHMENTS_MAX_SEND == 12)
local function checked(b)
    function b:SetChecked(v) self.checked = v end
    function b:GetChecked() return self.checked end
    return b
end
function HasSendMailItem(i) assert(i >= 1 and i <= 12); return attachments[i] ~= nil end
function GetSendMailItem(i) return attachments[i], 12, 3, 1, 2 end
function GetSendMailPrice() return 10 end
function MoneyInputFrame_GetCopper(frame) assert(frame == SendMailMoney); return cost end
function SetMoneyFrameColor() end
function MoneyFrame_Update() end
function ShowUIPanel(p) p:Show() end
function HideUIPanel(p) p:Hide() end
function IsInGuild() return false end
function ButtonFrameTemplate_ShowButtonBar() end
function ButtonFrameTemplate_HideButtonBar() end
function SetSendMailShowing(active) nativeChanges = nativeChanges + 1 end
function CloseMail() end
function GameLimitedMode_IsActive() return limited end
InputUtil = { IsGamepadUIEnabled = function() return false end }
C_ChatInfo = { PerformEmote = function() end }
C_Mail = { IsCODEnabled = function() return true end }
GRAY_FONT_COLOR, NORMAL_FONT_COLOR = {}, {}
floor, min = math.floor, math.min
function CreateFrame(kind, name, parent, template)
    local b = make(kind, name, parent, template)
    if template == "FriendsFrameTabTemplate" then
        friendTabs = friendTabs + 1
        -- ParentArray from PanelTabButtonTemplate.
        parent.Tabs = rawget(parent, "Tabs") or {}
        table.insert(parent.Tabs, b)
        b.Text = b:CreateFontString()
        for _, key in ipairs({ "Left", "Middle", "Right", "LeftActive", "MiddleActive", "RightActive" }) do
            b[key] = b:CreateTexture()
            b[key]:SetWidth(32)
        end
        b:SetSize(10,32)
        function b:SetText(t) self.Text:SetText(t) end
        function b:GetText() return self.Text:GetText() end
    end
    return b
end
if not PanelTemplates_TabResize then
    function PanelTemplates_TabResize(tab) tab:SetWidth(math.max(tab.Text:GetStringWidth()+20,64)) end
end
if not MailFrameTab_OnClick then
    function MailFrameTab_OnClick(_, id)
        MailFrame.selectedTab = id
        if MailFrame.activeSubFrame then MailFrame.activeSubFrame:Hide() end
        MailFrame.activeSubFrame = id == 1 and InboxFrame or SendMailFrame
        if id == 2 then SendMailFrame.sendMode = "send" end
        SetSendMailShowing(id == 2)
        MailFrame.activeSubFrame:Show()
    end
    function MailFrame_Show()
        MailFrame:Show()
        OpenAllBags(MailFrame)
        MailFrameTab_OnClick(nil, 1)
    end
    MailMixin = { OnHide = function()
        SendMailBodyEditBox:SetText("")
        SendMailNameEditBox:SetText("")
        SendMailSubjectEditBox:SetText("")
    end }
end
local function install()
    MailFrame = CreateFrame("Frame", "MailFrame", UIParent)
    MailFrame:Hide()
    MailFrame:SetWidth(338)
    MailFrame.GetFocusFrameGlow = false -- no optional gamepad glow in this fixture
    function MailFrame:RefreshInbox() end
    for i, label in ipairs({ "Inbox", "Send Mail" }) do
        local b = CreateFrame("Button", "MailFrameTab" .. i, MailFrame, "FriendsFrameTabTemplate")
        b:SetID(i)
        b:SetText(label)
        PanelTemplates_TabResize(b)
        b:SetScript("OnClick", _G["TestMailTab"..i] or function(self) MailFrameTab_OnClick(self,self:GetID()) end)
    end
    if TestMailTab1 then PanelTemplates_SetNumTabs(MailFrame, 2) else MailFrame.numTabs = 2 end
    MailFrame:SetScript("OnHide", MailMixin.OnHide)
    for _, n in ipairs({ "OpenMailFrame", "MailFrameInset", "InboxFrame", "SendMailFrame" }) do
        CreateFrame("Frame", n, MailFrame)
    end
    OpenMailFrame:Hide()
    SendMailFrame:Hide()
    SendMailFrame:SetWidth(330)
    SendMailFrame:SetScript("OnHide", function() cost = 0 end)
    SendMailFrame.SendMailAttachments = {}
    for i=1, ATTACHMENTS_MAX do
        local b = CreateFrame("Button", "SendMailAttachment" .. i, SendMailFrame)
        b:SetSize(37,37)
        function b:IsEnabled() return not self.disabled end
        b:SetShown(i<=7)
        table.insert(SendMailFrame.SendMailAttachments, b)
    end
    for _, n in ipairs({ "SendMailMoney", "SendMailMoneyText", "SendMailCODButtonText",
        "SendMailScrollFrame", "SendMailScrollChildFrame", "SendMailHorizontalBarLeft2", "SendStationeryBackgroundLeft",
        "SendStationeryBackgroundRight", "SendMailFrameLockSendMail", "SendMailMailButton" }) do
        CreateFrame("Frame", n, SendMailFrame)
    end
    SendMailMailButton:SetScript("OnClick", forbidden)
    SendMailFrameLockSendMail:Hide()
    checked(CreateFrame("CheckButton", "SendMailCODButton", SendMailFrame))
    checked(CreateFrame("CheckButton", "SendMailSendMoneyButton", SendMailFrame))
    SendMailSendMoneyButton:SetChecked(true)
    for _, n in ipairs({ "SendMailNameEditBox", "SendMailSubjectEditBox", "SendMailBodyEditBox" }) do
        local box = CreateFrame("EditBox", n, SendMailFrame)
        box.text = ""
        function box:SetText(value)
            if self == SendMailNameEditBox and value ~= "" then writes = writes + 1 end
            self.text = value
            if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self, false) end
            if SendMailFrame_CanSend then SendMailFrame_CanSend() end
        end
        function box:SetFocus() self.focus = true end
    end
end
if case ~= "late" then install() end
TestFire("ADDON_LOADED","BazBags")
TestFire("PLAYER_LOGIN")
TestFire("PLAYER_ENTERING_WORLD")
if case == "late" then
    TestFire("ADDON_LOADED", "Unrelated")
    assert(not BazBagsMailToBankAlt)
    install()
    TestFire("ADDON_LOADED", "Blizzard_MailFrame")
end
local general = host._optionsTables["BazBags-General"].func().args
local bank = host._optionsTables["BazBags-Bank"].func().args
local to, subject, body = SendMailNameEditBox, SendMailSubjectEditBox, SendMailBodyEditBox
local inboxClick, sendClick = MailFrameTab1.scripts.OnClick, MailFrameTab2.scripts.OnClick
local function hidden()
    local t = BazBagsMailToBankAlt
    assert(not t or (not t:IsShown() and not t.canClick and not t.recipient))
end
local function mailbox()
    assert(MailFrame.numTabs == 2 and #MailFrame.Tabs == 2 and not MailFrameTab3)
    assert(MailFrameTab1.scripts.OnClick == inboxClick and MailFrameTab2.scripts.OnClick == sendClick)
end
hidden()
MailFrame_Show()
mailbox()
assert(InboxFrame:IsVisible() and to:GetText() == "" and writes == 0)
if case == "empty" then
    assert(not host.Inventory:Alt() and friendTabs == 2)
    hidden()
    assert(not BazBagsMailToBankAlt)
    bank.showBankAlt.set(nil, false)
    BazBagsInventory[alt] = { label = "Fobbit Mcloot - East" }
    bank.bankAlt.set(nil, alt)
    hidden()
    bank.showBankAlt.set(nil, true)
    hidden() -- explicit other realm with an unresolved player realm
    home = "East"
    TestFire("UNIT_NAME_UPDATE", "player")
    assert(BazBagsMailToBankAlt and BazBagsMailToBankAlt:IsVisible())
    local t = BazBagsMailToBankAlt
    t.scripts.OnClick(t, "LeftButton")
    assert(to.text == "Fobbit Mcloot" and writes == 1)
    bank.bankAlt.set(nil, "")
    hidden()
    assert(to.text == "Fobbit Mcloot" and writes == 1)
    print("mailbox hidden without a bank alt and matched realm passed")
    return
end
if case == "self" then
    assert(host.Inventory:IsBankAlt())
    hidden()
    assert(friendTabs == 2)
    print("mailbox hidden on bank alt passed")
    return
end
local tab = assert(BazBagsMailToBankAlt)
local function click(button) tab.scripts.OnClick(tab, button or "LeftButton") end
local function visible()
    assert(tab:IsVisible() and tab.canClick and tab:GetText()=="Mail to Bank Alt")
    assert(tab.recipient=="Fobbit Mcloot" and tab.Middle:IsShown() and not tab.MiddleActive:IsShown())
    local pt, anchor, dest, x, y = tab:GetParent():GetPoint()
    assert(pt=="TOPLEFT" and anchor==MailFrameTab2 and dest=="TOPRIGHT" and x==3 and y==0)
    assert(tab:GetWidth() >= tab.Text:GetStringWidth()+20)
    assert(14 + MailFrameTab1:GetWidth()+MailFrameTab2:GetWidth()+6+tab:GetWidth() <= MailFrame:GetWidth())
    mailbox()
end
visible()
bank.mailToAlt.set(nil, false)
hidden()
assert(bank.showBankAlt.get())
bank.mailToAlt.set(nil, true)
visible()
click("RightButton")
assert(writes == 0 and InboxFrame:IsVisible())
tab.scripts.OnEnter(tab)
assert(GameTooltip.help:find("Fobbit Mcloot") and not GameTooltip.help:find("0686D330"))
bank.showBankAlt.set(nil,false)
hidden()
click()
assert(writes == 0 and not GameTooltip:IsShown())
bank.showBankAlt.set(nil,true)
bank.bankAlt.set(nil,"")
hidden()
bank.bankAlt.set(nil,"Player-9-unknown")
hidden()
bank.bankAlt.set(nil,me)
hidden()
bank.bankAlt.set(nil,alt)
visible()
general.enabled.set(nil,false)
hidden()
general.enabled.set(nil,true)
visible()
limited = true
MailFrameTab2:Hide()
hidden()
limited = false
MailFrameTab2:Show()
visible()
local record = BazBagsInventory[alt]
for _, bad in ipairs({ " ", "Player-7-0686D330", "0686D330", "|cfff00", "Main Mage", "Other - Foreign", "Fobbit  Mcloot", "Too Many Words", string.rep("x", 78) }) do
    record.label = bad
    host.Hooks:UpdateMailTab()
    hidden()
end
record.label = "Fobbit Mcloot"
BazBagsInventory.other = { label = "Fobbit Mcloot - Elsewhere" }
host.Hooks:UpdateMailTab()
hidden()
BazBagsInventory.other = nil
host.Hooks:UpdateMailTab()
visible()
local function clear()
    to.text, subject.text, body.text = "", "", ""
    SendMailCODButton:SetChecked(false)
    SendMailFrameLockSendMail:Hide()
    SendMailFrame.sendMode = "send"
    attachments, cost = {}, 0
end
local function preserve()
    local first, title, message, copper = to.text, subject.text, body.text, cost
    local count, switches, letters = writes, nativeChanges, #notices
    click()
    assert(first==to.text and title==subject.text and body.text==message and cost==copper)
    assert(count==writes and switches==nativeChanges and #notices==letters+1)
    assert(notices[#notices]:find("draft"))
    clear()
end
-- Even hidden drafts stay out of the native handler, which may change them.
to.text = "Other Character"; preserve()
subject.text = "Keep this"; preserve()
body.text = " "; preserve()
cost = 80102; preserve()
attachments[12] = "Last slot"; preserve()
SendMailCODButton:SetChecked(true); preserve()
SendMailFrameLockSendMail:Show(); preserve()
assert(InboxFrame:IsVisible() and writes==0)
-- A second addon restores content during the native transition.
SendMailFrame:SetScript("OnShow", function() to.text="Restored";subject.text="Saved subject" end)
click()
assert(to.text=="Restored" and subject.text=="Saved subject" and writes==0)
SendMailFrame:SetScript("OnShow",nil)
clear()
inboxClick(MailFrameTab1)
click()
assert(MailFrame.selectedTab==2 and SendMailFrame:IsVisible() and to.text=="Fobbit Mcloot" and subject.focus)
assert(writes==1 and body.text=="" and subject.text=="" and cost==0 and not next(attachments))
local function selected()
    assert(tab.MiddleActive:IsShown() and not MailFrameTab2.MiddleActive:IsShown())
    assert(MailFrame.title == "Mail to Bank Alt" and tab.address:IsVisible())
    assert(tab.address.label:GetText():find(to.text) and not to:IsShown())
    assert(not SendMailCODButton:IsShown() and not SendMailSendMoneyButton:IsShown())
    assert(tab.returnButton:IsVisible())
    assert(tab.parcel:IsVisible() and not SendMailScrollFrame:IsShown())
    assert(tab.address:GetWidth() == 142)
    for i, art in ipairs(tab.slots) do
        local b = SendMailFrame.SendMailAttachments[i]
        local _, _, _, x, y = b:GetPoint()
        assert(b:IsVisible() and b:IsEnabled() and b:GetAlpha()==0 and art:IsVisible())
        assert(x == 19 + (i-1)%6*51 and y == (i<=6 and 184 or 133))
        assert(art.icon.atlas == "bags-item-slot64")
    end
end
selected()
host.Hooks:UpdateMailTab()
selected()
assert(tab.parcel.count:GetText()=="0 of 12 attachments")
subject:SetText("Crafting supplies")
local function refresh()
    if SendMailFrame_Update then SendMailFrame_Update() end
    TestFire("MAIL_SEND_INFO_UPDATE")
    assert(subject:GetText()=="Crafting supplies")
end
for i=1,12 do attachments[i]="Item" end
refresh()
assert(tab.parcel.count:GetText()=="12 of 12 attachments")
assert(tab.slots[12].icon.texture==3 and tab.slots[12].quality==2)
attachments = {}
refresh()
selected()
local last = nativeChanges
click()
assert(writes==1 and nativeChanges==last)
attachments[1], cost, subject.text = "Boots", 42, "Keep"
click()
assert(attachments[1] and cost==42 and subject.text=="Keep" and nativeChanges==last and writes==1)
tab.returnButton.scripts.OnClick(tab.returnButton)
assert(MailFrame.title == SENDMAIL and MailFrameTab2.MiddleActive:IsShown())
assert(SendMailScrollFrame:IsVisible() and body.text=="")
for i, art in ipairs(tab.slots) do
    local b = SendMailFrame.SendMailAttachments[i]
    assert(not art:IsShown() and b:GetAlpha()==1 and b:IsShown()==(i<=7) and b:IsEnabled())
end
assert(to:IsVisible() and SendMailCODButton:IsShown() and SendMailSendMoneyButton:IsShown())
assert(not tab.address:IsShown() and not tab.returnButton:IsShown())
assert(attachments[1] and cost==42 and subject.text=="Keep" and nativeChanges==last)
to.text="Chosen";preserve()
cost=42;preserve()
SendMailFrame.sendMode="reply";preserve()
click()
assert(writes==2 and nativeChanges==last and to.text=="Fobbit Mcloot")
MailFrame:Hide()
hidden()
click()
assert(writes==2 and to.text=="")
TestFire("ADDON_LOADED","Blizzard_MailFrame")
MailFrame_Show()
visible()
assert(writes==2 and to.text=="" and friendTabs==3 and InboxFrame:IsVisible())
sendClick(MailFrameTab2)
assert(to.text=="" and SendMailFrame:IsVisible())
inboxClick(MailFrameTab1)
mailbox()
click()
assert(writes==3 and to.text=="Fobbit Mcloot")
record.label="Renamed Alt"
local prev = nativeChanges
click()
assert(tab.recipient=="Renamed Alt" and nativeChanges==prev and to.text=="Fobbit Mcloot")
click()
assert(to.text=="Fobbit Mcloot")
MailFrame:Hide()
hidden()
record.label="Fobbit Mcloot"
MailFrame_Show()
click()
selected()
to:SetText("") -- native reset after a successful send
assert(to:IsShown() and not tab.address:IsShown() and MailFrameTab2.MiddleActive:IsShown())
click()
selected()
inboxClick(MailFrameTab1)
assert(to:IsShown() and not tab.address:IsShown() and not tab.MiddleActive:IsShown())
click()
selected()
bank.mailToAlt.set(nil,false)
hidden()
assert(to:IsShown() and SendMailCODButton:IsShown() and MailFrame.title==SENDMAIL)
print("bank alt mail page and draft protection passed ("..case..")")
