--!strict
--[[
	MovementConfig (server only)
	Roblox path: ServerScriptService.ServerConfig.MovementConfig (ModuleScript)
	File:        src/server/ServerConfig/MovementConfig.luau

	Movement sanity checks (GDD §17.8, §21; P5-M6). ServerScriptService is never sent to
	clients, so cheaters cannot read how much slack there is. Only MovementService uses it;
	the rules are in ServerModules/MovementRules.

	How it works: each player has an allowance of studs. It grows with time at
	  (the server's Humanoid.WalkSpeed x SpeedSlack + ExtraSpeed) studs per second,
	up to BankSeconds of that, and every check spends the distance walked since the last one
	(left/right and forward/back only: falling and jumping are never counted). A move bigger
	than the allowance is pulled back. A dodge the server accepts adds its dash distance x
	DashSlack; a server teleport starts a new allowance.

	P7-M2: flying and walking through walls (see MovementRules.airStep and wallCrossing).
	P7-M5: climbing (ClimbReach).

	All numbers are starting values for playtesting. Plain data, so Lune tests can load it.
]]

local MovementConfig = table.freeze({
	-- How often every character is checked (seconds).
	CheckSeconds = 0.25,
	-- Allowed speed = WalkSpeed x SpeedSlack + ExtraSpeed (studs per second). The extra covers
	-- being pushed (by bots, doors) and sliding; it is also all a downed player (WalkSpeed 0)
	-- may move.
	SpeedSlack = 1.25,
	ExtraSpeed = 4,
	-- Unused allowance is kept up to this many seconds' worth: a lag spike that holds the
	-- character still and then sends the walk all at once is not flagged.
	BankSeconds = 1.5,
	-- A dodge the server accepts adds CombatConfig.Dodge.DashDistance x this.
	DashSlack = 1.5,
	-- After a server teleport or a new character, positions are followed without being judged
	-- for this long (the client may still send where it was before).
	TeleportGraceSeconds = 1,
	-- The same after a pull back.
	PullBackGraceSeconds = 0.5,
	-- At most one log line per player this often; the others are counted in the next line.
	LogIntervalSeconds = 2,
	-- P7-M2, flying. A root more than AirHeight studs above the solid ground under it is "in the
	-- air" (standing, the root is about 3 studs up; a jump adds about 7). The server looks
	-- AirRayStuds down for ground; none that far counts as in the air.
	AirHeight = 12,
	AirRayStuds = 60,
	-- In the air, a character must drop at least AirDrop studs every AirSeconds (a real fall
	-- drops hundreds). One that does not is flying and is pulled back to where it last stood.
	AirSeconds = 2.5,
	AirDrop = 20,
	-- P7-M2, walking through walls. A move whose line goes WallDepth studs or more into or
	-- through a solid part is pulled back. A real character's centre stays about a stud from
	-- any wall, so only a cheat gets that far.
	WallDepth = 0.5,
	-- P7-M5, climbing. A character whose root is within ClimbReach studs of a TrussPart or a
	-- part tagged Climbable is held up (a ladder is not flying). A climbing character's root
	-- stays close to the ladder, so this leaves room to spare.
	ClimbReach = 3,
})

return MovementConfig
