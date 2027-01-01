-- Runs on a Roblox server: loads every uploaded model and hands them all back as one file
--IDS
local AssetService, SerializationService = game:GetService("AssetService"), game:GetService("SerializationService")
local kit, lines = Instance.new("Folder"), {}
kit.Name = "Kit"
for key, id in ids do
	local ok, model
	for _ = 1, 8 do
		ok, model = pcall(AssetService.LoadAssetAsync, AssetService, id)
		if ok then break end
		task.wait(5)
	end
	if not ok then
		table.insert(lines, `MISSING {key} {id}: {model}`)
		continue
	end
	model.Name = key
	model.Parent = kit
	local shown = 0
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
			continue
		end
		shown += 1
		if shown > 14 then continue end
		local more = if d:IsA("MeshPart")
			then `size {d.Size} at {d.Position} mesh {d.MeshId} picture {d.TextureID} colour {d.Color}`
			elseif d:IsA("Bone") then `at {d.Position}`
			else ""
		table.insert(lines, `{key} | {d.ClassName} {d:GetFullName():sub(-60)} {more}`)
	end
	table.insert(lines, `{key} has {#model:GetDescendants()} things`)
end
return { BinaryOutput = SerializationService:SerializeInstancesAsync({ kit }), ReturnValues = { lines } }
