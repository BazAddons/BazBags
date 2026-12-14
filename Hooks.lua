-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazBags: opening it where the game's bags would open
--
-- The B key, the bag buttons and the game's own calls at vendors, the bank
-- and the mailbox all go through the bag-opening functions below. BazBags
-- takes them over while it is in use, and takes them again whenever
-- another addon loads, in case one set them after us. Switched off, the
-- game's own functions are put back.
--
-- CloseAllBags is left alone: the game calls it from the Edit Mode and
-- panel paths, and taking it over spreads taint there. The window closes
-- by itself instead: Escape, its close button, the bag key again, or a
-- vendor, bank or mailbox closing.
---------------------------------------------------------------------------
local host = BazBags
local Window = host.Window

local NAMES = { "ToggleAllBags", "OpenAllBags", "OpenBackpack", "ToggleBackpack", "ToggleBag", "OpenBag" }
local originals = {}
for _, name in ipairs(NAMES) do originals[name] = _G[name] end

local function Open() Window:Show() end
local function Toggle() Window:Toggle() end
local ours = {
    ToggleAllBags = Toggle, OpenAllBags = Open, OpenBackpack = Open,
    ToggleBackpack = Toggle, ToggleBag = function() Toggle() end, OpenBag = function() Open() end,
}

local Hooks = {}
host.Hooks = Hooks

function Hooks:Claim()
    if not host:IsReady() then return end
    if host:Get("enabled") then
        for _, name in ipairs(NAMES) do
            if _G[name] ~= ours[name] then
                if _G[name] then originals[name] = _G[name] end
                _G[name] = ours[name]
            end
        end
    else
        for _, name in ipairs(NAMES) do
            if _G[name] == ours[name] then _G[name] = originals[name] end
        end
        Window:Hide()
    end
end

local claimer = CreateFrame("Frame")
claimer:RegisterEvent("ADDON_LOADED")
claimer:RegisterEvent("PLAYER_ENTERING_WORLD")
claimer:SetScript("OnEvent", function() Hooks:Claim() end)

local closer = CreateFrame("Frame")
for _, event in ipairs({ "MERCHANT_CLOSED", "BANKFRAME_CLOSED", "MAIL_CLOSED", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" }) do
    pcall(closer.RegisterEvent, closer, event)
end
closer:SetScript("OnEvent", function() if host:Get("enabled") then Window:Hide() end end)

host:AddCommand("open", "open your bags", function() Window:Show() end)
host:OnInitialize(function() Hooks:Claim() end)
host:OnSettingChanged(function(key) if key == "enabled" or key == "*" then Hooks:Claim() end end)
