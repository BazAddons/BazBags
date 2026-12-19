-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- Blizzard selects the active bank type after OpenAllBags returns.
-- Replacing any global in that call tree can taint the value used by the
-- protected purchase. Observe the originals only through secure post-hooks.
---------------------------------------------------------------------------
local host = BazBags
local Window = host.Window
local Hooks = {}
host.Hooks = Hooks
local installed, pending = false, nil

local function Display(toggle)
    if not host:Get("enabled") then return end
    -- Leave CloseAllBags and its FRAME_THAT_OPENED_BAGS bookkeeping to
    -- Blizzard. Close only the stock inventory windows opened by the call.
    CloseBackpack()
    for id = 1, NUM_TOTAL_BAG_FRAMES do
        if IsBagOpen(id) then CloseBag(id) end
    end
    if KEYRING_CONTAINER and C_ActionBar and C_ActionBar.ShouldShowKeyring
        and C_ActionBar.ShouldShowKeyring() and IsBagOpen(KEYRING_CONTAINER) then
        CloseBag(KEYRING_CONTAINER)
    end
    if toggle == "suppress" then return end
    if toggle then Window:Toggle() else Window:Show() end
end

-- OpenBackpack can call ToggleBackpack -> ToggleBag, or OpenBag. Let
-- the outermost call decide whether the user asked to open or toggle.
local function Defer(toggle)
    if not host:Get("enabled") then return end
    if pending then
        pending.toggle = toggle
        return
    end
    local request = { toggle = toggle }
    pending = request
    C_Timer.After(0, function()
        if pending ~= request then return end
        pending = nil
        Display(request.toggle)
    end)
end

function Hooks:Claim()
    if not host:IsReady() then return end
    if not host:Get("enabled") then
        pending = nil
        Window:Hide()
        return
    end
    if installed then return end
    installed = true
    hooksecurefunc("OpenBag", function() Defer(false) end)
    hooksecurefunc("OpenBackpack", function() Defer(false) end)
    hooksecurefunc("ToggleBag", function() Defer(true) end)
    hooksecurefunc("ToggleBackpack", function() Defer(true) end)
    hooksecurefunc("ToggleAllBags", function()
        pending = nil
        Display(true)
    end)
    hooksecurefunc("OpenAllBags", function(opener)
        pending = nil
        if BankFrame and opener == BankFrame then
            if host:Get("useBank") then Defer(false) end
        elseif opener and ((opener == MerchantFrame and not host:Get("autoVendor"))
            or (opener == MailFrame and not host:Get("autoMail"))) then
            Display("suppress")
        else
            Display(false)
        end
    end)
end

