--!strict
--[[
	THE GAME'S MUSIC. To use your own songs, change the ids here and nothing else.

	Each list is a playlist: a random song starts, then the rest follow in turn.
	{ asset id, "Title", "Artist", loudness }    loudness evens out songs that are too loud or quiet

	All of these come from the free audio library in Roblox's Creator Store (publisher: APM Music).
]]
return {
	menu = {
		{ 1837768541, "Jolly Adventure", "Skip Armstrong", 1 },
		{ 1837768356, "High Score", "Peter Christiansen", 1.05 },
		{ 1837768444, "Coin Bonus", "Skip Armstrong", 1 },
	},
	battle = {
		{ 1837768494, "Battle Hero", "Skip Armstrong", 0.95 },
		{ 1836057274, "Electro Dungeon Game", "Sylvain Michel Ott", 0.8 },
		{ 1837768450, "Emerald Speed", "Ded Good", 1 },
		{ 1837768398, "Castle Level", "Skip Armstrong", 1.15 },
	},
	boss = {
		{ 1837768323, "Final Boss", "Skip Armstrong", 1.15 },
	},
	duel = {
		{ 1836057594, "Neo Classical Fighting Game", "Sylvain Michel Ott", 0.85 },
		{ 1837768486, "Time Attack", "Ded Good", 1.35 },
	},
	forge = {
		{ 1837768390, "Gnomes", "Ded Good", 1 },
		{ 1837768517, "Bossa Me", "Peter Christiansen", 0.9 },
	},
} :: { [string]: { { any } } }
