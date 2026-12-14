-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazBags: the user manual
---------------------------------------------------------------------------
local host = BazBags
if not (host and host.RegisterUserGuide) then return end

host:RegisterUserGuide(host.name, {
    title = "BazBags",
    intro = "All your bags in one window that looks like the game's own, sorted into categories whose names always fit.",
    pages = {
        { title = "Getting started", blocks = {
            { type = "paragraph", text = "BazBags takes the place of the game's bags. Open your bags the way you always do and BazBags opens instead, with everything you carry in one window." },
            { type = "list", items = {
                "Press the **B** key, or click any bag button on your action bar.",
                "Visit a vendor, the bank or a mailbox: your bags open as they normally would.",
                "Type **/bazbags open**.",
                "Right-click the BazBags minimap button.",
            } },
            { type = "paragraph", text = "Everything you know from the game's bags still works on an item: click to use it, drag it, sell it at a vendor, split a stack or link it in chat. Quality borders, stack counts, cooldowns and the new-item glow all look the same." },
            { type = "h4", text = "Closing it" },
            { type = "paragraph", text = "Press Escape, click the close button, or press the bag key again. The window also closes on its own when you walk away from a vendor, the bank or a mailbox." },
            { type = "note", style = "info", text = "Want the game's bags back? Untick {setting:enabled} in settings. Tick it again any time to switch back." },
        } },

        { title = "The window", blocks = {
            { type = "paragraph", text = "The window is built from the game's own combined backpack, so it should feel familiar right away." },
            { type = "table", columns = { "Part", "What it does" }, rows = {
                { "Title", "Says how many slots are free, as in Backpack - 4 Free, or Backpack - Full." },
                { "Search box", "The game's bag search. Items that don't match are dimmed." },
                { "Clean up button", "The game's own Clean Up Bags, at the right of the search box. It tidies and stacks the items in your actual bags." },
                { "Money", "Your gold, silver and copper, along the bottom." },
                { "Portrait", "The bag icon in the top-left corner. Click it for bag slots, hidden items and settings (see below)." },
            } },
            { type = "h3", text = "The portrait" },
            { type = "table", columns = { "Click", "What happens" }, rows = {
                { "**Left-click**", "Shows or hides your bag slots." },
                { "**Middle-click**", "Shows or hides your hidden items. The tooltip says how many there are." },
                { "**Right-click**", "Opens the settings." },
            } },
            { type = "h3", text = "Moving it" },
            { type = "paragraph", text = "Drag the window by its frame to put it where you like. It remembers the spot, and it can't be dragged off the screen. Turn on {setting:locked} to stop it moving by accident." },
            { type = "note", style = "tip", text = "BazBags opens and rearranges in combat like any other window, so you can grab a potion mid-fight." },
        } },

        { title = "Categories", blocks = {
            { type = "paragraph", text = "Every item lands in a category, and each category shows its name above its own grid of slots. A category always gets room for its whole name, so nothing is cut short. Short categories slide up to fill the end of a row, so little space goes to waste." },
            { type = "table", columns = { "Category", "What goes there" }, rows = {
                { "Hearthstone", "Your hearthstone and items that work like one." },
                { "Consumable", "Food, drink, potions, scrolls and the like." },
                { "Quest", "Items for your quests." },
                { "Weapon, Armor, Ammo", "Under the **Equipment** section." },
                { "Reagent, Trade goods, Recipe", "Under the **Crafting** section. Trade goods also takes gems and item enhancements." },
                { "Bag", "Spare bags you are carrying." },
                { "Key", "Keys." },
                { "Other", "Anything that fits nowhere else." },
                { "Junk", "Gray items that sell for something." },
                { "Empty", "Your free slots (see **Profession bags and free slots**)." },
            } },
            { type = "paragraph", text = "Categories you make yourself come first, ahead of all of these. A category with nothing in it doesn't show." },
            { type = "h3", text = "Folding a section" },
            { type = "paragraph", text = "Equipment and Crafting are sections: a heading with an arrow, holding a few categories. Click a section's name to fold it out of the way. A folded section shows how many items it holds in parentheses, and stays folded until you click it again." },
            { type = "h3", text = "Order inside a category" },
            { type = "paragraph", text = "Best quality comes first. After that, copies of the same item sit side by side, with the biggest stacks first." },
        } },

        { title = "Moving items and your own categories", blocks = {
            { type = "paragraph", text = "**Shift+right-click** any item to open its category menu. From there you can move it anywhere, and it stays where you put it." },
            { type = "table", columns = { "Menu choice", "What it does" }, rows = {
                { "Move to category", "The list of categories, with the item's current one ticked. Pick another to move it there." },
                { "Hide it", "Puts it in Hidden, out of sight (see the next page)." },
                { "New category...", "Asks for a name, makes a category of your own, and moves the item into it." },
                { "Back to its own category", "Undoes a move, so BazBags sorts it again. Only there for an item you moved." },
                { "Delete the ... category", "Removes one of your own categories. Only there for an item that is in one." },
            } },
            { type = "h3", text = "Making your own category" },
            { type = "list", items = {
                "Shift+right-click an item you want in it.",
                "Choose **New category...**.",
                "Type a name (up to 32 letters) and press Enter.",
                "Shift+right-click other items and pick your new category from **Move to category**.",
            } },
            { type = "note", style = "info", text = "A move applies to the item, not just that one slot. Move one stack of a potion and every stack of that potion follows, now and whenever you pick up more." },
            { type = "paragraph", text = "Deleting a category of your own sends everything in it back to the category it would normally be in. Nothing is lost from your bags." },
            { type = "note", style = "warning", text = "A category of your own can only be deleted from the menu of an item that is in it. If you move every item out first, keep one back to delete it with." },
        } },

        { title = "Hidden items", blocks = {
            { type = "paragraph", text = "Some things you always carry but never need to look at: a hearthstone, a fishing pole, a set of keys. Hide them and they stay out of the way." },
            { type = "list", items = {
                "**Shift+right-click** an item and choose **Hide it**.",
                "**Middle-click** the portrait to see your hidden items. They show under a **Hidden** heading at the bottom.",
                "Middle-click again, click the Hidden heading, or close your bags to put them out of sight again.",
                "To bring one back for good, Shift+right-click it while Hidden is showing and choose **Show it again**.",
            } },
            { type = "note", style = "tip", text = "Hover the portrait to see how many items you have hidden without opening them." },
        } },

        { title = "Profession bags and free slots", blocks = {
            { type = "paragraph", text = "A profession bag only takes one kind of item: an herb pouch, an enchanting bag, a mining bag, a quiver and so on." },
            { type = "paragraph", text = "With {setting:pouchCategory} on, what's in each one shows under the bag's own name, just before Empty. Turn it off and those items are sorted in with everything else. An item you moved or hid yourself still goes where you put it." },
            { type = "h3", text = "Free slots" },
            { type = "paragraph", text = "Rather than a long row of empty slots, the Empty category shows one free slot with the number of free slots on it. Drop an item on it to put it in your bags." },
            { type = "list", items = {
                "Each profession bag gets a free slot of its own beside it, with a grayed-out icon of what it holds, such as an herb.",
                "Those free slots are not counted in the title, since they only take one kind of item.",
                "Turn off {setting:showEmpty} to hide the Empty category altogether.",
            } },
            { type = "note", style = "info", text = "The number in the title is how much room you have for anything. A full title with a profession bag still showing free slots means there is only room for that bag's kind of item." },
        } },

        { title = "Bag slots", blocks = {
            { type = "paragraph", text = "Left-click the portrait, or turn on {setting:bagSlots}, to show a row of the bags you have equipped, just under the search box." },
            { type = "list", items = {
                "Drag a bag onto a slot to equip it.",
                "Drag a bag off a slot to take it out.",
                "Each bag shows how many slots it has.",
                "Hover a slot to see the bag's tooltip.",
            } },
            { type = "paragraph", text = "Where the game has a reagent bag slot, it sits a little apart at the end of the row. It only takes a reagent bag." },
        } },

        { title = "Settings", blocks = {
            { type = "paragraph", text = "Open the settings with **/bazbags**, by right-clicking the portrait, or by clicking the minimap button. Changes apply right away." },
            { type = "h3", text = "General" },
            { type = "table", columns = { "Setting", "What it does" }, rows = {
                { "{setting:enabled}", "Opens BazBags instead of the game's bags. Untick to have the game's bags back. The other settings are grayed out while it is off." },
                { "{setting:columns}", "How many slots fit across the window, from 6 to 20." },
                { "{setting:showEmpty}", "One empty slot at the end, showing how many slots are free." },
                { "{setting:pouchCategory}", "What's in an herb pouch or other profession bag shows under the bag's name." },
                { "{setting:upgradeArrows}", "A green arrow on gear you can use that beats what you wear in that slot. Point at it to see both item levels." },
                { "{setting:titleFree}", "Backpack - 4 Free in the title. Untick for just Backpack." },
            } },
            { type = "h3", text = "Window" },
            { type = "table", columns = { "Setting", "What it does" }, rows = {
                { "{setting:bgOpacity}", "How see-through the background is. 100% is fully solid. The border and your items always stay solid." },
                { "{setting:scale}", "Makes the whole window, slots and text, bigger or smaller, from 60% to 150%." },
                { "{setting:bagSlots}", "The row of equipped bags under the search box." },
                { "{setting:locked}", "Stops the window being dragged." },
            } },
            { type = "h3", text = "Launcher" },
            { type = "paragraph", text = "{setting:launcherMode} chooses where BazBags opens from: a **Minimap button**, the **Addon compartment menu**, or **Off**. Click the button for settings, or right-click it to open your bags. Slash commands always work, even with the launcher off." },
        } },

        { title = "Slash commands", blocks = {
            { type = "table", columns = { "Command", "What it does" }, rows = {
                { "**/bazbags**", "Opens the settings." },
                { "**/bazbags open**", "Opens your bags." },
                { "**/bazbags errors**", "Shows error reports you can copy and send in." },
                { "**/bazbags help**", "Lists the commands in chat." },
            } },
            { type = "paragraph", text = "**/bbags** and **/bbg** work too, with every command." },
        } },

        { title = "Good to know", blocks = {
            { type = "list", items = {
                "BazBags shows your backpack and the bags you carry. The bank still opens in the game's own window.",
                "The clean up button moves items around inside your real bags. The window is already sorted, so you only need it to tidy up stacks.",
                "Your own categories, moved and hidden items, folded sections and the window's position are all saved between sessions.",
                "Every click on an item behaves as it does in the game's bags, so your old habits keep working.",
            } },
        } },
    },
})
