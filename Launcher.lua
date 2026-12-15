-- SPDX-License-Identifier: MIT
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
    settings = function() host:ShowOptions() end,
    rightClick = { "open your bags", function() host.Window:Toggle() end },
})
host.launcher:AddToSettings(host.settingsSpec)
host:OnInitialize(function() host.launcher:Initialize() end)
