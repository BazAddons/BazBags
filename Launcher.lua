-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazBags: where its settings open from (BazLib's launcher): a minimap
-- button, the addon compartment menu, or off.
---------------------------------------------------------------------------
local _, private = ...
local host = BazBags
host.launcher = private.BazLauncher:Create({
    name = "BazBags", icon = "Interface\\Icons\\INV_Misc_Bag_08",
    version = function() return host.version end,
    store = function() return BazBagsDB end,
    click = function(button)
        if button == "RightButton" then host.Window:Toggle() else host:ShowOptions() end
    end,
    hints = { "Click for settings", "Right-click to open your bags" },
})
host.launcher:AddToSettings(host.settingsSpec)
host:OnInitialize(function() host.launcher:Initialize() end)
