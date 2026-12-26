-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazBags: the category menu (Shift+right-click an item)
--
-- Move the item to any category, to a new one of your own, or back to the
-- one it belongs in. A category of your own can be deleted from here too.
---------------------------------------------------------------------------
local host = BazBags
local C = host.Categories

local Menu = {}
host.Menu = Menu

StaticPopupDialogs["BAZBAGS_NEW_CATEGORY"] = {
    text = "Name the new category:",
    button1 = ACCEPT or "Accept",
    button2 = CANCEL or "Cancel",
    hasEditBox = 1,
    maxLetters = 32,
    OnAccept = function(dialog, itemID)
        local box = dialog.GetEditBox and dialog:GetEditBox() or dialog.editBox
        local key = C.Create(box and box:GetText())
        if key and itemID then C.Pin(itemID, key) end
    end,
    EditBoxOnEnterPressed = function(box, itemID)
        local key = C.Create(box:GetText())
        if key and itemID then C.Pin(itemID, key) end
        box:GetParent():Hide()
    end,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
}

-- Every category an item can be moved to, in the order the bag shows them.
-- Hidden isn't one of them: "Hide it" below does that, said plainly.
local function Choices()
    local list = {}
    for _, group in ipairs(C.Groups()) do
        if group.category then
            if group.category ~= "empty" and not group.dynamic then list[#list + 1] = group.category end
        elseif not group.dynamic then
            for _, key in ipairs(group.categories) do
                if key ~= "hidden" then list[#list + 1] = key end
            end
        end
    end
    return list
end
Menu.Choices = Choices

function Menu:Open(owner, bag, slot)
    if not host:Get("categoryMenu") and BazTrade and BazTrade.OpenBagMenu then
        return BazTrade:OpenBagMenu(owner,bag,slot)
    end
    local info = C_Container.GetContainerItemInfo(bag, slot)
    local quest = info and C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(bag, slot)
    self:OpenItem(owner, info, quest and quest.isQuestItem, bag, slot)
end

function Menu:OpenItem(owner, info, isQuest, bag, slot)
    if not host:Get("categoryMenu") then return end
    local itemID = info and info.itemID
    if not (itemID and MenuUtil and MenuUtil.CreateContextMenu) then return end
    local pinned = C.PinFor(itemID)
    local current = C.Classify(info, isQuest)
    MenuUtil.CreateContextMenu(owner, function(_, root)
        local row = bag and BazTrade and BazTrade.ItemMenu and BazTrade:MarketStack(bag,slot)
        if row then
            BazTrade:ItemMenu(root,row)
            root:CreateButton("Review vendor list", function() BazTrade:OpenVendor() end)
            root:CreateDivider()
        end
        root:CreateTitle("Move to category")
        for _, key in ipairs(Choices()) do
            root:CreateRadio(C.Name(key), function() return key == current end, function()
                C.Pin(itemID, key)
            end)
        end
        root:CreateDivider()
        if pinned == "hidden" then
            root:CreateButton("Show it again", function() C.Unpin(itemID) end)
        else
            root:CreateButton("Hide it", function() C.Hide(itemID) end)
        end
        root:CreateButton("New category...", function()
            StaticPopup_Show("BAZBAGS_NEW_CATEGORY", nil, nil, itemID)
        end)
        if pinned and pinned ~= "hidden" then
            root:CreateButton("Back to its own category", function() C.Unpin(itemID) end)
        end
        if pinned and C.IsCustom(pinned) then
            root:CreateButton(("Delete the %s category"):format(C.Name(pinned)), function() C.Delete(pinned) end)
        end
    end)
end
