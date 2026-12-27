-- Copie du 26/12/2026 : code du Pavillon des événements (Hall_Events), remplacé par la Boutique (Hall_Shop).
-- Ancien état de la map : version de place 576. À recoller dans tools/studio/build_hub_town.luau pour le refaire.
-- Pavillon des événements : petit chapiteau
shop("Hall_Events", -2, 0, function(c)
	local red = hex("d23f3a")
	pavilion(c, { wall = hex("f0d9a0"), trim = hex("d8862a"), roof = red, title = "EVENTS" })
	for i = 0, 4 do
		for k = 0, 6 do
			local w = (31 - i * 5.6) / 7
			b(
				c,
				"TentStripe",
				-(31 - i * 5.6) / 2 + (k + 0.5) * w,
				12.4 + i * 2,
				10,
				w,
				2,
				20.4 - i * 3.8,
				if k % 2 == 0 then red else WHITE
			)
		end
	end
	b(c, "TentPole", 0, 22.4, 10, 0.8, 8, 0.8, C.gold)
	local flag = sub(c, "TentFlag")
	ghost(b(flag, "Cloth", 2.6, 27, 10, 4.6, 2.8, 0.3, hex("8f5fd0")));
	(flag.m :: Model).WorldPivot = c.f * CFrame.new(0.4, 28, 10)
	tag(flag.m, "DecorSway", { SwayAngle = 8, SwaySpeed = 0.4 })
	local launcher = ghost(b(c, "FireworkLauncher", 0, 30, 10, 1, 1, 1, WHITE))
	launcher.Transparency = 1
	tag(launcher, "FireworkLauncher", { Interval = 30, Height = 18 })
	counter(c, "Events", nil, 0, 11.5, 9, red, WHITE)
	npc(
		c.m,
		"Melody",
		"Weekly Event",
		"A new event every week!",
		c.f * CFrame.new(0, 0.4, 14.4),
		hex("8f5fd0"),
		hex("e0669e"),
		red
	)
	-- Roue des saisons sur le mur du fond
	local wheel = sub(c, "Wheel")
	for i = 0, 7 do
		local a = math.rad(i * 45)
		ghost(
			b(
				wheel,
				"WheelLight",
				math.sin(a) * 4,
				6 + math.cos(a) * 3.4,
				17.3,
				1.4,
				1.4,
				0.4,
				if i % 2 == 0 then hex("e2a838") else hex("d23f3a"),
				M.Neon
			)
		)
	end
	local bulbs = sub(c, "Marquee")
	for i = 0, 17 do
		local bulb = b(bulbs, "MarqueeBulb", -10.2 + i * 1.2, 12.5, 1.4, 0.5, 0.5, 0.5, hex("f0b040"), M.Neon)
		bulb:SetAttribute("Order", i)
	end
	tag(bulbs.m, "MarqueeLights", { Speed = 8 })
end)

-- DETAILS
	Hall_Events = function(c)
		-- Lambrequin du chapiteau, guirlande de coins et cimier
		local tones = { hex("d23f3a"), hex("e2a838"), hex("8f5fd0") }
		for k = 0, 11 do
			for _, side in { -1, 1 } do
				ghost(b(c, "Valance", side * 15.62, 11.6, 0.9 + k * 1.65, 0.25, 1.2, 1.2, tones[k % 3 + 1])).CastShadow =
					false
			end
		end
		for k = 0, 17 do
			ghost(b(c, "Valance", -14.6 + k * 1.72, 11.6, 20.32, 1.25, 1.2, 0.25, tones[k % 3 + 1])).CastShadow = false
		end
		cyl(c, "TentCrown", 0, 22.4, 10, 3, 0.8, C.goldDark)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				bar(c, "TentRope", Vector3.new(0, 29, 10), Vector3.new(sx * 15, 14.4, 10 + sz * 9.8), 0.25, C.rope)
				for k = 1, 4 do
					local p = Vector3.new(0, 29, 10):Lerp(Vector3.new(sx * 15, 14.4, 10 + sz * 9.8), 0.16 + k * 0.17)
					ghost(b(c, "TentPennant", p.X, p.Y - 1.3, p.Z + 0.13, 1.1, 1.2, 0.2, tones[k % 3 + 1])).CastShadow =
						false
				end
			end
		end
		-- Ballons bercés aux colonnes
		for _, side in { -1, 1 } do
			local bunch = sub(c, "Balloons")
			for i, o in { { 0, 0, 0 }, { 1.5, -1.2, 0.8 }, { -1.3, -1.5, 0.4 } } do
				local x, y, z = side * 16.6 + o[1], 9.4 + o[2], 0.6 + o[3]
				local ball = ghost(b(bunch, "Balloon", x, y, z, 2, 2, 2, tones[i]))
				ball.Shape = Enum.PartType.Ball
				bar(bunch, "BalloonString", Vector3.new(x, y, z), Vector3.new(side * 15.8, 3, 2), 0.12, CREAM)
			end
			(bunch.m :: Model).WorldPivot = c.f * CFrame.new(side * 15.8, 3, 2)
			tag(bunch.m, "DecorSway", { SwayAngle = 4, SwaySpeed = 0.22 })
		end
		-- Cadeaux empilés
		for i, g in
			{
				{ -10.4, 0.4, 12, 3, "8f5fd0" },
				{ -10.2, 3.4, 12, 2, "4fae5a" },
				{ -10.8, 0.4, 8.6, 2, "2f8fd0" },
				{ 10.5, 0.4, 11.8, 2.6, "e2a838" },
				{ 10.9, 0.4, 8.6, 1.8, "e0669e" },
			}
		do
			local x, y, z, s = g[1] :: number, g[2] :: number, g[3] :: number, g[4] :: number
			local ribbon = if i % 2 == 0 then C.gold else WHITE
			b(c, "Gift", x, y, z, s, s, s, hex(g[5] :: string))
			b(c, "GiftRibbon", x, y, z, s * 0.22, s + 0.1, s + 0.12, ribbon)
			b(c, "GiftRibbon", x, y, z, s + 0.12, s + 0.08, s * 0.22, ribbon)
		end
		b(c, "TicketRoll", 3, 3.45, 11.6, 1.1, 0.8, 1.1, C.gold)
	end,
-- FACADES et COUNTERS
1247:	Hall_Events = { trim = "a86c24", cloth = "d23f3a", plant = "e58fb6" },
2301:	Hall_Events = Vector3.new(0, 9, 11.5),
