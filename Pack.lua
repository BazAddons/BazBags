-- SPDX-License-Identifier: GPL-2.0-or-later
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

-- blocks: list of { count, labelWidth }.
-- opts: width, slot, gap (between slots), blockGap (between blocks),
--       labelHeight, rowGap.
-- Returns placements (one per block: x, y, cols, rows) and the height used.
function Pack.Layout(blocks, opts)
    local slot, gap = opts.slot, opts.gap
    local step = slot + gap
    local maxCols = math.max(1, math.floor((opts.width + gap) / step))
    local sized, remaining = {}, {}
    for i, block in ipairs(blocks) do
        local count = math.max(1, block.count or 1)
        local cols = math.min(count, maxCols)
        local rows = math.ceil(count / cols)
        sized[i] = {
            cols = cols, rows = rows,
            iconWidth = cols * step - gap,
            labelWidth = math.min(block.labelWidth or 0, opts.width),
            height = opts.labelHeight + rows * step - gap,
        }
        remaining[#remaining + 1] = i
    end

    local placements, y = {}, 0
    while #remaining > 0 do
        local x, rowHeight, i = 0, 0, 1
        while i <= #remaining do
            local index = remaining[i]
            local b = sized[index]
            local claim = math.max(b.iconWidth, b.labelWidth)
            if x == 0 or x + claim <= opts.width then
                placements[index] = { x = x, y = y, cols = b.cols, rows = b.rows }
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
