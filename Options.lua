-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazBags: settings pages
---------------------------------------------------------------------------
local host = BazBags

-- Split the existing spec into BazLib pages. The launcher appends its
-- own section at load time, so leave it and any new sections in General.
local PAGES = {
    { name = "General", headers = true,
      intro = "Choose how BazBags groups items, marks upgrades and shows free space." },
    { name = "Window", only = { window = true } },
    { name = "Bank", headers = true, only = { bank = true, alt = true, guild = true } },
    { name = "Tools", headers = true, only = { tools = true, gear = true, markers = true } },
    { name = "Drawers", headers = true, only = { drawers = true, tabArt = true } },
}

PAGES[1].skip = {}
for i = 2, #PAGES do
    for section in pairs(PAGES[i].only) do PAGES[1].skip[section] = true end
end

function host:RegisterBlizzardSettings()
    if self.settingsRegistered then return end
    self.settingsRegistered = true
    self:RegisterOptionsTable(self.name, { name = self.name, type = "group", args = {} })
    self:AddToSettings(self.name, self.name)

    for order, page in ipairs(PAGES) do
        local key = self.name .. "-" .. page.name
        self:RegisterOptionsTable(key, function()
            return self:BuildOptionsTableFromSpec(self.name, {
                name = page.name, only = page.only, skip = page.skip,
                headers = page.headers == true, intro = page.intro,
            })
        end)
        self:AddToSettings(key, page.name, self.name, order)
    end
end

function host:ShowOptions()
    self:OpenOptionsPanel(self.name)
end

host:OnInitialize(function() host:RegisterBlizzardSettings() end)

-- Keep an open settings page in step with changes made elsewhere.
host:OnSettingChanged(function()
    if host.RefreshVisibleOptions then host:RefreshVisibleOptions() end
end)
