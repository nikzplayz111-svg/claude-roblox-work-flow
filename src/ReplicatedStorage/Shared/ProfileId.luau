--!strict
-- One number for one profile of one player: leaderboards and guilds use it as the id. The
-- first normal profile is simply the UserId, so records from before profiles existed still fit.
local ProfileId = {}

local STEP = 1e12 -- far above any UserId
local IRON = 1000

function ProfileId.make(userId: number, slot: number, iron: boolean?): number
	return userId + (slot - 1 + (iron and IRON or 0)) * STEP
end

local function extra(id: number): number
	return math.floor((id + STEP / 2) / STEP)
end

function ProfileId.user(id: number): number
	return id - extra(id) * STEP
end

function ProfileId.iron(id: number): boolean
	return extra(id) >= IRON
end

return ProfileId
