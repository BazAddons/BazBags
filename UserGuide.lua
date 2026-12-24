-- SPDX-License-Identifier: MIT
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

        { title = "Item tools and repairs", blocks = {
            { type = "paragraph", text = "Click an ability beside Search, then choose an item in your backpack. **Decipher** uses Comprehend Scroll on untranslated scrolls. **Pick Lock** opens locked items. **Disenchant** destroys the selected equipment for enchanting materials. Only learned abilities appear, and they stay hidden in combat." },
            { type = "paragraph", text = "The icons beside your coins show equipped gear. Fully repaired items keep their original colors. Damaged items turn gray beneath a green (75–99%), yellow (50–74%), orange (25–49%) or red (1–24%) tint. Strong red means broken. Hover for exact durability, overall equipment durability and the repair cost when available." },
            { type = "paragraph", text = "Use the repair controls in the merchant window to repair individual items or all your gear." },
        } },

        { title = "Bank and bank alt", blocks = {
            { type = "paragraph", text = "Point to a tab on the left edge to see its name. Click Bank to slide your bank out beside your bags, then click the same tab to close it. Scroll the item rows with your mouse wheel or drag the scrollbar. The drawer follows your backpack’s height and widens when extra columns save space on screen." },
            { type = "paragraph", text = "With {setting:useBank} on, visiting a banker opens both your bags and the live character bank. Drag items between slots, or right-click an item to transfer it. The row above the items shows your bank bags. Drag a bag onto an empty slot to equip it. Hover over the **first padlock** to see the price. Click it to open the game's bank, then use its purchase button and confirm there. BazBags returns after the purchase. If you cancel, reopen your bags to return. Turn this setting off to use the game's bank for account banking." },
            { type = "paragraph", text = "Away from a banker you can inspect the items you last saw there. The time shown is the last visit on this character. You cannot move items from a saved view." },
            { type = "paragraph", text = "The drawers share your backpack categories, sorting and folded sections. Shift+right-click to change an item’s category across all views, even from a saved view. **Empty** groups free slots and shows separate counts for profession bags. At a banker, drop an item on a compatible free slot to deposit it." },
            { type = "h3", text = "Guild Bank" },
            { type = "paragraph", text = "Open a tab at the guild bank to save a read-only copy for this character. Use **Guild Bank** beside your backpack to review it and **Next tab** to cycle through saved tabs. The footer shows when you last viewed the selected tab on the left and the latest recorded guild balance on the right. Your withdrawal limit may be lower. Use the game’s guild bank window for deposits, withdrawals and logs." },
            { type = "h3", text = "Bank alt" },
            { type = "paragraph", text = "On your bank alt, open the **Bank** tab in BazBags settings and click **Use this character**. A banker visit records the bank. This turns on {setting:showBankAlt} for your other characters. You can turn it off without clearing your selection. You can also choose a character already recorded on this computer under {setting:bankAlt}. The footer shows when you last viewed the selected bags or bank on the left and the alt’s last recorded carried money on the right. The tab stays hidden on the alt itself." },
            { type = "paragraph", text = "At a mailbox, click **Mail to Bank Alt** to open a message addressed to your selected character. Right-click items in your bags to attach them. For gold only, enter a subject and amount. You can edit the subject to help sort your mail. Review the parcel and click **Send**. For another recipient or C.O.D., use **Send Mail**. Finish or clear any existing draft first. The tab only appears when the bank alt is enabled and its name is unambiguous for this character." },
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
            { type = "paragraph", text = "Open settings with **/bazbags**, by right-clicking the bag portrait or by using the launcher. Choose **General**, **Window**, **Bank**, **Tools** or **Drawers**. Changes apply right away. Turning off a feature keeps its individual preferences." },
            { type = "h3", text = "General" },
            { type = "table", columns = { "Setting", "What it does" }, rows = {
                { "{setting:enabled}", "Opens BazBags instead of the game's bags. Untick to have the game's bags back. The other settings are grayed out while it is off." },
                { "{setting:showEmpty}", "One empty slot at the end, showing how many slots are free." },
                { "{setting:pouchCategory}", "What's in an herb pouch or other profession bag shows under the bag's name." },
                { "{setting:groupItems}", "Turn off for one grid. Hidden items stay hidden and your category assignments are saved." },
                { "{setting:categoryLabels} and {setting:sectionRules}", "Choose whether to show names and divider lines." },
                { "{setting:sortItems}", "Turn off to keep slot order in each group." },
                { "{setting:categoryMenu}", "Enable the Shift+right-click shortcut for changing categories." },
                { "{setting:titleFree}", "Show free space beside the backpack or character name. Bank Alt shows the count for the selected Bags or Bank tab." },
            } },
            { type = "paragraph", text = "Use {setting:launcherMode} to choose **Minimap button**, **Addon compartment menu** or **Off**. Left-click the launcher for settings or right-click to open your bags. Slash commands always work." },
            { type = "h3", text = "Window" },
            { type = "table", columns = { "Setting", "What it does" }, rows = {
                { "{setting:layout}", "Manual uses your saved width. Landscape, Square and Portrait adjust the columns as your bag fills or you fold sections. The shape depends on what fits. Scroll the items if the bag reaches the screen height." },
                { "{setting:columns}", "Slots across in Manual layout, from 6 to 20. Switching layouts keeps your chosen width." },
                { "{setting:bgOpacity}", "How see-through the background is. 100% is fully solid. The border and your items always stay solid." },
                { "{setting:scale}", "Makes the whole window, slots and text, bigger or smaller, from 60% to 150%." },
                { "{setting:bagSlots}", "The row of equipped bags under the search box." },
                { "{setting:locked}", "Hold Shift and drag the title bar to move the locked window." },
                { "{setting:showSearch}", "Hide the search box and clear its current filter." },
                { "{setting:portraitShortcuts}", "Use the portrait for bag slots, hidden items and settings." },
                { "{setting:autoVendor} and {setting:autoMail}", "Choose when to open the backpack automatically." },
                { "{setting:autoClose}", "Close the backpack when you leave a shop, bank or mailbox." },
            } },
            { type = "h3", text = "Bank" },
            { type = "paragraph", text = "Turn off {setting:useBank} to hide the Bank tab and use the game's bank. Bank Alt works independently. Turn on {setting:showBankAlt} and choose a character under {setting:bankAlt}. You can also click **Use this character** while playing the alt." },
            { type = "paragraph", text = "Use {setting:autoBank} to open the drawer at a banker and {setting:bankSnapshot} to see it elsewhere. The {setting:bankBagSlots} row includes the optional {setting:bankPurchase}." },
            { type = "paragraph", text = "Choose {setting:altMoney} and {setting:mailToAlt} for your bank alt. Use {setting:showGuildBank} to control guild recording and visibility. Customize the tab with {setting:guildBanner} and {setting:guildMoney}." },
            { type = "h3", text = "Tools" },
            { type = "paragraph", text = "Use {setting:itemAbilities} to control all three shortcuts or choose {setting:decipher}, {setting:pickLock} and {setting:disenchant} individually. Choose {setting:showMoney} and {setting:footerRule} for the footer. Turn off both money and equipment icons to remove the footer." },
            { type = "paragraph", text = "Adjust backpack indicators with {setting:questMarks}, {setting:newMarks} and {setting:junkMarks}." },
            { type = "paragraph", text = "With {setting:durability} enabled, choose {setting:durabilityTint} and {setting:gearTooltip}. Tooltips can include {setting:overallDurability} and {setting:repairCost}." },
            { type = "h3", text = "Drawers" },
            { type = "paragraph", text = "Use {setting:animateDrawers} for sliding motion and {setting:wideDrawers} for extra columns. Choose {setting:showTimestamps}, {setting:accessLabel} and {setting:bankHints} to control drawer text. {setting:tabHover} and {setting:tabSelection} work independently." },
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
                "The game saves these local snapshots at logout or when you reload the interface. They can be out of date until you play that character again.",
                "Your own categories, moved and hidden items, folded sections and the window's position are all saved between sessions.",
                "Your backpack stays usable while you browse a saved bank or alt.",
            } },
        } },
    },
})
