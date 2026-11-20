-- The client side of the two- and three-client check (stage 4 plan, P5;
-- the server's DevMultiClient): Studio only. It does the server's tasks
-- (DevRemotes.Dev_MultiTask) and answers with Dev_MultiReply:
--   "fire"            fire Remotes[name](...) as an honest client would;
--   "garbage"         every Remote of Remotes with garbage arguments (P1's
--                     kinds: nothing, a negative, NaN, infinity, a fraction,
--                     an unknown id, a table, too many) -- the count sent;
--   "flood"           `count` calls of Remote `name` with a bad argument,
--                     `gap` seconds apart (a bucket's and a block's test);
--   "click_at"        at the server's time `at`, a click on barrel `id` as
--                     the server gets it (Dev_MultiReply "barrel_click");
--   "announces_reset" forget the storm banners seen;
--   "announces"       the time left of the last storm banner seen, or nil.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DevMultiClient = {}

local GARBAGE = {
	{},
	{ -1 },
	{ 0 / 0 },
	{ math.huge },
	{ 1.5 },
	{ "no_such_id_42" },
	{ {} },
	{ "a", "b", "c", "d", "e", "f" },
}

function DevMultiClient.init()
	if not RunService:IsStudio() then
		return
	end
	local dev = ReplicatedStorage:WaitForChild("DevRemotes")
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local taskEvent = dev:WaitForChild("Dev_MultiTask") :: RemoteEvent
	local replyEvent = dev:WaitForChild("Dev_MultiReply") :: RemoteEvent
	local stormLeft: number? = nil
	local announce = remotes:WaitForChild("Announce") :: RemoteEvent
	announce.OnClientEvent:Connect(function(kind, _name, payload)
		if kind == "storm" and type(payload) == "table" and typeof(payload.secondsLeft) == "number" then
			stormLeft = payload.secondsLeft
		end
	end)
	taskEvent.OnClientEvent:Connect(function(token, name, ...)
		if name == "fire" then
			local remoteName, args = ..., table.pack(select(2, ...))
			local event = remotes:FindFirstChild(remoteName)
			if event ~= nil and event:IsA("RemoteEvent") then
				event:FireServer(table.unpack(args, 1, args.n))
			end
			replyEvent:FireServer(token, "sent")
		elseif name == "garbage" then
			local sent = 0
			for _, event in remotes:GetChildren() do
				if event:IsA("RemoteEvent") and event.Name ~= "State_Sync" and event.Name ~= "Announce" then
					for _, args in GARBAGE do
						event:FireServer(table.unpack(args))
						sent += 1
					end
				end
			end
			replyEvent:FireServer(token, sent)
		elseif name == "flood" then
			local remoteName, count, gap = ...
			local event = remotes:FindFirstChild(remoteName)
			if event ~= nil and event:IsA("RemoteEvent") then
				for _ = 1, count do
					event:FireServer("no_such_rarity")
					task.wait(gap)
				end
			end
			replyEvent:FireServer(token, count)
		elseif name == "click_at" then
			local id, at = ...
			while workspace:GetServerTimeNow() < at do
				task.wait()
			end
			replyEvent:FireServer("barrel_click", id)
			replyEvent:FireServer(token, "clicked")
		elseif name == "announces_reset" then
			stormLeft = nil
			replyEvent:FireServer(token, "reset")
		elseif name == "announces" then
			replyEvent:FireServer(token, stormLeft)
		end
	end)
end

return DevMultiClient
