--!strict
--[[
	TargetSelection
	Roblox path: ReplicatedStorage.Shared.Combat.TargetSelection (ModuleScript)
	File:        src/shared/Combat/TargetSelection.luau

	The rules for soft target lock (GDD §7.3), kept free of Roblox objects so they can be
	unit-tested (tests/TargetSelection.spec.luau). TargetLockController measures each enemy
	and passes plain numbers in here.

	A candidate:
	  Angle    = how far the enemy is from the centre of the camera view, in degrees,
	             measured left/right only. 0 = straight ahead, positive = to the right.
	  Distance = studs from the player's character.
	  Visible  = no wall between the character and the enemy.

	pickBest:    the enemy closest to the centre of the view, with distance as a smaller
	             factor. Only visible enemies within range and inside the cone count.
	pickNext:    the next enemy to the right of the current one (wraps around to the left).
	checkRelease: whether a locked target must be released, and why.
]]

export type Candidate = {
	Id: string,
	Angle: number,
	Distance: number,
	Visible: boolean,
}

export type ReleaseConfig = {
	ReleaseRange: number,
	LostSightSeconds: number,
}

local TargetSelection = {}

local function isValid(candidate: Candidate, range: number, coneHalfAngle: number): boolean
	return candidate.Visible and candidate.Distance <= range and math.abs(candidate.Angle) <= coneHalfAngle
end

-- Lower is better. Being near the centre of the view matters most.
local function score(candidate: Candidate, range: number, coneHalfAngle: number, distanceWeight: number): number
	return math.abs(candidate.Angle) / coneHalfAngle + distanceWeight * candidate.Distance / range
end

function TargetSelection.pickBest(
	candidates: { Candidate },
	range: number,
	coneHalfAngle: number,
	distanceWeight: number
): Candidate?
	local best: Candidate? = nil
	local bestScore = math.huge
	for _, candidate in candidates do
		if isValid(candidate, range, coneHalfAngle) then
			local s = score(candidate, range, coneHalfAngle, distanceWeight)
			if s < bestScore then
				best, bestScore = candidate, s
			end
		end
	end
	return best
end

-- The next valid enemy to the right of `currentId`, wrapping around. nil if there is no
-- other valid enemy. If the current target is not in `candidates`, behaves like pickBest.
function TargetSelection.pickNext(
	candidates: { Candidate },
	currentId: string?,
	range: number,
	coneHalfAngle: number,
	distanceWeight: number
): Candidate?
	local current: Candidate? = nil
	local others: { Candidate } = {}
	for _, candidate in candidates do
		if candidate.Id == currentId then
			current = candidate
		elseif isValid(candidate, range, coneHalfAngle) then
			table.insert(others, candidate)
		end
	end
	if not current then
		return TargetSelection.pickBest(candidates, range, coneHalfAngle, distanceWeight)
	end
	if #others == 0 then
		return nil
	end

	-- Left to right; the same angle is ordered by distance, then id, so the order is stable.
	table.sort(others, function(a: Candidate, b: Candidate): boolean
		if a.Angle ~= b.Angle then
			return a.Angle < b.Angle
		end
		if a.Distance ~= b.Distance then
			return a.Distance < b.Distance
		end
		return a.Id < b.Id
	end)
	local currentAngle = (current :: Candidate).Angle
	for _, candidate in others do
		if candidate.Angle > currentAngle then
			return candidate
		end
	end
	return others[1] -- nothing further right: wrap around to the leftmost
end

-- Returns (reason or nil, lostSightSince). Reasons: "Gone", "TargetDied", "OutOfRange",
-- "LostSight". lostSightSince is the time the target was first not visible (nil while visible);
-- pass it back in on the next check.
function TargetSelection.checkRelease(
	exists: boolean,
	alive: boolean,
	distance: number,
	visible: boolean,
	lostSightSince: number?,
	now: number,
	config: ReleaseConfig
): (string?, number?)
	if not exists then
		return "Gone", nil
	end
	if not alive then
		return "TargetDied", nil
	end
	if distance > config.ReleaseRange then
		return "OutOfRange", nil
	end
	if visible then
		return nil, nil
	end
	local since = lostSightSince or now
	if now - since >= config.LostSightSeconds then
		return "LostSight", nil
	end
	return nil, since
end

return table.freeze(TargetSelection)
