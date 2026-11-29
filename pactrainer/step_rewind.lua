-- Step rewind: keeps a rolling buffer of in-memory save states captured during play
-- and steps back through them one at a time on a hotkey press.
--
-- Time is measured in the controller's own ticks (one per running frame) rather than
-- the emulated frame number, so the timeline stays consistent after states are loaded.
local M = {}

function M.new(options)
	options = options or {}
	local interval = options.interval or 30   -- frames between captures
	local capacity = options.capacity or 40   -- snapshots kept
	local min_age = options.min_age or 15     -- a step lands at least this many frames back

	local snapshots = {}
	local now = 0
	local last_capture
	local key_was_pressed = false
	local rewound = 0
	local controller = {}

	-- Call once per frame.  Returns:
	--   "capture"          the caller should store(<save state>) now
	--   "rewind", data, s  load the save state data; s = total seconds rewound this session
	--   "empty"            the key was pressed but nothing old enough is recorded
	--   nil                nothing to do
	function controller:update(playing, running, key_pressed)
		local pressed = key_pressed == true
		local just_pressed = pressed and not key_was_pressed
		key_was_pressed = pressed

		if running then
			now = now + 1
		end

		if just_pressed then
			for i = #snapshots, 1, -1 do
				local snap = snapshots[i]
				if snap.tick <= now - min_age then
					for j = #snapshots, i + 1, -1 do
						snapshots[j] = nil
					end
					rewound = rewound + (now - snap.tick)
					now = snap.tick
					last_capture = snap.tick
					return "rewind", snap.data, rewound / 60
				end
			end
			return "empty"
		end

		if running and playing and (last_capture == nil or now - last_capture >= interval) then
			return "capture"
		end
	end

	function controller:store(data)
		snapshots[#snapshots + 1] = {tick = now, data = data}
		if #snapshots > capacity then
			table.remove(snapshots, 1)
		end
		last_capture = now
		rewound = 0
	end

	function controller:count()
		return #snapshots
	end

	function controller:clear()
		snapshots = {}
		last_capture = nil
		rewound = 0
	end

	return controller
end

return M