local closer = CreateFrame("Frame")
for _, event in ipairs({ "MERCHANT_CLOSED", "BANKFRAME_CLOSED", "MAIL_CLOSED", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" }) do
    pcall(closer.RegisterEvent, closer, event)
end
closer:SetScript("OnEvent", function(_, event, kind)
    if not host:Get("enabled") then return end
    pending = nil
    if not host:Get("autoClose") then return end
    local types = Enum.PlayerInteractionType
    if not host:Get("useBank") and (event == "BANKFRAME_CLOSED"
        or (event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" and kind and types
            and (kind == types.Banker or kind == types.CharacterBanker or kind == types.AccountBanker))) then return end
    Window:Hide()
end)

---------------------------------------------------------------------------
-- A dedicated view of the native Send Mail form. Its own parent keeps the
-- template's parentArray="Tabs" out of MailFrame's two-tab controller.
---------------------------------------------------------------------------
local mailTab, bound

local function Recipient()
    if not host:Get("mailToAlt") then return end
    if not bound or not MailFrame:IsVisible() or not MailFrameTab2:IsVisible() or MailFrameTab2.isDisabled
        or (GameLimitedMode_IsActive and GameLimitedMode_IsActive()) then return end
    if not (MailFrameTab_OnClick and SendMailFrame and SendMailNameEditBox and SendMailSubjectEditBox
        and SendMailBodyEditBox and SendMailCODButton and SendMailSendMoneyButton
        and SendMailMoney and MoneyInputFrame_GetCopper and HasSendMailItem
        and ATTACHMENTS_MAX_SEND and ATTACHMENTS_MAX_SEND > 0) then return end
    return host.Inventory:MailRecipient()
end

-- Check before switching tabs: the native handler updates the subject,
-- changes reply mode and hides the previous panel (which can reset money).
local function DraftIsClear(name)
    local to = SendMailNameEditBox:GetText()
    if (to ~= "" and to ~= name) or SendMailSubjectEditBox:GetText() ~= "" or SendMailBodyEditBox:GetText() ~= ""
        or (SendMailFrame:IsVisible() and SendMailFrame.sendMode == "reply")
        or (SendMailFrameLockSendMail and SendMailFrameLockSendMail:IsShown())
        or (SendMailCODButton and SendMailCODButton:GetChecked())
        or MoneyInputFrame_GetCopper(SendMailMoney) ~= 0 then return false end
    for i = 1, ATTACHMENTS_MAX_SEND do
        if HasSendMailItem(i) then return false end
    end
    return true
end

local function DraftNotice()
    host:Print("Your draft is unchanged. Finish or clear it under Send Mail before using Mail to Bank Alt.")
end

local activeName

-- Keep the original mail buttons as the hit targets. The bag buttons
-- underneath only draw the slot, item, quality border and stack count.
local function LayoutAttachments()
    if not activeName then return end
    local tab = mailTab
    local pitch = 51
    local rows = math.ceil(ATTACHMENTS_MAX_SEND / 6)
    local left = (SendMailFrame:GetWidth() - 5 * pitch - SendMailAttachment1:GetWidth()) / 2
    tab.divider = { SendMailHorizontalBarLeft2:GetPoint(SendMailHorizontalBarLeft2:GetNumPoints()) }
    SendMailHorizontalBarLeft2:ClearAllPoints()
    SendMailHorizontalBarLeft2:SetPoint("TOPLEFT", SendMailFrame, "BOTTOMLEFT", 2, 103 + rows * pitch)
    for i, art in ipairs(tab.slots) do
        local button = SendMailFrame.SendMailAttachments[i]
        art.wasShown = button:IsShown()
        if art.wasShown then art.anchor = { button:GetPoint(button:GetNumPoints()) } end
        local col, row = (i - 1) % 6, math.floor((i - 1) / 6)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", SendMailFrame, "BOTTOMLEFT", left + col * pitch, 82 + (rows - row) * pitch)
        button:SetAlpha(0)
        button:Show()
        art:Show()
    end
end

local function RestoreAttachments(tab)
    SendMailHorizontalBarLeft2:ClearAllPoints()
    if tab.divider[1] then SendMailHorizontalBarLeft2:SetPoint(unpack(tab.divider)) end
    for i, art in ipairs(tab.slots) do
        local button = SendMailFrame.SendMailAttachments[i]
        art:Hide()
        art:UnlockHighlight()
        button:ClearAllPoints()
        if art.anchor[1] then button:SetPoint(unpack(art.anchor)) end
        button:SetAlpha(art.originalAlpha)
        button:SetShown(art.wasShown)
    end
end

local function LeaveAltMail()
    if not activeName then return end
    activeName = nil
    RestoreAttachments(mailTab)
    if GameTooltip:IsOwned(mailTab.address) then GameTooltip:Hide() end
    mailTab.address:Hide()
    mailTab.parcel:Hide()
    SendMailScrollFrame:Show()
    mailTab.returnButton:Hide()
    SendMailNameEditBox:Show()
    SendMailCODButton:SetShown(mailTab.showCOD)
    SendMailSendMoneyButton:SetShown(mailTab.showMoney)
    PanelTemplates_DeselectTab(mailTab)
    if MailFrame.selectedTab == 2 then
        PanelTemplates_SelectTab(MailFrameTab2)
        MailFrame:SetTitle(SENDMAIL)
    end
end

local function UpdateParcel()
    if not activeName then return end
    local count = 0
    for i, art in ipairs(mailTab.slots) do
        local id, texture, stack, quality
        if HasSendMailItem(i) then
            local name
            name, id, texture, stack, quality = GetSendMailItem(i)
            texture = texture or 134400
            count = count + 1
        end
        Window.PaintSlot(art, texture, quality, id, stack or 0)
    end
    local parcel = mailTab.parcel
    for i, segment in ipairs(parcel.segments) do
        if i <= count then segment:SetColorTexture(1, .73, .16, 1)
        else segment:SetColorTexture(.29, .24, .17, 1) end
    end
    parcel.count:SetText(count .. " of " .. ATTACHMENTS_MAX_SEND .. " attachments")
    parcel.hint:SetText(count == 0 and "Right-click items in your bags to attach them.\nFor gold only, enter a subject and amount."
        or count == ATTACHMENTS_MAX_SEND and "This parcel is full. Check the recipient and postage before sending."
        or "Right-click an attachment to remove it.")
end

local function CreateParcel(tab)
    tab.slots = {}
    for i = 1, ATTACHMENTS_MAX_SEND do
        local button = SendMailFrame.SendMailAttachments[i]
        local art = CreateFrame("ItemButton", nil, SendMailFrame)
        art.emptyBackgroundAtlas = "bags-item-slot64"
        art:EnableMouse(false)
        art:SetAllPoints(button)
        art:Hide()
        button:HookScript("OnEnter", function() if activeName then art:LockHighlight() end end)
        button:HookScript("OnLeave", function() art:UnlockHighlight() end)
        tab.slots[i] = art
    end
    -- Forever rewrites the native anchors and collapses row two on updates.
    if SendMailFrame_Update then hooksecurefunc("SendMailFrame_Update", LayoutAttachments) end
    local parcel = CreateFrame("Frame", nil, SendMailFrame, "InsetFrameTemplate")
    tab.parcel = parcel
    parcel:SetPoint("TOPLEFT", SendMailScrollFrame, "TOPLEFT")
    parcel:SetPoint("BOTTOMRIGHT", SendMailHorizontalBarLeft2, "TOPLEFT", 320, -6)
    local icon = parcel:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\AddOns\\BazBags\\Skin\\Assets\\BankAlt.tga")
    icon:SetSize(44, 44)
    icon:SetPoint("CENTER", parcel, "CENTER", 0, 38)
    parcel.count = parcel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    parcel.count:SetPoint("CENTER", parcel, "CENTER", 0, 2)
    parcel.segments = {}
    local step = 228 / ATTACHMENTS_MAX_SEND
    for i = 1, ATTACHMENTS_MAX_SEND do
        local segment = parcel:CreateTexture(nil, "ARTWORK")
        segment:SetSize(step - 2, 5)
        segment:SetPoint("LEFT", parcel, "CENTER", -113 + (i - 1) * step, -15)
        parcel.segments[i] = segment
    end
    parcel.hint = parcel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    parcel.hint:SetWidth(282)
    parcel.hint:SetPoint("TOP", parcel, "CENTER", 0, -30)
    parcel:RegisterEvent("MAIL_SEND_INFO_UPDATE")
    parcel:SetScript("OnEvent", UpdateParcel)
    parcel:Hide()
end

local function CreateAltView(tab)
    CreateParcel(tab)
    local address = CreateFrame("Frame", nil, SendMailFrame)
    tab.address = address
    address:SetPoint("RIGHT", SendMailNameEditBox, "RIGHT", 6, 0)
    address:SetSize(142, 24)
    address:EnableMouse(true)
    address.label = address:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    address.label:SetAllPoints()
    address.label:SetJustifyH("LEFT")
    address.label:SetWordWrap(false)
    address:SetScript("OnEnter", function(self)
        if not activeName then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(activeName)
        GameTooltip:AddLine("Bank alt selected in BazBags settings.", 1, 1, 1)
        GameTooltip:Show()
    end)
    address:SetScript("OnLeave", function() GameTooltip:Hide() end)
    address:Hide()

    -- Reopening the same native panel resets the money inputs on hide.
    -- Switch views in place when the player clicks Send Mail.
    local back = CreateFrame("Button", nil, MailFrameTab2)
    tab.returnButton = back
    back:SetAllPoints()
    back:SetScript("OnEnter", function() MailFrameTab2:LockHighlight() end)
    back:SetScript("OnLeave", function() MailFrameTab2:UnlockHighlight() end)
    back:SetScript("OnHide", function() MailFrameTab2:UnlockHighlight() end)
    back:SetScript("OnClick", function()
        local clear = DraftIsClear(activeName)
        LeaveAltMail()
        if clear then SendMailNameEditBox:SetText("") end
        SendMailNameEditBox:SetFocus()
    end)
    back:Hide()

    SendMailFrame:HookScript("OnHide", LeaveAltMail)
    -- A reset, reply or another addon changing the address must never leave
    -- a stale name on top of the real recipient.
    SendMailNameEditBox:HookScript("OnTextChanged", function(self)
        if activeName and self:GetText() ~= activeName then LeaveAltMail() end
    end)
end

local function MailToAlt(self, button)
    if button ~= "LeftButton" or not self:IsVisible() then return end
    local name = Recipient()
    if not name or name ~= self.recipient then host.Hooks:UpdateMailTab(); return end
    if activeName and SendMailNameEditBox:GetText() == name then return end
    LeaveAltMail()
    if not DraftIsClear(name) then DraftNotice(); return end
    if not SendMailFrame:IsVisible() then
        MailFrameTab_OnClick(MailFrameTab2, 2)
        if not SendMailFrame:IsVisible() or Recipient() ~= name then return end
        -- Another addon's OnShow may have restored a draft.
        if not DraftIsClear(name) then DraftNotice(); return end
    end
    if SendMailNameEditBox:GetText() == "" then
        SendMailNameEditBox:SetText(name)
    end
    if SendMailNameEditBox:GetText() ~= name or not SendMailSendMoneyButton:GetChecked() then return end
    if not self.address then CreateAltView(self) end
    for i, art in ipairs(self.slots) do
        local button = SendMailFrame.SendMailAttachments[i]
        art.originalAlpha = button:GetAlpha()
        art.anchor = { button:GetPoint() }
    end
    activeName = name
    LayoutAttachments()
    self.showCOD = SendMailCODButton:IsShown()
    self.showMoney = SendMailSendMoneyButton:IsShown()
    SendMailSubjectEditBox:SetFocus()
    SendMailNameEditBox:Hide()
    SendMailCODButton:Hide()
    SendMailSendMoneyButton:Hide()
    self.address.label:SetText("|cffffd100" .. MAIL_TO_LABEL .. "|r  " .. name)
    self.address:Show()
    SendMailScrollFrame:Hide()
    self.parcel:Show()
    UpdateParcel()
    MailFrame:SetTitle(self:GetText())
    PanelTemplates_DeselectTab(MailFrameTab2)
    PanelTemplates_SelectTab(self)
    self.returnButton:Show()
end

local function HideMailTab()
    if not mailTab then return end
    LeaveAltMail()
    mailTab.recipient = nil
    if GameTooltip:IsOwned(mailTab) then GameTooltip:Hide() end
    mailTab:EnableMouse(false)
    mailTab:Hide()
end

function Hooks:UpdateMailTab()
    local name = Recipient()
    if not name then HideMailTab(); return end
    if not mailTab then
        local anchor = CreateFrame("Frame", nil, MailFrame)
        anchor:EnableMouse(false)
        anchor:SetSize(1, 1)
        -- PanelTemplates_AnchorTabs sets a three-unit gap at runtime.
        anchor:SetPoint("TOPLEFT", MailFrameTab2, "TOPRIGHT", 3, 0)
        mailTab = CreateFrame("Button", "BazBagsMailToBankAlt", anchor, "FriendsFrameTabTemplate")
        mailTab:SetPoint("TOPLEFT", anchor, "TOPLEFT")
        mailTab:SetText("Mail to Bank Alt")
        mailTab:SetScript("OnClick", MailToAlt)
        mailTab:SetScript("OnEnter", function(self)
            if not self.recipient then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Mail to Bank Alt")
            GameTooltip:AddLine("Address a new message to " .. self.recipient .. ". Review and send it yourself.", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        mailTab:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    if mailTab.recipient ~= name and GameTooltip:IsOwned(mailTab) then GameTooltip:Hide() end
    if activeName and activeName ~= name then LeaveAltMail() end
    mailTab.recipient = name
    if not activeName then PanelTemplates_DeselectTab(mailTab) end
    mailTab:EnableMouse(true)
    mailTab:Show()
    PanelTemplates_TabResize(mailTab)
end

local function BindMailbox()
    if bound or not (MailFrame and MailFrameTab2) then return end
    bound = true
    for _, frame in ipairs({ MailFrame, MailFrameTab2 }) do
        frame:HookScript("OnShow", function() Hooks:UpdateMailTab() end)
        frame:HookScript("OnHide", HideMailTab)
    end
    Hooks:UpdateMailTab()
end

host:OnInitialize(function()
    BindMailbox()
    if bound then return end
    local loader = CreateFrame("Frame")
    loader:RegisterEvent("ADDON_LOADED")
    loader:SetScript("OnEvent", function(self, _, addon)
        if addon == "Blizzard_MailFrame" then
            BindMailbox()
            if bound then self:UnregisterEvent("ADDON_LOADED") end
        end
    end)
end)
host:OnSettingChanged(function(key)
    if key == "enabled" or key == "mailToAlt" or key == "showBankAlt" or key == "bankAlt" or key == "*" then Hooks:UpdateMailTab() end
end)

host:AddCommand("open", "open your bags", function() Window:Show() end)
host:OnInitialize(function() Hooks:Claim() end)
host:OnSettingChanged(function(key) if key == "enabled" or key == "*" then Hooks:Claim() end end)
