local script_directory = arg[0]:match("(.*/)") or ""
package.path = script_directory .. "../?.lua;" .. package.path

local run_log = require("pactrainer.run_log")

-- an in-memory file system so the test touches nothing on disk
local files = {}
local function open(path, mode)
	if mode == "r" and not files[path] then return nil end
	if mode == "w" or (mode == "a" and not files[path]) then files[path] = "" end
	local handle = {}
	function handle:write(...) for _, s in ipairs({...}) do files[path] = files[path] .. s end end
	function handle:lines() return files[path]:gmatch("[^\n]+") end
	function handle:close() end
	return handle
end
local removed = {}
local function remove(path) files[path] = nil; removed[#removed + 1] = path end

local clock = 1000000
local log = run_log.new({
	dir = "runs", max_age = 100, open = open, remove = remove,
	now = function() return clock end,
	date = function(t) return "day" .. t end })

-- an attempt file: header, columns, frames and events
local base = log:name(2)
assert(base == "day1000000_L002", "names carry the time and the level")
local name = log:start(base, {"level 2 attempt"})
assert(name == "day1000000_L002.txt" and log:active(), "start opens a file")
log:frame({1, 0, 2, 3, 0, 128, 196})
log:event("rewind to frame 1")
log:stop()
assert(not log:active(), "stop closes it")
local text = files["runs/" .. name]
assert(text:find("^# level 2 attempt\n# columns: frame elapsed"), "header then columns")
assert(text:find("\n1 0 2 3 0 128 196\n# rewind to frame 1\n$"), "frames and events in order")
log:frame({2})
assert(not files["runs/" .. name]:find("\n2\n"), "nothing is written after stop")

-- purge deletes only what is older than max_age, including tracked extra files
log:track(base .. ".sta")
clock = clock + 50
local newer = log:start(log:name(3))
log:stop()
assert(log:purge() == 0, "nothing is old enough yet")
clock = clock + 60     -- the first files are now 110 seconds old, the newer one 60
assert(log:purge() == 2, "the attempt and its state file are deleted")
assert(files["runs/" .. name] == nil and files["runs/" .. newer] ~= nil, "the newer file stays")
assert(not files["runs/index.txt"]:find(base), "deleted files leave the index")
assert(log:purge() == 0, "purging twice deletes nothing more")

-- no index yet is fine
assert(run_log.new({dir = "empty", open = open, remove = remove}):purge() == 0, "an empty log purges nothing")

print("run log test passed")
