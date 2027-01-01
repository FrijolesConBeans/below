-- Stops a publish when any script has a typing mistake
local fs, luau, process = require("@lune/fs"), require("@lune/luau"), require("@lune/process")
local bad, seen = 0, 0
local function walk(dir)
	for _, n in fs.readDir(dir) do
		local p = dir .. "/" .. n
		if fs.isDir(p) then
			walk(p)
		elseif n:match("%.luau$") then
			seen += 1
			local ok, err = pcall(luau.compile, fs.readFile(p))
			if not ok then
				bad += 1
				print(p, err)
			end
		end
	end
end
walk("src")
print(seen .. " scripts checked, " .. bad .. " broken")
if bad > 0 then process.exit(1) end
