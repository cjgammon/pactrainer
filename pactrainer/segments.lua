-- States for MAME's LED layout elements.
--   led7seg:  bit 0 top, then clockwise (1 upper right ... 5 upper left), 6 middle, 7 decimal point
--   led14seg: bits 0-5 as led7seg, 6/7 middle bar left/right halves, 8/9 vertical middle upper/lower
local M = {}

local DIGITS = {
	["0"] = 0x3f, ["1"] = 0x06, ["2"] = 0x5b, ["3"] = 0x4f, ["4"] = 0x66,
	["5"] = 0x6d, ["6"] = 0x7d, ["7"] = 0x07, ["8"] = 0x7f, ["9"] = 0x6f,
	[" "] = 0x00, ["-"] = 0x40
}
local DECIMAL_POINT = 0x80
local MINUS = 0x0c0           -- both halves of the middle bar
local PLUS = 0x3c0            -- middle bar and vertical middle

-- Right-align `text` (digits, spaces, at most one ".") into `cells` led7seg
-- states.  A "." lights the decimal point of the digit before it.
function M.number(text, cells)
	local states = {}
	for i = 1, #text do
		local ch = string.sub(text, i, i)
		if ch == "." then
			states[#states] = (states[#states] or 0) + DECIMAL_POINT  -- digits never set bit 7, so + is |
		else
			states[#states + 1] = DIGITS[ch] or 0
		end
	end
	while #states < cells do
		table.insert(states, 1, 0)
	end
	while #states > cells do
		table.remove(states, 1)
	end
	return states
end

-- led14seg state for the sign of `value`: plus, minus, or blank for zero.
function M.sign(value)
	if value > 0 then return PLUS end
	if value < 0 then return MINUS end
	return 0
end

return M
