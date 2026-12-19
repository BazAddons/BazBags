-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazBags: host
--
-- Saved settings, slash commands and start-up come from BazLib's BazHost.
-- Categories.lua says which category every item belongs in, Pack.lua lays
-- the categories out, and Window.lua draws the bag from the game's own
-- frame, search box, item slots and money display.
---------------------------------------------------------------------------
local _, private = ...
BazBags = private.BazHost:Create({
    title = "BazBags",
    db = "BazBagsDB",
    -- /bbg is what earlier versions answered to; it still works.
    slash = { "/bazbags", "/bbg", "/bbags" },
    keep = { "position", "pins", "custom", "folded" },
    -- Version 078 started over: settings saved by an earlier version are
    -- in a shape this one doesn't use, so they're cleared once.
    migrate = function(db)
        if db.profiles or db.cols or db.bagMode or db.customCategories or db.itemCategories then
            -- Launcher choices are independent of the old settings schema.
            local mode, minimap, angle = db.launcherMode, db.minimap, db.minimapAngle
            wipe(db)
            db.launcherMode, db.minimap, db.minimapAngle = mode, minimap, angle
        end
        -- Earlier builds could designate an alt without enabling its tab.
        -- Repair that state once, then respect the visibility switch.
        if not db.bankAltTabInitialized then
            if type(db.bankAlt) == "string" and db.bankAlt ~= "" then db.showBankAlt = true end
            db.bankAltTabInitialized = true
        end
    end,
})
