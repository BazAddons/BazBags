-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazBags: every setting, in one spec
--
-- Each entry names its default here, beside the control that changes it.
-- Your own categories, pins, folded sections and the window's position are
-- saved too (pins, custom, folded, position) and kept by Reset all.
---------------------------------------------------------------------------
local host = BazBags

local Section, Add, Button = host:NewSettingsSpec()
local function Off() return not host:Get("enabled") end

local function Requires(...)
    local keys = { ... }
    return function()
        if Off() then return true end
        for _, key in ipairs(keys) do if not host:Get(key) then return true end end
        return false
    end
end

local function Toggle(section, key, label, desc, ...)
    Add(section, key, label, "toggle", true, { desc = desc, disabled = Requires(...) })
end

Section("general", "General", 1)
Add("general", "enabled", "Use BazBags", "toggle", true, {
    desc = "Opens BazBags instead of the game's bags, from the B key, the bag buttons and at vendors. Untick to have the game's bags back.",
})
Add("general", "showEmpty", "Show free slots", "toggle", true, { disabled = Off,
    desc = "Group free slots under Empty in your bags and bank drawers. Drop items there in your backpack or at a banker." })
Section("window", "Window", 2)
Add("window", "layout", "Layout", "select", "manual", {
    disabled = Off,
    values = { manual = "Manual", landscape = "Landscape", square = "Square", portrait = "Portrait" },
    sorting = { "manual", "landscape", "square", "portrait" },
    get = function()
        local key = host:Get("layout")
        return host.Pack.Aspect[key] and key or "manual"
    end,
    desc = "Manual uses the width you set below. The other layouts adjust columns to suit your items and screen, keeping the same icon size.",
})
Add("window", "columns", "Width", "slider", 10, { min = 6, max = 20, step = 1, live = true,
    disabled = function() return Off() or host.Pack.Aspect[host:Get("layout")] ~= nil end,
    desc = "Choose how many slots fit across each row in Manual layout." })
Add("window", "bgOpacity", "Background opacity", "slider", 1, { min = 0, max = 1, step = 0.05, format = "percent", live = true, disabled = Off,
    desc = "How see-through the window's background is: 100% is fully solid. The border and your items always stay solid." })
Add("window", "scale", "Window size", "slider", 1, { min = 0.6, max = 1.5, step = 0.05, format = "percent", live = true, disabled = Off,
    desc = "Makes the whole window, slots and text, bigger or smaller." })
Add("window", "bagSlots", "Show bag slots", "toggle", false, { disabled = Off,
    desc = "A row of your equipped bags under the search box, for swapping bags. Left-click the portrait in the corner to show or hide it." })
Add("window", "locked", "Lock position", "toggle", false, { disabled = Off,
    desc = "Stops the window being dragged by accident." })
Toggle("window", "autoVendor", "Open bags at vendors", "Show your backpack when you visit a merchant.")
Toggle("window", "autoMail", "Open bags at mailboxes", "Show your backpack when you open a mailbox.")
Toggle("window", "autoClose", "Close bags after interactions", "Close your backpack when you leave a vendor, banker or mailbox.")
Toggle("window", "showSearch", "Show search box", "Hiding the box clears the current search.")
Toggle("window", "portraitShortcuts", "Enable portrait shortcuts", "Click for equipped bags, middle-click for hidden items or right-click for settings.")
Toggle("general", "groupItems", "Group items by category", "Turn off for one continuous grid. Saved categories and hidden items are preserved.")
Toggle("general", "categoryLabels", "Show category names", "Display names above groups of items.", "groupItems")
Toggle("general", "sectionRules", "Show section dividers", "Draw lines between sections in bags and drawers.", "groupItems")
Toggle("general", "sortItems", "Sort by quality and item", "Turn off to keep slot order within each group.")
Toggle("general", "categoryMenu", "Enable category menu", "Shift+right-click an item to change its category or hide it.")
Add("general", "pouchCategory", "Profession bags get their own category", "toggle", true, { disabled = Requires("groupItems"),
    desc = "What's in an herb pouch, enchanting bag or other bag that takes one kind of item shows under the bag's name. Untick to sort it in with everything else. Either way, its free slots get their own slot under Empty, with a grayed icon of what it holds, and aren't counted in the title, since they only take that kind of item." })
Add("general", "titleFree", "Free slots in the title", "toggle", true, { disabled = Off,
    desc = "Show free general-purpose slots or Full in the backpack and bank drawer titles. Turn off to show just the name." })
Add("general", "categoriesHelp", nil, "note", nil, { style = "info",
    text = "Shift+right-click an item to move it to another category, to a new category of your own, or to Hidden. Hidden items stay out of sight; middle-click the portrait in the corner to see them. Click any section's name to fold it." })

Section("bank", "Personal bank", 3)
Add("bank", "useBank", "Use BazBags for the bank", "toggle", true, { disabled = Off,
    desc = "Shows the Bank tab and opens the drawer at a banker. Turn it off to use the game's bank. Bank Alt is separate." })
