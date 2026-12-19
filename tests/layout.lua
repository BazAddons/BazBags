-- Exercise the same layout dropdown, bag key and category headers as the
-- player. This fixture models frame coordinates and native scrolling only.
local host, window = BazBags, BazBags.Window
host.AddToSettings = function() end
BazBagsDB = { columns = 13, position = { point = "BOTTOMRIGHT", x = -60, y = 80 } }
local make, viewport, rail, contentLabels = CreateFrame, nil, nil, {}
TestTabFiles = true
function CreateFrame(kind, name, parent, template)
    local f = make(kind, name, parent, template)
    if name == "BazBagsFrame" then
        function f:GetEffectiveScale() return self:GetScale() * UIParent:GetEffectiveScale() end
        function f:GetRight() return UIParent:GetWidth() / self:GetScale() - 60 end
        function f:GetLeft() return self:GetRight() - self:GetWidth() end
        function f:GetTop() return math.min(UIParent:GetHeight() / self:GetScale(), 80 + self:GetHeight()) end
        function f:GetBottom() return self:GetTop() - self:GetHeight() end
    elseif kind == "ScrollFrame" and parent == BazBagsFrame then
        viewport = f
        function f:SetScrollChild(child) self.scrollChild = child end
        function f:SetVerticalScroll(n) self.offset = n end
    elseif kind == "Slider" and parent == BazBagsFrame then
        rail = f
        function f:SetMinMaxValues(a,b) self.min, self.max = a, b end
        function f:GetValue() return self.value or 0 end
        function f:SetValue(value)
            assert(value >= self.min and value <= self.max)
            self.value = value
            self.scripts.OnValueChanged(self, value)
        end
    elseif kind == "Frame" and parent == BazBagsFrame then
        local makeString = f.CreateFontString
        function f:CreateFontString(...)
            local label = makeString(self, ...)
            contentLabels[#contentLabels + 1] = label
            return label
        end
    end
    return f
end

local equipped = 0
local index = 0
C_PaperDollInfo = { GetInventorySlotInfo = function()
    index = (index % 19) + 1
    return index
end }
function GetInventoryItemDurability(id)
    if id <= equipped then return 82 + id % 17, 100 end
end
local function fill(count, classes, capacity)
    TestBags = { [0] = {}, [1] = {}, [2] = {}, [3] = {}, [4] = {} }
    TestBagSize, TestFamily, NUM_TOTAL_EQUIPPED_BAG_SLOTS = {}, {}, 4
    for bag = 0, 4 do TestBagSize[bag] = math.min(24, math.max(0, capacity - 24 * bag)) end
    for i = 1, count do
        TestItem(math.floor((i - 1) / 24), 1 + (i - 1) % 24, 2000 + i, classes[(i - 1) % #classes + 1])
    end
    TestFire("BAG_UPDATE", 0)
    TestFire("BAG_UPDATE_DELAYED")
    TestAdvance(.06)
end
TestFire("ADDON_LOADED", "BazBags")
TestFire("PLAYER_LOGIN")
TestFire("PLAYER_ENTERING_WORLD")
local look = host._optionsTables["BazBags-Window"].func().args
local general = host._optionsTables["BazBags-General"].func().args
local function choose(mode)
    look.layout.set(nil, mode)
    TestAdvance(.06)
end
local mixed = { 0,0,0,12,2,4,5,7,7,9,1,15 }
fill(2, {0}, 20)
ToggleAllBags()
local f = window:Frame()
assert(f.clamped and f:IsShown() and f:GetWidth() == 553 and f:GetHeight() == 155)
assert(look.layout.get() == "manual" and not look.columns.disabled())
local function cols() return (f:GetWidth() - 20) / 41 end
local function checkSlots(expected)
    local count, occupied = 0, {}
    for _, slot in ipairs(TestFrames) do
        if slot.template == "ContainerFrameItemButtonTemplate" and slot:IsVisible() then
            local _, anchor, _, x, y = slot:GetPoint()
            assert(anchor == f.content and slot:GetWidth() == 37 and slot:GetHeight() == 37)
            assert(x >= 0 and x + 37 <= f:GetWidth() - 24)
            assert(-y >= 0 and -y + 37 <= f.content:GetHeight())
            for _, other in ipairs(occupied) do
                assert(math.abs(x - other[1]) >= 37 or math.abs(y - other[2]) >= 37)
            end
            occupied[#occupied + 1] = {x,y}
            count = count + 1
        end
    end
    assert(count == expected, count .. " slots, expected " .. expected)
end
local function modeSet(which, expected)
    local prev
    for _, mode in ipairs({ "landscape", "square", "portrait" }) do
        choose(mode)
        assert(f:GetWidth() <= UIParent:GetWidth() and f:GetHeight() <= UIParent:GetHeight())
        assert(look.columns.get() == 13 and look.columns.disabled())
        assert(cols() >= 6 and cols() == math.floor(cols()))
        assert(not prev or cols() <= prev)
        prev = cols()
        checkSlots(expected)
        local y = f.content:GetHeight()
        assert(f:GetHeight() == -f.content.points[1][3] + math.max(37, y - 8) + BazBagsDurability:GetHeight() + (equipped > 0 and 22 or 14), "shape padding")
        if which == "mixed" then
            local score = math.abs(math.log(f:GetWidth() / f:GetHeight() / host.Pack.Aspect[mode]))
            assert(score < .22, "bad fit " .. mode .. " " .. score)
        end
        if CaptureLayout then CaptureLayout(which, mode, f, contentLabels) end
    end
end
modeSet("sparse", 3)
fill(0, {0}, 120)
modeSet("empty", 1)
assert(BazBagsSlot10_1.count == 120)
local sparseWidth, sparseHeight = f:GetWidth(), f:GetHeight()
fill(0, {0}, 4)
assert(f:GetWidth() == sparseWidth and f:GetHeight() == sparseHeight)
general.showEmpty.set(nil, false)
TestAdvance(.06)
modeSet("hidden-empty", 0)
general.showEmpty.set(nil, true)
equipped = 8
TestFire("UPDATE_INVENTORY_DURABILITY")
fill(48, mixed, 72)
modeSet("mixed", 49)
assert(f:GetHeight() > f:GetWidth())
local manualWidth, manualHeight
local function openTab(tab)
    tab.scripts.OnMouseUp(tab, "LeftButton", true)
    TestAdvance(.28)
end
local width, height = f:GetWidth(), f:GetHeight()
openTab(BazBagsBankTab)
local drawer = assert(BazBagsBankDrawer)
assert(drawer:IsVisible() and width == f:GetWidth() and height == f:GetHeight())
local function fitted()
    assert(drawer:IsVisible() and drawer:GetParent():GetHeight() == f:GetHeight() - 27)
    assert(BazBagsBankTab.SelectedTexture:IsShown() and BazBagsBankTab.SelectedTexture.atlas == "common-sidetab-selected")
end
fitted()
local function fold()
    for _, h in ipairs(TestFrames) do
        if h.group and h.group.section == "equipment" and h:IsVisible() then
            h.scripts.OnClick(h, "LeftButton")
            TestAdvance(.07)
            fitted()
            return
        end
    end
    error("no Equipment header")
end
fold()
assert(f:GetHeight() < height or f:GetWidth() < width)
checkSlots(41)
fold()
checkSlots(49)
choose("landscape")
fitted()
local wide = f:GetWidth()
openTab(BazBagsBankTab)
assert(not drawer:IsVisible() and f:GetWidth() == wide)

-- The same bag updates while typing, locking, or changing a stack size.
local scans, pack = 0, host.Pack.Layout
host.Pack.Layout = function(blocks, opts, scratch)
    if scratch then scans = scans + 1 end
    return pack(blocks, opts, scratch)
end
width, height = f:GetWidth(), f:GetHeight()
for i = 1, 10 do
    local it = TestBags[0][1]
    it.isFiltered, it.stackCount = i % 2 == 0, i
    TestFire("INVENTORY_SEARCH_UPDATE")
    TestFire("ITEM_LOCK_CHANGED")
    TestAdvance(.05)
    assert(BazBagsSlot10_1.matches == not it.isFiltered and BazBagsSlot10_1.count == i)
    assert(f:GetWidth() == width and f:GetHeight() == height)
end
assert(scans == 0)
host.Pack.Layout = pack
fill(49, mixed, 72)
assert(f:GetWidth() == width, "small pickup jitter")
fill(48, mixed, 72)
assert(f:GetWidth() == width)
fill(120, mixed, 120)
modeSet("full", 120)
f.portraitButton.scripts.OnClick(f.portraitButton, "LeftButton")
TestAdvance(.07)
assert(host.BagSlots:Row():IsShown())
checkSlots(120)

-- Native viewport on a small display, then expand. No scale override.
UIParent:SetSize(900,600)
TestFire("DISPLAY_SIZE_CHANGED")
look.scale.set(nil, 1.5)
TestAdvance(.07)
for _, mode in ipairs({ "portrait", "square", "landscape" }) do
    choose(mode)
    assert((f:GetWidth() + 55) * 1.5 <= 900 and f:GetHeight() * 1.5 <= 600 and f:GetScale() == 1.5)
    assert(viewport and viewport:IsVisible() and rail:IsVisible() and viewport.scrollChild == f.content:GetParent())
    assert(viewport:GetHeight() >= 37 and viewport:GetHeight() + rail.range == viewport.scrollChild:GetHeight())
    viewport.scripts.OnMouseWheel(viewport,-1)
    assert(viewport.offset > 0)
    rail:SetValue(rail.range)
    assert(viewport.offset + viewport:GetHeight() == viewport.scrollChild:GetHeight())
    rail.scripts.OnMouseWheel(rail, 999)
    assert(viewport.offset == 0)
    checkSlots(120)
end
UIParent:SetSize(1920,1080)
TestFire("UI_SCALE_CHANGED")
look.scale.set(nil, 1)
TestAdvance(.07)
assert(not rail:IsVisible() and not viewport:IsVisible() and f.content:GetParent() == f)
checkSlots(120)
choose("manual")
assert(cols() == 13 and host:Get("columns") == 13 and host:Get("position").x == -60)
manualWidth, manualHeight = f:GetWidth(), f:GetHeight()
choose("portrait")
choose("garbage")
assert(look.layout.get() == "manual" and not look.columns.disabled())
assert(f:GetWidth() == manualWidth and f:GetHeight() == manualHeight)
host:ResetSettings()
TestAdvance(.07)
assert(cols() == 10 and look.layout.get() == "manual" and host:Get("position").x == -60)
print("dynamic and manual bag layouts passed")
