-- Two fresh logins, through the real BazLib tab strip and page registry.
-- Stand in for client categories and controls. BazLib builds and selects
-- each tab, renders its settings rows, and wires the actual dropdown.
local case = ...
local host, categories = BazBags, {}
ScrollUtil = { InitScrollFrameWithScrollBar = function() end }
local create, picker = CreateFrame
function CreateFrame(kind, name, parent, template)
    local f = create(kind, name, parent, template)
    if template == "MinimalSliderWithSteppersTemplate" then
        f.Slider, f.Back, f.Forward = create("Slider"), create("Button"), create("Button")
    elseif template == "WowStyle1DropdownTemplate" then
        function f:SetupMenu(make) self.menu = make end
        function f:OverrideText(text) self.label = text end
        picker = f
    end
    return f
end
function Mixin(frame, mixin)
    for key, value in pairs(mixin) do frame[key] = value end
    return frame
end
local function category(canvas, name)
    local c = { canvas = canvas, name = name, children = {}, id = #categories + 1 }
    function c:SetShouldSortAlphabetically() end
    function c:GetID() return self.id end
    function c:GetName() return self.name end
    function c:SetName(value) self.name = value end
    function c:GetSubcategories() return self.children end
    categories[c.id] = c
    return c
end
Settings.RegisterCanvasLayoutCategory = category
function Settings.RegisterCanvasLayoutSubcategory(parent, canvas, name)
    local c = category(canvas, name)
    table.insert(parent.children, c)
    return c
end
local window
function Settings.OpenToCategory(id)
    window = assert(categories[id]).canvas
    window:SetWidth(620)
    window:Show()
end
function UnitGUID() return "Player-1-ABCD0001" end
function GetRealmName() return "East" end
function time() return 100 end
if case == "configure" then
    BazBagsDB = { columns = 14, slideDrawers = false, pins = { [22] = "weapons" }, position = { x = 45 }, launcherMode = "off" }
    BazBagsInventory = { ["Player-2-ABCD0002"] = { label = "Other - West" } }
end
TestFire("ADDON_LOADED", "BazBags")
TestFire("PLAYER_LOGIN")
TestFire("PLAYER_ENTERING_WORLD")
host:RegisterBlizzardSettings() -- registration is idempotent
local pages = { "General", "Window", "Bank", "Tools", "Drawers" }
local args, seen = {}, {}
for i, name in ipairs(pages) do
    local entry = assert(host._optionsTables["BazBags-" .. name], "missing " .. name)
    assert(entry.displayName == name and entry.order == i and entry.parent == host.name)
    args[name] = entry.func().args
    for key in pairs(args[name]) do
        if key:sub(1, 1) ~= "_" then
            assert(not seen[key], "duplicate setting " .. key)
            seen[key] = name
        end
    end
end
for _, entry in ipairs(host.settingsSpec.entries) do
    local page = ({ bank = "Bank", alt = "Bank", guild = "Bank", window = "Window", tools = "Tools", markers = "Tools", gear = "Tools", drawers = "Drawers", tabArt = "Drawers" })[entry.section] or "General"
    assert(seen[entry.key] == page, "missing or misplaced " .. entry.key)
end
assert(#host:UserGuideProblems(host.name) == 0)
local general, look, bank = args.General, args.Window, args.Bank
local tools = args.Tools
assert(tools.itemAbilities.get() and tools.pickLock.get() and tools.disenchant.get())
tools.itemAbilities.set(nil, false)
assert(tools.decipher.disabled() and tools.pickLock.disabled() and tools.disenchant.disabled())
tools.itemAbilities.set(nil, true)
assert(not tools.decipher.disabled() and not tools.pickLock.disabled() and not tools.disenchant.disabled())
if case == "configure" then
    tools.durability.set(nil, false)
    assert(tools.gearTooltip.disabled() and tools.repairCost.disabled())
    bank.showGuildBank.set(nil, false)
    assert(bank.guildBanner.disabled() and bank.guildMoney.disabled())
else
    assert(not tools.durability.get() and not bank.showGuildBank.get())
    tools.durability.set(nil, true)
    bank.showGuildBank.set(nil, true)
    assert(not tools.gearTooltip.disabled() and not bank.guildMoney.disabled())
end
assert(general.launcherMode.get() == "off" and not general.columns and look.columns and look.bgOpacity and bank.useBank and not bank.slideDrawers)
assert(BazBagsDB.pins[22] == "weapons" and BazBagsDB.position.x == 45)
assert(SLASH_BAZBAGS1 == "/bazbags" and SLASH_BAZBAGS2 == "/bbg" and SLASH_BAZBAGS3 == "/bbags")
SlashCmdList.BAZBAGS("settings")
TestAdvance(.03)
assert(window.activeKey == "BazBags-General" and window.content._renderTarget)
assert(#window.tabStrip.tabs == #pages)
for i, name in ipairs(pages) do
    local tab = window.tabStrip.tabs[i]
    assert(tab.Text:GetText() == name)
    tab.scripts.OnClick(tab, "LeftButton")
    TestAdvance(.03)
    assert(window.activeKey == "BazBags-" .. name and tab.isSelected and tab.underline:IsShown())
end
host:OpenOptionsPanel("BazBags-Bank")
TestAdvance(.03)
assert(picker and picker.menu and picker:IsVisible())
host:OpenOptionsPanel("BazBags-Window")
TestAdvance(.03)
assert(window.activeKey == "BazBags-Window" and window.tabStrip.selectedTabID == 2)
assert(look.layout and picker and picker:IsVisible())
local choices, current = {}, {}
picker:menu({ CreateRadio = function(_, text, selected, choose)
    choices[#choices + 1] = text
    choices[text] = choose
    if selected() then current[#current + 1] = text end
end })
assert(table.concat(choices, ",") == "Manual,Landscape,Square,Portrait")
assert(#current == 1 and current[1] == picker.label)
if case == "configure" then
    assert(look.layout.get() == "manual" and current[1] == "Manual" and look.columns.get() == 14)
    choices.Portrait()
    assert(look.layout.get() == "portrait" and look.columns.disabled() and look.columns.get() == 14)
    choices.Manual()
    assert(not look.columns.disabled() and look.columns.get() == 14)
else
    assert(current[1] == "Landscape" and look.columns.disabled() and look.columns.get() == 12)
    choices.Manual()
    assert(not look.columns.disabled() and look.columns.get() == 12)
end
window:Hide()
host:OpenOptionsPanel("BazBags-Bank")
TestAdvance(.03)
assert(window.activeKey == "BazBags-Bank" and picker:IsVisible())
local key = "Player-2-ABCD0002"
if case == "configure" then
    assert(not bank.showBankAlt.get() and bank.bankAlt.disabled() and bank.useBank.get())
    bank.showBankAlt.set(nil, true)
    assert(not bank.bankAlt.disabled() and bank.bankAlt.values()[key] == "Other - West")
    local selectOther
    picker:menu({ CreateRadio = function(_, text, isSelected, choose)
        if text == "Other - West" then assert(not isSelected()); selectOther = choose end
    end })
    assert(selectOther, "recorded alt missing from menu")
    selectOther()
    assert(picker.label == "Other - West" and bank.bankAlt.get() == key)
    bank.useBank.set(nil, false)
    assert(not bank.useBank.get() and bank.showBankAlt.get() and not bank.bankAlt.disabled())
    look.scale.set(nil, 1.2)
    look.columns.set(nil, 12)
    look.layout.set(nil, "landscape")
    general.enabled.set(nil, false)
    assert(look.layout.disabled() and look.scale.disabled() and bank.useBank.disabled() and bank.showBankAlt.disabled() and bank.bankAlt.disabled())
    general.enabled.set(nil, true)
    assert(not bank.bankAlt.disabled() and not look.scale.disabled())
else
    assert(bank.showBankAlt.get() and bank.bankAlt.get() == key and not bank.useBank.get())
    assert(look.columns.get() == 12 and look.scale.get() == 1.2)
    assert(host.Inventory:Alt() == BazBagsInventory[key] and picker.label == "Other - West")
end
assert(window.activeKey == "BazBags-Bank" and window.tabStrip.selectedTabID == 3)
local first = window.tabStrip.tabs[1]
first.scripts.OnClick(first, "RightButton")
assert(window.activeKey == "BazBags-Bank")
window:Hide()
host.launcher:Click("LeftButton")
TestAdvance(.03)
assert(window.activeKey == "BazBags-Bank" and picker.label == "Other - West")
host:OpenOptionsPanel("BazBags-General")
TestAdvance(.03)
assert(window.activeKey == "BazBags-General" and window.tabStrip.selectedTabID == 1)
print("settings tabs passed (" .. case .. ")")
