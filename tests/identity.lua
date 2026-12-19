-- Account inventory is the only character list available in ordinary play.
local case = ...
local host = BazBags
host.AddToSettings = function() end
local ready = case ~= "delayed"
local guid = case == "second" and "Player-2-12345678" or "Player-1-87654321"
local realm = case == "second" and "East" or ""
function time() return 710 end
function date() return "today" end
function GetRealmName() return case == "second" and "Realm 42" or "" end
function GetNormalizedRealmName() return realm end
function UnitGUID() if ready then return guid end end
function UnitNameUnmodified() if ready then return "Same", "Surname" end end
NameUtil = { GetFullNameWithoutRealm = function(first, last) return first .. " " .. last end }
TestMoney = 12345
TestItem(0, 1, 901, 4)
if case == "second" then
    -- Existing selection with visibility off from the old Use Current action.
    BazBagsDB.bankAltTabInitialized, BazBagsDB.showBankAlt = nil, false
    -- Simulate the previous build's saved display labels. Names alone
    -- must never become internal IDs, even when two names look alike.
    BazBagsInventory["Player-1-87654321"].label = "Same Surname - 87654321"
    BazBagsInventory["Player-3-0686D330"] = { label = "Bank Alt - 0686D330", copper = 12 }
    BazBagsInventory["Legacy-Realm 42"] = { label = "Legacy - Realm 42" }
    BazBagsInventory["Player-4-ABCDEF00"] = { label = "Other - Area 52" }
end
TestFire("ADDON_LOADED", "BazBags")
TestFire("PLAYER_LOGIN")
TestFire("PLAYER_ENTERING_WORLD")
local opts = host._optionsTables["BazBags-Bank"].func().args
local show, choose, use = opts.showBankAlt, opts.bankAlt, opts.useCurrentAlt
if case == "delayed" then
    assert(not host.Inventory:Character() and not show.get())
    ready = true
    TestFire("UNIT_NAME_UPDATE", "target")
    assert(not host.Inventory:Character())
    TestFire("UNIT_NAME_UPDATE", "player")
    local player = assert(host.Inventory:Character(), "blank realm dropped valid GUID")
    assert(player.label == "Same Surname" and player.copper == 12345)
    assert(player.bags.items[1].id == 901 and not player.bank)
    assert(not choose.values()[guid] and not use.disabled())
    local message
    host.Print = function(_, text) message = text end
    use.func()
    assert(message == "Bank alt set to Same Surname.")
    assert(show.get() and use.disabled() and host:Get("bankAlt") == guid)
    assert(choose.values()[""] == "This is your bank alt")
    ToggleAllBags()
    assert(not BazBagsBankAltTab:IsShown())
    TestMoney = 0 -- PLAYER_LOGOUT must refresh without requiring a money event
    TestItem(0, 1, 902, 4)
elseif case == "second" then
    local key = "Player-1-87654321"
    assert(show.get() and choose.get() == key and not use.disabled())
    local options = choose.values()
    assert(not options[guid] and options[key] == "Same Surname")
    assert(options["Player-3-0686D330"] == "Bank Alt" and options["Legacy-Realm 42"] == "Legacy")
    assert(options["Player-4-ABCDEF00"] == "Other - Area 52")
    assert(BazBagsInventory["Player-3-0686D330"].copper == 12)
    assert(BazBagsInventory[key].label == "Same Surname" and host:Get("bankAlt") == key)
    local alt = host.Inventory:Alt()
    assert(alt.copper == 0 and alt.bags.items[1].id == 902 and not alt.bank)
    assert(host.Inventory:Character().label == "Same Surname - East")
    assert(host.Inventory:Character().copper == 12345)
    ToggleAllBags()
    assert(BazBagsBankAltTab:IsShown())
    local b = BazBagsBankAltTab
    b.scripts.OnMouseUp(b, "LeftButton", true)
    TestAdvance(.25)
    assert(BazBagsBankDrawer:IsVisible() and BazBagsBankDrawer.status:GetText() == "Same Surname - 23 Free")
    BazBagsBankDrawer.bank.scripts.OnClick()
    assert(BazBagsBankDrawer.empty:GetText():find("Visit a banker as this alt"))
    choose.set(nil, "")
    assert(not host.Inventory:Alt())
    choose.set(nil, key)
    assert(host.Inventory:Alt() == alt)
    show.set(nil, false)
else
    assert(not show.get(), "explicit opt-out lost on reload")
    assert(use.disabled() and host.Inventory:IsBankAlt())
    assert(not host.Inventory:ShowAlt() and not choose.values()[guid])
    assert(choose.values()["Player-2-12345678"] == "Same Surname - East")
    assert(choose.values()["Player-3-0686D330"] == "Bank Alt")
    assert(host.Inventory:Character().label == "Same Surname")
    realm = guid:sub(-8)
    TestFire("UNIT_NAME_UPDATE", "player")
    assert(host.Inventory:Character().label == "Same Surname")
    realm = "Area 52"
    TestFire("UNIT_NAME_UPDATE", "player")
    assert(host.Inventory:Character().label == "Same Surname - Area 52")
    realm = ""
    TestFire("UNIT_NAME_UPDATE", "player")
    assert(host.Inventory:Character().label == "Same Surname - Area 52" and host:Get("bankAlt") == guid)
end
print("identity passed (" .. case .. ")")
