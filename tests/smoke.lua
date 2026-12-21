-- Loads BazBags the way the client would and drives it through its paths.
-- Run with: python tests/run.py
local function check(cond, message) if not cond then error(message, 2) end end

BazBags.AddToSettings = function() end
-- Settings saved by an earlier version are cleared once.
BazBagsDB = { profiles = { Default = {} }, cols = 12, bagMode = "bags", position = { point = "CENTER" } }
TestFire("ADDON_LOADED", "BazBags")
check(BazBagsDB.profiles == nil and BazBagsDB.cols == nil and BazBagsDB.position == nil, "old settings cleared")
check(BazBagsDB.columns == 10, "new defaults filled in")
check(SlashCmdList.BAZBAGS and SLASH_BAZBAGS2 == "/bbg", "/bbg still works")
TestFire("PLAYER_LOGIN")
local host = BazBags
local C, Pack, Window = host.Categories, host.Pack, host.Window
check(host:IsReady(), "initialized")
check(SlashCmdList.BAZBAGS, "slash command registered")
check(host._optionsTables["BazBags-Window"].func().args.columns, "settings page")
check(host._userGuides and host._userGuides.BazBags and #host._userGuides.BazBags.pages >= 5, "user manual written")
check(#host:UserGuideProblems(host.name) == 0, "every setting the manual names exists")

-- Packing: a name never gets less room than it needs, and a short
-- category is pulled up to the end of a row that has room for its name.
local opts = { width = 406, slot = 37, gap = 4, blockGap = 14, labelHeight = 18, rowGap = 8 }
local places = Pack.Layout({
    { count = 4, labelWidth = 80 },   -- Consumable: 160 wide
    { count = 1, labelWidth = 90 },   -- Hearthstone: one slot, long name
    { count = 6, labelWidth = 40 },   -- Quest: 242 wide, no room after the first two
}, opts)
check(places[2].x >= 160 + 14, "second block starts after the first block's slots")
check(places[3].y > 0 and places[3].x == 0, "third block wraps to a new row")
local placesFF = Pack.Layout({
    { count = 6, labelWidth = 40 },   -- 242
    { count = 6, labelWidth = 40 },   -- won't fit after the first
    { count = 1, labelWidth = 90 },   -- fits at the end of row one
}, opts)
check(placesFF[3].y == 0 and placesFF[3].x >= 242 + 14, "short block pulled up to the end of the row")
check(placesFF[3].x + 90 <= 406, "pulled-up block's name fits")
check(placesFF[2].y > 0, "the block that didn't fit wraps")
local big = Pack.Layout({ { count = 25, labelWidth = 40 } }, opts)
check(big[1].cols == 10 and big[1].rows == 3, "a big category wraps its slots")

-- Classifying.
check(C.Classify(nil) == "empty", "empty slot")
check(C.Classify({ itemID = 6948, quality = 1 }) == "hearthstone", "hearthstone")
TestItems[100] = 2
check(C.Classify({ itemID = 100, quality = 0 }) == "junk", "gray is junk")
check(C.Classify({ itemID = 100, quality = 2 }) == "weapon", "weapon")
TestItems[101] = 0
check(C.Classify({ itemID = 101, quality = 1 }, true) == "quest", "quest item")

-- Fill the bags and open them with the bag key.
TestItem(0, 1, 6948, 15)
TestItem(0, 2, 101, 0, { stackCount = 10 })
TestItem(0, 3, 102, 0, { stackCount = 5, quality = 1 })
TestItem(0, 4, 200, 2, { quality = 2 })
TestItem(0, 5, 201, 4, { quality = 3 })
TestItem(0, 6, 300, 7, { stackCount = 20 })
TestItem(1, 1, 400, 2, { quality = 0 })
TestItem(2, 1, 765, 7, { stackCount = 6 })   -- an herb, in the herb pouch
ToggleAllBags()
check(Window:IsShown() and TestStockBags == nil, "bag key opens BazBags, not the game's bags")
local frame = Window:Frame()
check(frame.TitleText:GetText() == "Backpack - 17 Free", "title shows free slots")
check(Window.Title(1) == "Backpack - 1 Free" and Window.Title(0) == "Backpack - Full", "full bags")
host:Set("titleFree", false)
TestAdvance(0.1)
check(frame.TitleText:GetText() == "Backpack", "count switched off")
host:Set("titleFree", true)
TestAdvance(0.1)
check(frame.TitleText:GetText() == "Backpack - 17 Free", "count back on")
check(frame.search and frame.search.template == "BagSearchBoxTemplate", "game's search box")
check(frame.money and frame.money.template == "SmallMoneyFrameTemplate", "game's money display")
for _, key in ipairs({"groupItems", "sortItems", "categoryLabels", "sectionRules", "categoryMenu", "newMarks", "questMarks", "junkMarks"}) do
    host:Set(key, false)
end
TestAdvance(.1)
check(not next(Window.shownSections) and BazBagsSlot10_1:IsShown() and BazBagsSlot11_1:IsShown(), "flat inventory")
for _, key in ipairs({"groupItems", "sortItems", "categoryLabels", "sectionRules", "categoryMenu", "newMarks", "questMarks", "junkMarks"}) do
    host:Set(key, true)
end
TestAdvance(.1)

local function Slot(bag, slot) return _G[("BazBagsSlot%d_%d"):format(bag + 10, slot)] end
local hearth, food, sword, chest, cloth, junk = Slot(0, 1), Slot(0, 2), Slot(0, 4), Slot(0, 5), Slot(0, 6), Slot(1, 1)
check(hearth and hearth:IsShown() and hearth.template == "ContainerFrameItemButtonTemplate", "game's item slot used")
check(hearth.containerFrame:GetID() == 0 and hearth:GetID() == 1, "slot knows its bag and slot")
check(food.count == 10 and chest.quality == 3, "count and quality drawn")
check(junk:IsShown(), "junk shown")

-- Free slots: one empty slot shown, with the count.
local shownEmpty, hiddenEmpty = 0, 0
for slot = 7, 16 do local b = Slot(0, slot) if b then if b:IsShown() then shownEmpty = shownEmpty + 1 else hiddenEmpty = hiddenEmpty + 1 end end end
check(shownEmpty == 1, "one free slot shown")
check(Slot(0, 7).count == 17, "free slot count")  -- 10 in bag 0 + 7 in bag 1, not the pouch's
check(frame.TitleText:GetText() == "Backpack - 17 Free", "title leaves out the pouch's free slots")

-- The herb pouch: its herbs under its own name, and its free slot in
-- Empty beside the other, with a grayed herb on it.
local herb, pouchFree = Slot(2, 1), Slot(2, 2)
check(herb:IsShown() and Window.pouches[1].name == "Herb Pouch" and #Window.pouches[1].items == 1, "herb under Herb Pouch")
check(pouchFree:IsShown() and pouchFree.count == 3, "pouch's free slot shown with its own count")
check(pouchFree.EmptyBagIcon.texture == 134190 or pouchFree.EmptyBagIcon.tex == 134190 or pouchFree.EmptyBagIcon.file == 134190, "grayed herb on the pouch's free slot")
local pp, fp = pouchFree.points[1], Slot(0, 7).points[1]
check(pp[5] == fp[5] and pp[4] == fp[4] + 37 + 4, "next to the other free slot")
host:Set("pouchCategory", false)
TestAdvance(0.1)
check(#Window.pouches[1].items == 0 and herb:IsShown(), "setting off: the herb sorts with everything else")
check(pouchFree:IsShown() and Slot(0, 7).count == 17, "free slots still apart")
host:Set("pouchCategory", true)
TestAdvance(0.1)

-- Folding a section hides its items and shows a count.
local folded = host:Get("folded") or {}
host:Set("folded", { equipment = true })
TestAdvance(0.1)
check(not sword:IsShown() and not chest:IsShown(), "folded section hides its items")
check(cloth:IsShown(), "other sections stay open")
host:Set("folded", {})
TestAdvance(0.1)
check(sword:IsShown(), "unfolded again")

-- Window look: opacity fades only the background, size scales the window,
-- and a locked window can't be dragged.
host:Set("bgOpacity", 0.4)
check(math.abs(frame.bg:GetAlpha() - 0.4) < 0.001, "background opacity")
check(frame:GetAlpha() == 1 or frame:GetAlpha() == nil, "window itself stays solid")
host:Set("scale", 1.2)
check(math.abs(frame:GetScale() - 1.2) < 0.001, "window size")
host:Set("locked", true)
frame.moving = nil
frame.scripts.OnDragStart(frame)
check(not frame.moving, "locked window doesn't move")
host:Set("locked", false)
frame.scripts.OnDragStart(frame)
check(frame.moving, "unlocked window moves")
check(host._optionsTables["BazBags-Window"].func().args.bgOpacity, "on the settings page")

-- The portrait: left-click shows the bag slots, middle-click opens Hidden,
-- right-click opens settings.
local portrait = frame.portraitButton
check(portrait, "portrait is a button")
local contentTop = frame.content.points[1][3]
portrait.scripts.OnClick(portrait, "LeftButton")
TestAdvance(0.1)
local row = host.BagSlots:Row()
check(row and row:IsShown() and #row.buttons == 5, "bag slots shown: four bags and the reagent bag")
check(frame.content.points[1][3] < contentTop, "categories move down for the bag slots")
local first, reagent = row.buttons[1], row.buttons[5]
check(first.inv == 31 and first.icon == 133639, "equipped bag drawn")
check(reagent.reagent and select(4, reagent:GetPoint(1)) > select(4, row.buttons[4]:GetPoint(1)) + 37 + 4, "reagent slot set apart")
first.scripts.OnDragStart(first)
check(TestPicked == 31, "drag a bag off")
reagent.scripts.OnReceiveDrag(reagent)
check(TestPut == 35, "drop a bag on")
portrait.scripts.OnClick(portrait, "LeftButton")
TestAdvance(0.1)
check(not row:IsShown(), "bag slots hidden again")
portrait.scripts.OnClick(portrait, "MiddleButton")
check(host:Get("folded").hidden == false, "middle-click opens Hidden")
portrait.scripts.OnClick(portrait, "MiddleButton")
check(host:Get("folded").hidden == true, "and folds it")
local opened = false
local realShow = host.ShowOptions
host.ShowOptions = function() opened = true end
portrait.scripts.OnClick(portrait, "RightButton")
host.ShowOptions = realShow
check(opened, "right-click opens settings")
host:Set("folded", {})

-- Shift+right-click: move an item to a new category of its own.
TestShift = true
sword.scripts.PreClick(sword, "RightButton")
TestShift = false
check(TestMenu and TestMenuEntry("Weapon").selected, "menu marks the current category")
TestMenuEntry("New category...").fn()
check(TestPopup.which == "BAZBAGS_NEW_CATEGORY" and TestPopup.data == 200, "asks for a name")
local box = { GetText = function() return "  Keepers  " end }
StaticPopupDialogs.BAZBAGS_NEW_CATEGORY.OnAccept({ GetEditBox = function() return box end }, 200)
local key = C.PinFor(200)
check(key and C.Name(key) == "Keepers" and C.IsCustom(key), "new category made and item pinned")
check(C.Classify(C_Container.GetContainerItemInfo(0, 4)) == key, "pinned item goes to its category")
check(C.Groups()[1].category == key, "your categories come first")
TestAdvance(0.1)
check(sword:IsShown(), "pinned item still shown")

-- Hiding: the hearthstone goes to Hidden, which starts folded.
TestShift = true
hearth.scripts.PreClick(hearth, "RightButton")
TestShift = false
TestMenuEntry("Hide it").fn()
check(C.IsHidden(6948), "hearthstone hidden")
TestAdvance(0.1)
check(not hearth:IsShown(), "hidden section starts folded")
check(not Window.shownSections.hidden, "not even Hidden's header shows")
local hiddenGroup
for _, g in ipairs(C.Groups()) do if g.section == "hidden" then hiddenGroup = g end end
check(C.IsFolded(hiddenGroup), "hidden folded by default")
host:Set("folded", { hidden = false })
TestAdvance(0.1)
check(hearth:IsShown() and Window.shownSections.hidden, "revealing Hidden shows its header and items")
Window:Hide()
check(host:Get("folded").hidden == nil, "closing the bag hides it again")
Window:Show()
check(not hearth:IsShown(), "still hidden after reopening")
host:Set("folded", { hidden = false })
TestAdvance(0.1)
host:Set("folded", {})
TestAdvance(0.1)
check(not hearth:IsShown(), "folded again")
TestShift = true
hearth.scripts.PreClick(hearth, "RightButton")
TestShift = false
check(TestMenuEntry("Show it again") and not TestMenuEntry("Hide it"), "menu offers to show it")
check(not TestMenuEntry("Hidden"), "Hidden isn't also in the category list")
TestMenuEntry("Show it again").fn()
TestAdvance(0.1)
check(not C.IsHidden(6948) and hearth:IsShown(), "shown again in its own category")

-- Pin to a built-in category, then back.
C.Pin(201, "consumable")
check(C.Classify(C_Container.GetContainerItemInfo(0, 5)) == "consumable", "pinned to built-in")
C.Unpin(201)
check(C.Classify(C_Container.GetContainerItemInfo(0, 5)) == "armor", "back to its own")

-- Deleting a category sends its items home.
C.Delete(key)
check(C.PinFor(200) == nil and C.Name(key) == nil, "category deleted, pin removed")

-- Reset all keeps categories and pins.
C.Pin(201, "consumable")
host:ResetSettings()
check(C.PinFor(201) == "consumable", "reset keeps pins")

-- The bag key closes it again; Escape works through UISpecialFrames.
ToggleAllBags()
check(not Window:IsShown(), "bag key closes")
local special = false
for _, name in ipairs(UISpecialFrames) do if name == "BazBagsFrame" then special = true end end
check(special, "Escape closes")

-- Switched off: the game's bags are back.
host:Set("enabled", false)
ToggleAllBags()
check(TestStockBags == "toggled" and not Window:IsShown(), "game's bags when off")
host:Set("enabled", true)
TestStockBags = nil
OpenAllBags()
check(Window:IsShown() and TestStockBags == nil, "ours again when on")

-- A vendor closing closes the bags.
TestFire("MERCHANT_CLOSED")
check(not Window:IsShown(), "closes with the vendor")

-- Upgrade arrows: the two-hander beats what's worn, the chest doesn't.
TestGear = { ["item:200"] = { "INVTYPE_2HWEAPON", 20 }, ["item:201"] = { "INVTYPE_CHEST", 8 },
             ["item:900"] = { "INVTYPE_2HWEAPON", 15 }, ["item:901"] = { "INVTYPE_CHEST", 12 } }
C_Item.GetItemInfo = function(link)
    local g = TestGear[link]
    if not g then return nil end
    return "Gear", link, 2, g[2], 1, "", "", 1, g[1]
end
C_Item.GetDetailedItemLevelInfo = function(link) return TestGear[link] and TestGear[link][2] end
TestEquipped[16] = { link = "item:900" }
TestEquipped[5] = { link = "item:901" }
local canUse = true
C_PlayerInfo = { CanUseItem = function() return canUse end }
OpenAllBags()
TestAdvance(0.1)
local function Arrow(button) return button.bazUpgradeMark and button.bazUpgradeMark:IsShown() end
check(Arrow(sword) and sword.bazUpgrade.level == 20 and sword.bazUpgrade.current == 15, "upgrade arrow on the better weapon")
check(not Arrow(chest), "no arrow on a worse chest")
host:Set("upgradeArrows", false)
TestAdvance(0.1)
check(not Arrow(sword), "arrows switched off")
host:Set("upgradeArrows", true)
canUse = false
Window:Refresh()
check(not Arrow(sword), "no arrow on gear you can't use")
canUse = true

print("smoke test passed")
