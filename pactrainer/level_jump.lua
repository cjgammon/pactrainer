-- Level select: press the key to start choosing (current level + 1 first), press
-- again to step to the next available level, and it loads once you stop pressing.
local M = {}

-- available: sorted list of level numbers that have a start state.
-- delay: frames without a press before the chosen level loads.
function M.new(available, delay)
	local choosing, chosen, idle = false, nil, 0
	local was_pressed = false
	local jump = {}

	local function next_after(level)
		for _, l in ipairs(available) do
			if l > level then return l end
		end
		return available[1]
	end

	-- Call once per running frame.  Returns
	--   "choose", level  when the choice changes (show it to the player)
	--   "load", level    when the choice is final
	function jump:update(pressed, current_level)
		local just_pressed = pressed and not was_pressed
		was_pressed = pressed
		if #available == 0 then
			return nil
		end
		if just_pressed then
			chosen = choosing and next_after(chosen) or next_after(current_level or 0)
			choosing, idle = true, 0
			return "choose", chosen
		end
		if choosing and not pressed then
			idle = idle + 1
			if idle >= delay then
				choosing = false
				return "load", chosen
			end
		end
		return nil
	end

	return jump
end

return M
