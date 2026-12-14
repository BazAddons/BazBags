-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazBags: every setting, in one spec
--
-- Each entry names its default here, beside the control that changes it.
-- Your own categories, pins, folded sections and the window's position are
-- saved too (pins, custom, folded, position) and kept by Reset all.
---------------------------------------------------------------------------
local host = BazBags

local Section, Add = host:NewSettingsSpec()
local function Off() return not host:Get("enabled") end

Section("general", "General", 1)
Add("general", "enabled", "Use BazBags", "toggle", true, {
    desc = "Opens BazBags instead of the game's bags, from the B key, the bag buttons and at vendors. Untick to have the game's bags back.",
})
Add("general", "columns", "Width", "slider", 10, { min = 6, max = 20, step = 1, live = true, disabled = Off,
    desc = "How many slots fit across the window." })
Add("general", "showEmpty", "Show free slots", "toggle", true, { disabled = Off,
    desc = "One empty slot at the end, with the number of free slots on it. Drop an item on it to put it in your bags." })
Section("window", "Window", 2)
Add("window", "bgOpacity", "Background opacity", "slider", 1, { min = 0, max = 1, step = 0.05, format = "percent", live = true, disabled = Off,
    desc = "How see-through the window's background is: 100% is fully solid. The border and your items always stay solid." })
Add("window", "scale", "Window size", "slider", 1, { min = 0.6, max = 1.5, step = 0.05, format = "percent", live = true, disabled = Off,
    desc = "Makes the whole window, slots and text, bigger or smaller." })
Add("window", "bagSlots", "Show bag slots", "toggle", false, { disabled = Off,
    desc = "A row of your equipped bags under the search box, for swapping bags. Left-click the portrait in the corner to show or hide it." })
Add("window", "locked", "Lock position", "toggle", false, { disabled = Off,
    desc = "Stops the window being dragged by accident." })
Add("general", "pouchCategory", "Profession bags get their own category", "toggle", true, { disabled = Off,
    desc = "What's in an herb pouch, enchanting bag or other bag that takes one kind of item shows under the bag's name. Untick to sort it in with everything else. Either way, its free slots get their own slot under Empty, with a grayed icon of what it holds, and aren't counted in the title, since they only take that kind of item." })
Add("general", "upgradeArrows", "Mark upgrades", "toggle", true, { disabled = Off,
    desc = "A green arrow on gear you can use with a higher item level than what you wear in that slot. Point at it to see both levels." })
Add("general", "titleFree", "Free slots in the title", "toggle", true, { disabled = Off,
    desc = "The title says how many slots are free, as in Backpack - 4 Free, or Backpack - Full. Untick for just Backpack." })
Add("general", "categoriesHelp", nil, "note", nil, { style = "info",
    text = "Shift+right-click an item to move it to another category, to a new category of your own, or to Hidden. Hidden items stay out of sight; middle-click the portrait in the corner to see them. Click any section's name to fold it." })
