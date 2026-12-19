"""Optional client-script checks, verified with Forever 1.60.1.71542.

Use the installed UI export with tests/run.py --forever-ui. Run only the
relevant handlers in the test Lua state. Native calls, frames, CVar lookup
and input are simulated. In-game taint and rendering still need live checks.
"""
from xml.etree import ElementTree


def install_handlers(lua, root, test):
    def extract(path, start, stop):
        text = (root / path).read_text(encoding="utf-8-sig")
        first = text.index(start)
        return text[first:text.index(stop, first)] + "\n"

    panels = "Blizzard_UIPanels_Game/"
    if test == "mail":
        # Keep the real tab transition and attachment/subject refresh.
        # The Send button and the network send routines are never loaded.
        mail = "Blizzard_MailFrame/MailFrame.lua"
        xml = ElementTree.parse(root / "Blizzard_MailFrame/MailFrame.xml")
        friends = ElementTree.parse(root / "Blizzard_FriendsFrame/Camelot/FriendsFrame.xml")
        tab = friends.find(".//{*}Button[@name='FriendsFrameTabTemplate']")
        assert tab.get("inherits") == "PanelTabButtonTemplate"
        shared = "Blizzard_SharedXML/Mainline/SharedUIPanelTemplates"
        base = ElementTree.parse(root / (shared + ".xml")).find(".//{*}Button[@name='PanelTabButtonTemplate']")
        assert base.get("parentArray") == "Tabs"
        assert xml.find(".//{*}EditBox[@name='SendMailNameEditBox']").get("letters") == "77"
        assert "MoneyInputFrame_ResetMoney" in xml.find(".//{*}Frame[@name='SendMailMoney']/{*}Scripts/{*}OnHide").text
        source = "local envTable = _G\nMailMixin = {}\n"
        source += extract(mail, "INBOXITEMS_TO_DISPLAY =", "local MAX_INBOX_SIZE")
        source += extract(mail, "function MailMixin:OnHide()", "function MailMixin:RegisterForTransitions()")
        source += extract(mail, "function MailFrame_Show()", "function MailFrame_Hide()")
        source += extract(mail, "function MailFrameTab_OnClick(", "-- Inbox functions")
        source += extract(mail, "function SendMailFrame_Update()", "function SendMailFrame_Reset()")
        source += extract(mail, "function SendMailFrame_CanSend()", "function SendMailMoneyButton_OnClick()")
        source += extract(shared + ".lua", "function PanelTemplates_SetTab(frame, id)",
                          "function PanelTemplates_SetDisabledTabState(tab)")
        assert 'thisTab:SetPoint("TOPLEFT", lastTab, "TOPRIGHT", 3, 0)' in source
        source += (root / "Blizzard_FrameXMLUtil/Camelot/NameUtil.lua").read_text(encoding="utf-8-sig")
        for i in (1, 2):
            button = xml.find(f".//{{*}}Button[@name='MailFrameTab{i}']")
            assert button.get("inherits") == "FriendsFrameTabTemplate"
            click = button.find("{*}Scripts/{*}OnClick").text
            source += f"\nfunction TestMailTab{i}(self)\n{click}\nend\n"
        assert "SendMail(" not in source
    elif test == "toolbar":
        visuals = ElementTree.parse(root / "Blizzard_SharedXML/Shared/InputBox/InputBoxTemplates.xml")
        search = visuals.find(".//{*}EditBox[@name='InputBoxVisualTemplate']")
        for key in ("Left", "Middle", "Right"):
            border = search.find(f".//{{*}}Texture[@parentKey='{key}']")
            assert border.get("atlas").startswith("common-search-border-")
            assert border.find("{*}Size").get("y") == "20"
        secure = "Blizzard_FrameXML/SecureTemplates.lua"
        xml = ElementTree.parse(root / "Blizzard_FrameXML/SecureTemplates.xml")
        click = xml.find(".//{*}Button[@name='InsecureActionButtonTemplate']/{*}Scripts/{*}OnClick").text
        assert "SecureActionButton_OnClick" in click
        source = """
            local LOCAL_CHECK_Frame = { GetAttribute = function(f, ...) return f:GetAttribute(...) end }
            local SECURE_ACTIONS = {}
            function SecureButton_GetModifierPrefix() return "" end
            function GetCVarBool(key) return key == "ActionButtonUseKeyDown" end
            function MerchantFrame_ResetRefundItem() end
            function GetCursorInfo() end
            StackSplitFrame = CreateFrame("Frame")
            EventRegistry = { TriggerEvent = function() end, RegisterCallback = function() end }
        """
        source += extract(secure, "local BUTTON_LOOKUP_TABLE =", "function SecureButton_GetUnit(self)")
        source += extract(secure, "SECURE_ACTIONS.spell =", "SECURE_ACTIONS.toy =")
        source += extract(secure, "local PRESS_TYPE_DOWN =", "function SecureUnitButton_OnLoad")
        source += extract(panels + "Mainline/ContainerFrame.lua", "function ContainerFrameItemButton_OnClick(",
                          "function ContainerFrameItemButton_CalculateItemTooltipAnchors")
        source += "function TestNativeSpellClick(self, button, down)\n" + click + "\nend\n"
    else:
        source = extract("Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.lua",
                         "SidePanelTabButtonMixin = {", "function SidePanelTabButtonMixin:SetTabGlowAnimationPlaying")
        source += extract("Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.lua",
                          "function PanelTemplates_DeselectTab(tab)", "function PanelTemplates_SetDisabledTabState(tab)")
        layout = ElementTree.parse(root / "Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml")
        shell = layout.find(".//{*}Frame[@name='LargeSideTabButtonTemplate']")
        assert shell.find(".//{*}MaskTexture/{*}MaskedTextures/{*}MaskedTexture").get("childKey") == "Icon"
        assert shell.find(".//{*}Texture[@parentKey='Background']").get("atlas") == "common-sidetab"
        assert shell.find(".//{*}Layer[@level='OVERLAY']/{*}Texture[@parentKey='SelectedTexture']").get("atlas") == "common-sidetab-selected"
        assert shell.find(".//{*}Layer[@level='HIGHLIGHT']/{*}Texture[@parentKey='HighlightTexture']").get("atlas") == "common-sidetab-hover"
        api = (root / "Blizzard_APIDocumentationGenerated/SimpleSliderAPIDocumentation.lua").read_text(encoding="utf-8-sig")
        for method in ("SetOrientation", "SetValueStep", "SetObeyStepOnDrag", "SetThumbTexture", "SetValue", "SetMinMaxValues"):
            assert f'Name = "{method}"' in api
        # The real bank OnShow calls OpenAllBags(self), whose implementation
        # re-enters public bag globals. Use one simulated extra bag underneath.
        source += """
            local BankFrameBaseMixin, CallbackRegistrantMixin = {}, { OnShow = function() end }
            local ContainerFrameSettingsManager = { IsUsingCombinedBags = function() return false end }
            local NUM_TOTAL_BAG_FRAMES, FRAME_THAT_OPENED_BAGS = 1, nil
            local EventRegistry = { TriggerEvent = function() end }
            local function ContainerFrame_AllowedToOpenBags() return true end
            local function IsAnyBagOpen() return false end
        """
        source += extract(panels + "Mainline/BankFrameTemplates.lua", "function BankFrameBaseMixin:OnShow()",
                          "function BankFrameBaseMixin:OnHide()")
        source += "local OpenAllBags\n"
        source += extract(panels + "Mainline/ContainerFrame.lua", "local function OpenAllBagsInternal()",
                          "function ToggleAllBags()")
        source += "TestNativeStockBags = OpenAllBags\nTestNativeBankOnShow = BankFrameBaseMixin.OnShow\n"
        # Verify the skin contract against the actual intrinsic button. The
        # snapshot uses this visual base without inheriting container actions.
        item = "Blizzard_ItemButton/"
        xml = ElementTree.parse(root / (item + "Shared/ItemButtonTemplate.xml"))
        button = xml.find(".//{*}Button[@name='ItemButton']")
        assert button.get("intrinsic") == "true" and button.find(".//{*}OnClick") is None
        assert button.find("{*}Size").attrib == {"x": "37", "y": "37"}
        assert button.find(".//{*}MaskTexture").get("file") == r"Interface\Common\common-iconmask"
        count = button.find(".//{*}FontString[@parentKey='Count']/{*}Anchors/{*}Anchor")
        assert count.attrib == {"point": "BOTTOMRIGHT", "x": "-5", "y": "2"}
        normal = button.find("{*}NormalTexture")
        assert normal.get("file") == r"Interface\Buttons\UI-Quickslot2"
        assert normal.find("{*}Size").attrib == {"x": "64", "y": "64"}
        assert normal.find(".//{*}Anchor").attrib == {"point": "CENTER", "x": "0", "y": "-1"}
        draw = item + "Mainline/ItemButtonTemplate.lua"
        source += """
            ItemButtonMixin = {}
            HIGHLIGHT_FONT_COLOR = { GetRGB = function() return 1, 1, 1 end }
            function GetItemButtonIconTexture(b) return b.icon end
            function SetItemButtonOverlay() end
            C_ItemSocketInfo = { IsArtifactRelicItem = function() return false end }
            ColorManager = { GetColorDataForBagItemQuality = function(q)
                if q and q > 0 then return ITEM_QUALITY_COLORS[q] end
            end }
        """
        source += extract(draw, "function GetFormattedItemQuantity(", "function GetItemButtonCount(")
        source += extract(draw, "local backgroundTextureIsAtlas =", "function SetItemButtonNormalTextureVertexColor(")
        source += extract(draw, "local function ClearOverlay(", "local function GetButtonOverlayQualityColor(")
        source += extract(draw, "function ItemButtonMixin:SetItemButtonTexture(", "CircularGiantItemButtonMixin =")
        source += extract(panels + "Mainline/BankFrameTemplates.lua",
                          "BankPanelItemButtonMixin = {", "BankPanelMixin = CreateFromMixins")
        source += extract(panels + "Camelot/BankFrame.lua",
                          "CamelotBankPanelItemButtonMixin = {", "BankPageTabMixin = CreateFromMixins")
        source += """
            C_Texture.GetAtlasInfo = function(name)
                if name == "common-sidetab" then
                    return { width = TestTabFiles and 55 or 66, height = TestTabFiles and 61 or 65 }
                end
            end
            local create = CreateFrame
            function CreateFrame(kind, name, parent, template)
                local b = create(kind, name, parent, template)
                if kind == "ItemButton" then
                    for k, v in pairs(ItemButtonMixin) do b[k] = v end
                    b.SetItemButtonBorder = SetItemButtonBorder_Base
                    b.IconBorder, b.IconOverlay, b.IconOverlay2 = b:CreateTexture(), b:CreateTexture(), b:CreateTexture()
                    b.ProfessionQualityOverlay = false
                    function b.IconBorder:SetVertexColor(r, g, blue) self.rgb = { r, g, blue } end
                    function b:SetItemButtonQuality(q, ...)
                        self.quality = q
                        ItemButtonMixin.SetItemButtonQuality(self, q, ...)
                    end
                elseif template == "LargeSideTabButtonTemplate" then
                    for k, v in pairs(SidePanelTabButtonMixin) do b[k] = v end
                    b:OnLoad()
                    for _, event in ipairs({ "OnEnter", "OnLeave", "OnMouseDown", "OnMouseUp" }) do
                        b:SetScript(event, b[event])
                    end
                end
                return b
            end
            C_Cursor = { GetCursorItem = function() end }
            ItemLocation = { CreateFromBagAndSlot = function(_, bag, slot)
                return { bagID = bag, slotIndex = slot }
            end }
            TextureKitConstants = { IgnoreAtlasSize = false }
            function CooldownFrame_Set() end
            function C_Container.GetContainerItemCooldown() return 0, 0, 1 end
            function TestNativeBankButton(b, action)
                for k, v in pairs(BankPanelItemButtonMixin) do b[k] = v end
                for k, v in pairs(CamelotBankPanelItemButtonMixin) do b[k] = v end
                b.Background, b.icon, b.IconQuestTexture = b:CreateTexture(), b:CreateTexture(), b:CreateTexture()
                b.Cooldown = {}
                function C_Container.PickupContainerItem(bag, slot) action("pick", bag, slot) end
                function C_Container.UseContainerItem(bag, slot) action("withdraw", bag, slot) end
                function C_Container.SplitContainerItem(bag, slot, n) action("split", bag, slot, n) end
                for _, key in ipairs({ "OnClick", "OnDragStart", "OnReceiveDrag", "OnEnter", "OnLeave" }) do
                    b:SetScript(key, b[key])
                end
                b:OnLoad()
            end
        """
    lua.execute(source, name="Forever client handlers")
