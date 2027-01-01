-- lune run tests/run.luau
local fs, process = require("@lune/fs"), require("@lune/process")
local good, bad = 0, 0
for _, file in fs.readDir("tests/logic") do
	local name = file:match("^(.*)%.luau$")
	if not name then continue end
	local names = {}
	local cases = require("./logic/" .. name)
	for k in cases do
		table.insert(names, k)
	end
	table.sort(names)
	for _, k in names do
		local ok, err = pcall(cases[k])
		if ok then
			good += 1
		else
			bad += 1
			print(`FAIL {name}: {k}\n     {err}`)
		end
	end
end
print(`{good} passed, {bad} failed`)
if bad > 0 then process.exit(1) end
