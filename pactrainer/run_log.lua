-- A log of every level attempt, one text file per attempt, kept for a day.
--
-- Each file has a header, then one line per frame (see COLUMNS) and "#" lines for
-- events such as rewinds, deaths and level clears.  index.txt lists every file the
-- log has written with its creation time, so files older than max_age can be
-- deleted without listing the directory (which plain Lua cannot do).
local M = {}

M.COLUMNS = "frame elapsed level state pills pac_x pac_y blinky_x blinky_y pinky_x pinky_y inky_x inky_y clyde_x clyde_y held timing"

-- options: dir (must exist), max_age (seconds), now (returns epoch seconds),
-- date (formats epoch for file names), open, remove (io.open / os.remove)
function M.new(options)
	local dir = options.dir
	local max_age = options.max_age or 24 * 60 * 60
	local now = options.now or os.time
	local date = options.date or function(t) return os.date("%Y-%m-%d_%H%M%S", t) end
	local open = options.open or io.open
	local remove = options.remove or os.remove
	local index_path = dir .. "/index.txt"
	local file
	local log = {}

	local function read_index()
		local entries = {}
		local fh = open(index_path, "r")
		if fh then
			for line in fh:lines() do
				local created, name = line:match("^(%d+) (.+)$")
				if created then
					entries[#entries + 1] = {created = tonumber(created), name = name}
				end
			end
			fh:close()
		end
		return entries
	end

	local function append_index(name)
		local fh = open(index_path, "a")
		if fh then
			fh:write(string.format("%d %s\n", now(), name))
			fh:close()
		end
	end

	-- Delete files older than max_age.  Returns how many were deleted.
	function log:purge()
		local keep, deleted = {}, 0
		local cutoff = now() - max_age
		for _, entry in ipairs(read_index()) do
			if entry.created < cutoff then
				remove(dir .. "/" .. entry.name)
				deleted = deleted + 1
			else
				keep[#keep + 1] = entry
			end
		end
		local fh = open(index_path, "w")
		if fh then
			for _, entry in ipairs(keep) do
				fh:write(string.format("%d %s\n", entry.created, entry.name))
			end
			fh:close()
		end
		return deleted
	end

	-- A new name for a level's files, e.g. "2026-11-29_202715_L002".  Files written
	-- under it must be registered with track() so purge() can find them.
	function log:name(level)
		return string.format("%s_L%03d", date(now()), level)
	end

	function log:track(file_name)
		append_index(file_name)
	end

	-- Begin a new attempt file.  header_lines are written as "# " comments.
	function log:start(base, header_lines)
		log:stop()
		local name = base .. ".txt"
		file = open(dir .. "/" .. name, "w")
		if not file then
			return nil
		end
		append_index(name)
		for _, line in ipairs(header_lines or {}) do
			file:write("# ", line, "\n")
		end
		file:write("# columns: ", M.COLUMNS, "\n")
		return name
	end

	function log:active()
		return file ~= nil
	end

	function log:frame(values)
		if file then
			file:write(table.concat(values, " "), "\n")
		end
	end

	function log:event(text)
		if file then
			file:write("# ", text, "\n")
		end
	end

	function log:stop()
		if file then
			file:close()
			file = nil
		end
	end

	return log
end

return M
