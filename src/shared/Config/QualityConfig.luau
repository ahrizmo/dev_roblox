--!strict
-- Niveaux de qualité visuelle (ReplicatedStorage.Shared.Config.QualityConfig), appliqués par le client seulement
-- (Effects/QualityManager). Module PUR (testé par la CI) : niveau à appliquer et détection d'un appareil qui rame.

export type Level = "full" | "low" | "minimal"

export type LevelDef = {
	animationDistance: number?, -- studs : au-delà, monstres et décor ne sont plus animés (nil = distance normale)
	burstFactor: number, -- part des particules gardée pour un éclat ponctuel
	decorInterval: number, -- secondes entre deux mises à jour du décor animé (0 = à chaque image)
}

export type Watch = { time: number, frames: number, slowWindows: number }

local LEVELS: { [Level]: LevelDef } = {
	full = { burstFactor = 1, decorInterval = 0 },
	low = { animationDistance = 80, burstFactor = 1 / 3, decorInterval = 0 },
	-- Coupe aussi les ombres et les effets d'écran (voir QualityManager)
	minimal = { animationDistance = 50, burstFactor = 1 / 5, decorInterval = 1 / 20 },
}

local QualityConfig = {
	LEVELS = table.freeze(LEVELS),
	WATCH_DELAY = 15, -- secondes après le chargement : les premières images sont toujours lentes
	WATCH_WINDOW = 5, -- durée d'une mesure
	SLOW_FPS = 35, -- moyenne sous laquelle une mesure est « lente »
	SLOW_WINDOWS = 3, -- mesures lentes d'affilée avant de passer en Performance
	MAX_FRAME = 1, -- image plus longue : application en arrière-plan, mesure recommencée
}

-- effects = réglage du joueur ; struggling = l'appareil a été détecté comme trop lent pendant cette session
function QualityConfig.resolve(effects: string, isTouch: boolean, struggling: boolean): Level
	if effects == "auto" then
		if not isTouch then
			return "full"
		end
		return if struggling then "minimal" else "low"
	end
	return if effects == "low" or effects == "minimal" then effects :: Level else "full"
end

function QualityConfig.newWatch(): Watch
	return { time = 0, frames = 0, slowWindows = 0 }
end

-- Ajoute une image à la mesure. Vrai quand l'appareil est trop lent depuis assez longtemps.
function QualityConfig.observe(watch: Watch, dt: number): boolean
	if dt > QualityConfig.MAX_FRAME then
		watch.time, watch.frames, watch.slowWindows = 0, 0, 0
		return false
	end
	watch.time += dt
	watch.frames += 1
	if watch.time < QualityConfig.WATCH_WINDOW then
		return false
	end
	local slow = watch.frames / watch.time < QualityConfig.SLOW_FPS
	watch.slowWindows = if slow then watch.slowWindows + 1 else 0
	watch.time, watch.frames = 0, 0
	return watch.slowWindows >= QualityConfig.SLOW_WINDOWS
end

return table.freeze(QualityConfig)
