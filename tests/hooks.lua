-- Run with tests/run.py. Two addons install around BazBags' real startup.
local startDisabled = ...
local host, window = BazBags, BazBags.Window
host.AddToSettings = function() end
BazBagsDB = { enabled = not startDisabled }
local names = { "ToggleAllBags", "OpenAllBags", "OpenBackpack", "ToggleBackpack", "ToggleBag", "OpenBag" }
local before, retained, later, calls = {}, {}, {}, {}
local marker, fail = {}, false
local function pack(...) return { n = select("#", ...), ... } end
local function earlier(name)
    return function(...)
        calls[name] = pack(...)
        if name == "OpenAllBags" and BankFrame and (...) == BankFrame then
            if fail then error("stock bag failure") end
            OpenBackpack()
            OpenBag(1)
        end
        if name == "ToggleAllBags" then
            if fail then error("earlier bag failure") end
        end
        return nil, name, false, marker, nil
    end
end
for _, name in ipairs(names) do
    before[name] = earlier(name)
    _G[name] = before[name]
end
local close = function() return "game" end
CloseAllBags = close
TestFire("ADDON_LOADED", "BazBags")
TestFire("PLAYER_LOGIN")
if startDisabled then
    assert(ToggleAllBags == before.ToggleAllBags)
    ToggleAllBags()
    assert(calls.ToggleAllBags and not window:IsShown())
    calls.ToggleAllBags = nil
    host:Set("enabled", true)
end

for _, name in ipairs(names) do
    local fn = _G[name]
    assert(fn ~= before[name] and TestSecureHooks[name] == 1)
    retained[name] = fn
    window:Hide()
    fn(0)
    TestAdvance(.05)
    assert(window:IsShown() and calls[name], name)
    fn(0)
    TestAdvance(.05)
    assert(window:IsShown() == (name:sub(1, 4) == "Open"), name)
end
for _, event in ipairs({ "MERCHANT_CLOSED", "BANKFRAME_CLOSED", "MAIL_CLOSED", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" }) do
    OpenAllBags()
    TestFire(event)
    assert(not window:IsShown(), event)
end

MerchantFrame = CreateFrame("Frame", "MerchantFrame", UIParent)
MailFrame = CreateFrame("Frame", "MailFrame", UIParent)
for _, pair in ipairs({{ MerchantFrame, "autoVendor" }, { MailFrame, "autoMail" }}) do
    host:Set(pair[2], false)
    OpenAllBags(pair[1])
    TestAdvance(.05)
    assert(not window:IsShown())
    host:Set(pair[2], true)
    OpenAllBags(pair[1])
    assert(window:IsShown())
    host:Set("autoClose", false)
    TestFire("MERCHANT_CLOSED")
    assert(window:IsShown())
    host:Set("autoClose", true)
    TestFire("MERCHANT_CLOSED")
    assert(not window:IsShown())
end
BankFrame = CreateFrame("Frame", "BankFrame", UIParent)
BankFrame:Hide()
-- During native bank initialization, neither the bag display nor any
-- nested OpenBag hook may run BazBags before Blizzard selects its tab.
local stock = { [1] = true }
function IsBagOpen(id) return stock[id] end
function CloseBag(id) stock[id] = nil end
OpenAllBags(BankFrame)
assert(not window:IsShown() and stock[1])
TestAdvance(.05)
assert(window:IsShown() and not stock[1])
window:Hide()
OpenAllBags(BankFrame)
TestFire("BANKFRAME_CLOSED")
TestAdvance(.05)
assert(not window:IsShown(), "bank closed before deferred bag opening")
host:Set("useBank", false)
local result = pack(OpenAllBags(BankFrame, true))
assert(result.n == 5 and result[2] == "OpenAllBags" and result[4] == marker)
assert(calls.OpenAllBags[1] == BankFrame and calls.OpenAllBags[2] and calls.OpenBackpack and calls.OpenBag[1] == 1)
TestAdvance(.05)
assert(not window:IsShown())
fail = true
assert(not pcall(OpenAllBags, BankFrame))
fail = false
OpenAllBags({})
assert(window:IsShown(), "stock bank pass-through leaked to another opener")
window:Hide()
host:Set("useBank", true)
local hits = 0
local function wrap(fn)
    return function(...)
        hits = hits + 1
        return fn(...)
    end
end
-- A secure post-hook stays installed and becomes idle while disabled.
for _, name in ipairs(names) do
    if name ~= "OpenBag" then
        later[name] = wrap(retained[name])
        _G[name] = later[name]
    end
end
TestFire("ADDON_LOADED", "Unrelated")
TestFire("PLAYER_ENTERING_WORLD")
assert(ToggleAllBags == later.ToggleAllBags, "later bag-key owner was replaced")
ToggleAllBags()
assert(hits == 1 and window:IsShown())
host:Set("enabled", false)
assert(not window:IsShown() and OpenBag == retained.OpenBag)
for _, name in ipairs(names) do
    assert(_G[name] == (later[name] or retained[name]))
    calls[name] = nil
    local result = pack((later[name] or retained[name])(0, nil, marker, false, nil))
    local args = calls[name]
    assert(args and args.n == 5 and args[1] == 0 and args[2] == nil and args[3] == marker
        and args[4] == false and args[5] == nil, "arguments: " .. name)
    assert(result.n == 5 and result[1] == nil and result[2] == name and result[3] == false
        and result[4] == marker and result[5] == nil, "results: " .. name)
    assert(not window:IsShown(), "retained wrapper opened BazBags: " .. name)
end

fail = true
local ok, message = pcall(ToggleAllBags)
assert(not ok and message:find("earlier bag failure"))
fail = false
assert(select(2, ToggleAllBags()) == "ToggleAllBags", "guard reset after error")

host:Set("enabled", true)
host:ResetSettings()
assert(ToggleAllBags == later.ToggleAllBags and OpenBag == retained.OpenBag)
for _, name in ipairs(names) do assert(TestSecureHooks[name] == 1) end
ToggleAllBags()
assert(window:IsShown())
ToggleAllBags()
assert(not window:IsShown())
-- A replacement that never chains must also retain ownership.
local owner = function() return "other" end
OpenBag = owner
host:Set("enabled", false)
host:Set("enabled", true)
TestFire("ADDON_LOADED", "Another")
assert(OpenBag == owner and OpenBag() == "other")
SlashCmdList.BAZBAGS("open")
assert(window:IsShown())
host.launcher:Click("RightButton")
assert(not window:IsShown())
assert(CloseAllBags == close and CloseAllBags() == "game")
print("bag hook tests passed (initially " .. (startDisabled and "off" or "on") .. ")")