Toggle("bank", "autoBank", "Open drawer at a banker", "Turn off to open the drawer yourself with the Bank tab.", "useBank")
Toggle("bank", "bankBagSlots", "Show bank bag slots", "Show equipped bank bags and padlocks above the live grid.", "useBank")
Toggle("bank", "bankPurchase", "Enable slot purchase shortcut", "Click the first padlock for the game’s purchase controls.", "useBank", "bankBagSlots")
Toggle("bank", "bankSnapshot", "Show bank away from a banker", "Show the last visit without changing saved items.", "useBank")
Section("alt", "Bank alt", 4)
Add("alt", "showBankAlt", "Show Bank Alt tab", "toggle", false, { disabled = Off,
    desc = "Shows a tab for another character's last-seen bags, bank and carried money. The tab stays hidden while playing that character." })
Add("alt", "bankAlt", "Bank alt", "select", "", {
    disabled = function() return Off() or not host:Get("showBankAlt") end,
    values = function() return host.Inventory:Choices() end,
    get = function() return host.Inventory:Alt() and host:Get("bankAlt") or "" end,
    desc = "Choose another character recorded on this computer, or switch to the alt and use the button below.",
})
Button("alt", "useCurrentAlt", "Use this character", function() host.Inventory:UseCurrent() end, {
    disabled = function() return Off() or host.Inventory:IsBankAlt() end,
    desc = "Sets the character you're playing as your bank alt. Visit a banker to save their bank. This also turns on the Bank Alt tab for your other characters.",
})

Toggle("alt", "altMoney", "Show bank alt money", "Show carried money below the selected view.", "showBankAlt")
Toggle("alt", "mailToAlt", "Mail to Bank Alt", "Show a mailbox tab addressed to your selected bank alt.", "showBankAlt")

Section("guild", "Guild bank", 5)
Toggle("guild", "showGuildBank", "Show Guild Bank tab", "Turn off to hide the drawer and pause recording guild visits.")
Toggle("guild", "guildBanner", "Use guild banner", "Turn off to use the coin icon.", "showGuildBank")
Toggle("guild", "guildMoney", "Show guild funds", "Display the balance below the guild bank grid.", "showGuildBank")

Section("tools", "Backpack", 6)
Toggle("tools", "itemAbilities", "Show item abilities", "Show learned abilities beside Search while out of combat.")
Toggle("tools", "decipher", "Decipher", "Use Comprehend Scroll on untranslated scrolls.", "itemAbilities")
Toggle("tools", "pickLock", "Pick Lock", "Unlock a locked item in your bags.", "itemAbilities")
Toggle("tools", "disenchant", "Disenchant", "Destroy a piece of equipment to recover enchanting materials.", "itemAbilities")
Toggle("tools", "showMoney", "Show carried money", "Display your gold, silver and copper in the footer.")
Toggle("tools", "footerRule", "Show footer divider", "Draw a line above equipment and money.")

Section("markers", "Item indicators", 6.5)
Add("markers", "upgradeArrows", "Mark upgrades", "toggle", true, { disabled = Off,
    desc = "Show a green arrow on usable gear with a higher item level than your equipped item." })
Toggle("markers", "questMarks", "Mark quest items", "Show quest borders and exclamation marks on backpack items.")
Toggle("markers", "newMarks", "Highlight new items", "Show the game’s glow on newly acquired items.")
Toggle("markers", "junkMarks", "Mark vendor trash", "Show the junk icon on sellable poor-quality items at a shop.")

Section("gear", "Equipment durability", 7)
Toggle("gear", "durability", "Show equipment icons", "Show equipped items with durability beside your coins.")
Toggle("gear", "durabilityTint", "Color damaged gear", "Desaturate damaged gear and tint it from green to red.", "durability")
Toggle("gear", "gearTooltip", "Show equipment tooltips", "Hover for the item and exact durability.", "durability")
Toggle("gear", "overallDurability", "Include overall durability", "Add total equipment durability to the tooltip.", "durability", "gearTooltip")
Toggle("gear", "repairCost", "Include repair cost", "Show repair prices when available.", "durability", "gearTooltip")

Section("drawers", "Layout", 8)
Toggle("drawers", "animateDrawers", "Slide drawers open and closed", "Turn off for instant opening and closing.")
Toggle("drawers", "wideDrawers", "Widen crowded drawers", "Allow up to 14 columns. Turn off for eight columns.")
Toggle("drawers", "showTimestamps", "Show last-seen times", "Display when saved information was recorded.")
Toggle("drawers", "accessLabel", "Show Live and Read only labels", "Label the current access level in the title bar.")
Toggle("drawers", "bankHints", "Show transfer instructions", "Show instructions when the live bank bag row is hidden.")
Section("tabArt", "Side tabs", 9)
Toggle("tabArt", "tabHover", "Highlight on hover", "Light up a tab when you point to it.")
Toggle("tabArt", "tabSelection", "Highlight the open drawer", "Outline the active tab.")
