-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazBags: laying categories out
--
-- Each category is a block: its name above a grid of slots. A block claims
-- the width of its slots or of its name, whichever is wider, so a name is
-- never cut short. Rows fill first-fit: when the next category will not fit
-- on this row, a later one that does is pulled up into the space, so short
-- categories with long names land at the ends of rows instead of each
-- starting a half-empty row of its own.
--
-- Pure arithmetic, no frames: Window.lua measures the names and places the
-- frames where this says.
---------------------------------------------------------------------------
local host = BazBags
local Pack = {}
host.Pack = Pack

-- Targets describe the entire backpack, including its title and toolbar.
-- Manual has no target and keeps the player's saved column count.
Pack.Aspect = { landscape = 1.6, square = 1, portrait = 1 / 1.6 }

-- blocks: list of { count, labelWidth }.
-- opts: width, slot, gap (between slots), blockGap (between blocks),
--       labelHeight, rowGap.
-- Returns placements (one per block: x, y, cols, rows) and the height used.
-- A sizing pass can reuse scratch space and skip placement tables.
function Pack.Layout(blocks, opts, scratch)
    local slot, gap = opts.slot, opts.gap
    local step = slot + gap
    local maxCols = math.max(1, math.floor((opts.width + gap) / step))
    local sized = scratch and scratch.sized or {}
    local remaining = scratch and scratch.remaining or {}
    for i, block in ipairs(blocks) do
        local count = math.max(1, block.count or 1)
        local cols = math.min(count, maxCols)
        local rows = math.ceil(count / cols)
        local b = sized[i] or {}
        b.cols, b.rows = cols, rows
        b.iconWidth = cols * step - gap
        b.labelWidth = math.min(block.labelWidth or 0, opts.width)
        b.height = opts.labelHeight + rows * step - gap
        sized[i] = b
        remaining[#remaining + 1] = i
    end

    local placements, y = not scratch and {}, 0
    while #remaining > 0 do
        local x, rowHeight, i = 0, 0, 1
        while i <= #remaining do
            local index = remaining[i]
            local b = sized[index]
            local claim = math.max(b.iconWidth, b.labelWidth)
            if x == 0 or x + claim <= opts.width then
                if placements then placements[index] = { x = x, y = y, cols = b.cols, rows = b.rows } end
                x = x + claim + opts.blockGap
                rowHeight = math.max(rowHeight, b.height)
                table.remove(remaining, i)
            else
                i = i + 1
            end
        end
        y = y + rowHeight + opts.rowGap
    end
    return placements, math.max(0, y - opts.rowGap)
end
