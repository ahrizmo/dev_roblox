--!strict
-- Types serveur du champ de bataille (voie, ennemi, partie infinie), partagés par BattleService et Battle/*.

local AttackCombo = require(game:GetService("ReplicatedStorage").Shared.Modules.AttackCombo)
local AttackShots = require(game:GetService("ReplicatedStorage").Shared.Modules.AttackShots)
local BattleConfig = require(game:GetService("ReplicatedStorage").Shared.Config.BattleConfig)
local BattleDifficulty = require(game:GetService("ReplicatedStorage").Shared.Modules.BattleDifficulty)
local EnemyAbilities = require(game:GetService("ReplicatedStorage").Shared.Modules.EnemyAbilities)
local MutationLogic = require(game:GetService("ReplicatedStorage").Shared.Modules.MutationLogic)

export type Slot = {
	part: BasePart,
	monsterId: string, -- "" = libre
	model: Model?,
	rarity: string,
	rank: number, -- rang de zone (ZonePower)
	level: number, -- niveau de l'espèce (MonsterLevelConfig), mis à jour quand le joueur l'améliore
	mutation: string, -- mutation active de l'espèce ("" = aucune), mise à jour quand le joueur en change
	cooldown: number, -- secondes avant le prochain coup
	stats: BattleConfig.DefenderStats?, -- monstre payant seulement : calculées d'après les autres monstres du joueur
	combo: AttackCombo.State, -- attaque longue en cours (AttackConfig.COMBOS)
}

export type Enemy = {
	model: Model,
	body: BasePart, -- partie visible principale (aspect changé par les capacités) ; = root pour un simple cube
	root: BasePart, -- partie ancrée déplacée par le serveur (le reste du modèle y est soudé)
	label: TextLabel,
	spec: BattleDifficulty.EnemySpec,
	hp: number,
	maxHp: number,
	progress: number, -- studs parcourus depuis l'apparition
	alive: boolean,
	minionWave: number, -- vague effective des sbires d'un boss (capacité Summon)
	abilityTimer: number, -- secondes avant la prochaine capacité
	abilityLeft: number, -- secondes restantes de la capacité active (0 = inactive)
	blocks: number, -- coups que le bouclier peut encore encaisser (capacité Block)
	charges: number, -- capacités à usage unique restantes (Revive, Leap, Rewind)
	frenzied: boolean, -- changement unique déjà montré au client (Frenzy, Shell, Revive, Leap, Rewind)
	status: MutationLogic.Status, -- ralentissement et brûlure en cours
	court: { Enemy }, -- sujets appelés par un roi (capacité Court)
	pulses: number, -- nombre de capacités instantanées déclenchées (attribut Pulse, effets côté client)
}

export type InfiniteRun = {
	cleared: number, -- niveau gagné en battant un boss : seul lui compte pour le record
	elapsed: number,
	kills: number,
	bosses: number,
	coins: number,
	pendingCoins: number, -- pièces gagnées pas encore versées (versées par paquets)
	creditTimer: number,
	nextBossRank: number, -- rang du prochain boss (1, 2, 3…)
	incoming: { BattleDifficulty.EnemySpec }?, -- prochains boss, déjà annoncés
	base: number, -- niveau de départ, relevé si l'équipe est renforcée en cours de partie
	level: number,
	stage: string, -- famille en cours, déjà annoncée ("" au départ)
	finished: boolean, -- records déjà enregistrés
}

export type Lane = {
	index: number,
	base: BasePart,
	origin: Vector3, -- point d'apparition au sol
	direction: Vector3, -- vers la ligne de défense (unitaire, horizontal)
	length: number, -- distance apparition -> ligne de défense
	slots: { Slot },
	owner: Player?,
	mode: string, -- "" | "Campaign" | "Infinite"
	phase: string, -- voir Remotes.BattleState
	phaseTimer: number, -- minuterie de la phase (pause, reconstruction)
	baseHp: number,
	poison: EnemyAbilities.Poison, -- poison en cours sur la base (slimes toxiques)
	enemies: { Enemy },
	shots: { AttackShots.Shot }, -- coups des monstres posés encore en vol
	spawnTimer: number,
	-- Campagne
	wave: number,
	queue: { BattleDifficulty.EnemySpec },
	waveTotal: number,
	boss: Enemy?,
	savedWave: number, -- vague sauvegardée au début de la vague en cours
	retrying: boolean, -- la pause en cours suit une défaite (relance automatique)
	-- Infini
	run: InfiniteRun?,
	-- Suivi
	dirty: boolean,
	lastSent: number,
	lastActivity: number, -- os.clock() de la dernière action ou du dernier déplacement du joueur
	lastPosition: Vector3?,
	returnTo: CFrame?, -- position du joueur quand il a rejoint (retour quand il quitte)
}

-- Un mode de jeu (Battle/CampaignMode, Battle/InfiniteMode)
export type Mode = {
	begin: (lane: Lane, player: Player) -> (), -- bouton « Commencer » (phase Setup)
	step: (lane: Lane, player: Player, dt: number) -> (), -- apparitions et minuteries (phases actives)
	onKill: (lane: Lane, player: Player, enemy: Enemy) -> (),
	onDefeat: (lane: Lane, player: Player) -> (), -- base détruite
	onRebuilt: (lane: Lane, player: Player) -> (), -- fin de la reconstruction
	next: (lane: Lane, player: Player) -> (), -- campagne : vague suivante tout de suite ; infini : rejouer
	finish: (lane: Lane, player: Player) -> (), -- le joueur quitte la voie
	fill: (lane: Lane, player: Player, state: { [string]: any }) -> (), -- complète l'état envoyé au joueur
}

return nil
