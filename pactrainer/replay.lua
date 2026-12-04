local M = {}

function M.new()
	local captured_level
	local key_was_pressed = false
	local controller = {}

	function controller:update(mode, state, level, pills, key_pressed)
		local pressed = key_pressed == true
		local just_pressed = pressed and not key_was_pressed
		key_was_pressed = pressed

		if mode == 3 and state == 3 and pills == 0 and captured_level ~= level then
			captured_level = level
			return "save"
		end

		if mode == 3 and just_pressed then
			if captured_level == level then
				return "load"
			end
			return "unavailable"
		end
	end

	function controller:reset()
		captured_level = nil
		key_was_pressed = false
	end

	return controller
end

return M
