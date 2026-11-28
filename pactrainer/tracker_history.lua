local M = {}

function M.new(capacity)
	assert(type(capacity) == "number" and capacity > 0 and capacity % 1 == 0, "capacity must be a positive integer")

	local slots = {}
	local by_frame = {}
	local oldest = 1
	local newest = 0
	local count = 0
	local history = {}

	local function previous_slot(slot)
		return slot == 1 and capacity or slot - 1
	end

	local function discard_newest()
		local entry = slots[newest]
		by_frame[entry.frame] = nil
		slots[newest] = nil
		newest = previous_slot(newest)
		count = count - 1
	end

	function history:record(frame, snapshot)
		while count > 0 and slots[newest].frame > frame do
			discard_newest()
		end

		if count > 0 and slots[newest].frame == frame then
			slots[newest].snapshot = snapshot
			by_frame[frame] = snapshot
			return
		end

		local slot
		if count < capacity then
			slot = newest % capacity + 1
			count = count + 1
		else
			slot = oldest
			by_frame[slots[slot].frame] = nil
			oldest = oldest % capacity + 1
		end

		slots[slot] = {frame = frame, snapshot = snapshot}
		by_frame[frame] = snapshot
		newest = slot
	end

	function history:restore(frame)
		local snapshot = by_frame[frame]
		if snapshot == nil then
			return nil
		end

		while count > 0 and slots[newest].frame > frame do
			discard_newest()
		end

		if count == 0 then
			oldest = 1
			newest = 0
		end

		return snapshot
	end

	function history:clear()
		slots = {}
		by_frame = {}
		oldest = 1
		newest = 0
		count = 0
	end

	return history
end

return M
