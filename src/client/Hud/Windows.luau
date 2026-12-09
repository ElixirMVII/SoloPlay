--!strict
--[[
	Windows (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Hud.Windows (ModuleScript)
	File:        src/client/Hud/Windows.luau

	Keeps one full window open at a time (character screen, bag, later more): opening one
	closes the others.

	  Windows.register("Stats", function() closeTheStatsWindow() end)
	  Windows.opened("Stats")   -- call when it opens; every other window's close runs
]]

local Windows = {}

local closers: { [string]: () -> () } = {}

function Windows.register(name: string, close: () -> ())
	closers[name] = close
end

function Windows.opened(name: string)
	for other, close in closers do
		if other ~= name then
			close()
		end
	end
end

return Windows
