-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazBags: settings pages
---------------------------------------------------------------------------
local host = BazBags

local INTRO = "All your bags in one window, sorted into categories. Shift+right-click an item to move it to another category or a new one of your own."

function host:RegisterBlizzardSettings()
    if self.settingsRegistered then return end
    self.settingsRegistered = true
    self:RegisterOptionsTable(self.name, { name = "BazBags", type = "group", args = {} })
    self:AddToSettings(self.name, "BazBags")

    local general = self.name .. "-General"
    self:RegisterOptionsTable(general, function()
        return self:BuildOptionsTableFromSpec(self.name, { name = "General", headers = true, intro = INTRO })
    end)
    self:AddToSettings(general, "General", self.name, 1)
end

function host:ShowOptions()
    self:OpenOptionsPanel(self.name)
end

host:OnInitialize(function() host:RegisterBlizzardSettings() end)

-- Keep an open settings page in step with changes made elsewhere.
host:OnSettingChanged(function()
    if host.RefreshVisibleOptions then host:RefreshVisibleOptions() end
end)
