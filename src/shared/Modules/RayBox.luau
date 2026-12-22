--!strict
-- RayBox : intersection PURE d'un rayon et d'une boîte centrée à l'origine (repère de la boîte). Sert à désigner un
-- monstre avec le curseur sans dépendre des collisions (les ennemis ont CanQuery = false). Testé par la CI.

local RayBox = {}

-- origin / direction : { x, y, z } dans le repère de la boîte ; half : demi-tailles.
-- Renvoie la distance (en longueurs de `direction`) à laquelle le rayon entre dans la boîte, ou nil.
function RayBox.hit(origin: { number }, direction: { number }, half: { number }): number?
	local near, far = 0, math.huge
	for axis = 1, 3 do
		local o, d, h = origin[axis], direction[axis], half[axis]
		if math.abs(d) < 1e-9 then
			if math.abs(o) > h then
				return nil
			end
		else
			local a, b = (-h - o) / d, (h - o) / d
			near = math.max(near, math.min(a, b))
			far = math.min(far, math.max(a, b))
			if near > far then
				return nil
			end
		end
	end
	return near
end

return table.freeze(RayBox)
