--!strict
-- Limiteur de débit par joueur (seau à jetons), pour protéger les remotes contre le spam.
-- Usage :
--   local limiter = RateLimiter.new(10, 15) -- 10 requêtes/s en moyenne, rafale max de 15
--   if not limiter:allow(player) then return end
--   Players.PlayerRemoving:Connect(function(p) limiter:remove(p) end)

type Bucket = {
	tokens: number,
	lastRefill: number,
}

export type RateLimiter = {
	allow: (self: RateLimiter, player: Player) -> boolean,
	remove: (self: RateLimiter, player: Player) -> (),
}

local RateLimiter = {}

function RateLimiter.new(ratePerSecond: number, burst: number?): RateLimiter
	assert(ratePerSecond > 0, "ratePerSecond doit être positif")
	local capacity = burst or ratePerSecond
	local buckets: { [Player]: Bucket } = {}

	local limiter = {}

	function limiter.allow(_self: RateLimiter, player: Player): boolean
		local now = os.clock()
		local bucket = buckets[player]
		if bucket == nil then
			bucket = { tokens = capacity, lastRefill = now }
			buckets[player] = bucket
		end

		bucket.tokens = math.min(capacity, bucket.tokens + (now - bucket.lastRefill) * ratePerSecond)
		bucket.lastRefill = now

		if bucket.tokens < 1 then
			return false
		end
		bucket.tokens -= 1
		return true
	end

	function limiter.remove(_self: RateLimiter, player: Player)
		buckets[player] = nil
	end

	return limiter :: RateLimiter
end

return table.freeze(RateLimiter)
