--!strict
-- Sound effects from the files that ship with Roblox, pitched into a chip-tune palette, and
-- music from the playlists in Songs.
local SoundService = game:GetService("SoundService")
local Songs = require(script.Parent.Songs)

local Sfx = { sfx = 0.7, music = 0.4, buzzing = true }

local BASE = "rbxasset://sounds/"
-- name = { file, volume, pitch, pitch spread }
local bank: { [string]: { any } } = {
	hover = { "clickfast.wav", 0.12, 1.9, 0 },
	click = { "clickfast.wav", 0.5, 1.2, 0.04 },
	back = { "clickfast.wav", 0.45, 0.85, 0.02 },
	open = { "switch.wav", 0.35, 1.3, 0.03 },
	deny = { "bass.wav", 0.35, 1.5, 0 },
	coin = { "electronicpingshort.wav", 0.35, 2.1, 0.05 },
	claim = { "electronicpingshort.wav", 0.45, 1.5, 0 },
	equip = { "unsheath.wav", 0.35, 1.4, 0.05 },
	upgrade = { "short spring sound.wav", 0.4, 1.5, 0.05 },
	shake = { "collide.wav", 0.35, 1.5, 0.15 },
	burst = { "flashbulb.wav", 0.6, 0.8, 0 },
	common = { "snap.mp3", 0.5, 1, 0 },
	slash = { "swordslash.wav", 0.22, 1.25, 0.15 },
	lunge = { "swordlunge.wav", 0.2, 1.3, 0.1 },
	hit = { "hit.wav", 0.2, 1.3, 0.2 },
	crit = { "hit.wav", 0.4, 0.9, 0.1 },
	shot = { "paintball.wav", 0.16, 1.5, 0.2 },
	magic = { "electronicpingshort.wav", 0.16, 0.8, 0.2 },
	heal = { "electronicpingshort.wav", 0.2, 1.8, 0.05 },
	shield = { "Kerplunk.wav", 0.35, 1.4, 0.1 },
	die = { "splat.wav", 0.35, 0.9, 0.1 },
	ult = { "Launching rocket.wav", 0.3, 1.8, 0.05 },
	warn = { "button.wav", 0.45, 0.7, 0 },
	thunder = { "HalloweenThunder.wav", 0.35, 1.5, 0 },
	swing = { "swoosh.wav", 0.3, 1.3, 0.2 },
	heavy = { "collide.wav", 0.35, 0.8, 0.12 },
	boom = { "impact_explosion_03.mp3", 0.3, 1.3, 0.12 },
	splash = { "impact_water.mp3", 0.22, 1.5, 0.12 },
	shatter = { "glassbreak.wav", 0.2, 1.5, 0.15 },
	zap = { "flashbulb.wav", 0.25, 1.7, 0.2 },
	jump = { "action_jump.mp3", 0.2, 1.3, 0.1 },
	land = { "action_jump_land.mp3", 0.4, 0.9, 0.1 },
	ko = { "Shoulder fired rocket.wav", 0.4, 0.8, 0 },
	combo = { "clickfast.wav", 0.2, 1.5, 0 },
	win = { "victory.wav", 0.5, 1, 0 },
	lose = { "bass.wav", 0.6, 0.6, 0 },
	step = { "bfsl-minifigfoots1.mp3", 0.2, 1.5, 0 },
}

local pools: { [string]: { Sound } } = {}
local lastPlayed: { [string]: number } = {}
local VOICES = 4

function Sfx.play(name: string, pitch: number?, volume: number?)
	local b = bank[name]
	if not b or Sfx.sfx <= 0 then
		return
	end
	local now = os.clock()
	if now - (lastPlayed[name] or 0) < 0.035 then
		return -- crowds of hits share one sound
	end
	lastPlayed[name] = now
	local pool = pools[name]
	if not pool then
		pool = {}
		pools[name] = pool
	end
	local sound: Sound? = nil
	for _, s in pool do
		if not s.IsPlaying then
			sound = s
			break
		end
	end
	if not sound then
		if #pool >= VOICES then
			sound = table.remove(pool, 1) :: Sound
			table.insert(pool, sound)
		else
			local s = Instance.new("Sound")
			s.Name = name
			s.SoundId = BASE .. b[1]
			s.Parent = SoundService
			table.insert(pool, s)
			sound = s
		end
	end
	local s = sound :: Sound
	s.Volume = b[2] * Sfx.sfx * (volume or 1)
	s.PlaybackSpeed = b[3] * (pitch or 1) * (1 + (math.random() * 2 - 1) * b[4])
	s.TimePosition = 0
	s:Play()
end

-- A little shake of the phone or the gamepad: "tap", "bump" or "boom". Off with reduced motion.
local BUZZ = { tap = "UIClick", bump = "GameplayCollision", boom = "GameplayExplosion" }
local buzzers: { [string]: any } = {}
function Sfx.buzz(kind: string)
	if not Sfx.buzzing then
		return
	end
	pcall(function() -- some devices cannot do it
		local b = buzzers[kind]
		if not b then
			b = Instance.new("HapticEffect")
			b.Type = (Enum.HapticEffectType :: any)[BUZZ[kind]]
			b.Parent = workspace
			buzzers[kind] = b
		end
		b:Play()
	end)
end

-- A rising run of pings; more notes for rarer pulls.
function Sfx.fanfare(tier: number)
	local scale = { 1, 1.125, 1.25, 1.5, 1.667, 2, 2.25, 2.5, 3, 3.333 }
	task.spawn(function()
		for i = 1, math.clamp(tier + 1, 2, #scale) do
			lastPlayed.claim = 0
			Sfx.play("claim", scale[i] * 0.62)
			task.wait(0.075)
		end
		if tier >= 5 then
			Sfx.play("win")
		end
	end)
end

-- music -------------------------------------------------------------------------
-- One station per playlist in Songs. A station that is left fades out and stops where it
-- was, and carries on from there when it is needed again.
local output: AudioDeviceOutput? = nil
type Station = { name: string, player: AudioPlayer, fader: AudioFader, at: number, level: number, on: boolean, turn: number }
local stations: { [string]: Station } = {}
local song: string? = nil

local function loadSong(s: Station)
	local list = Songs[s.name]
	s.turn += 1
	s.player.Asset = "rbxassetid://" .. list[s.at][1]
	s.player.TimePosition = 0
end

local function startSong(s: Station)
	local turn = s.turn
	task.spawn(function()
		-- a song that will not load is skipped, at most once round the playlist
		for _ = 1, #Songs[s.name] do
			local from = os.clock()
			while not s.player.IsReady and os.clock() - from < 15 do
				task.wait(0.1)
				if s.turn ~= turn or not s.on then
					return
				end
			end
			if s.player.IsReady then
				s.player:Play()
				return
			end
			s.at = s.at % #Songs[s.name] + 1
			loadSong(s)
			turn = s.turn
		end
	end)
end

local function station(name: string): Station
	local s = stations[name]
	if s then
		return s
	end
	local out = output
	if not out then
		out = Instance.new("AudioDeviceOutput")
		out.Name = "MusicOutput"
		out.Parent = SoundService
		output = out
	end
	local folder = Instance.new("Folder")
	folder.Name = "Music " .. name
	local player, fader = Instance.new("AudioPlayer"), Instance.new("AudioFader")
	player.Parent, fader.Parent = folder, folder
	fader.Volume = 0
	for _, pair in { { player, fader }, { fader, out } } do
		local wire = Instance.new("Wire")
		wire.SourceInstance, wire.TargetInstance = pair[1], pair[2]
		wire.Parent = folder
	end
	folder.Parent = SoundService
	local new: Station = { name = name, player = player, fader = fader, at = math.random(#Songs[name]), level = 0, on = false, turn = 0 }
	stations[name] = new
	loadSong(new)
	player.Ended:Connect(function()
		new.at = new.at % #Songs[name] + 1
		loadSong(new)
		if new.on then
			startSong(new)
		end
	end)
	return new
end

local fading = false
local function fade()
	if fading then
		return
	end
	fading = true
	task.spawn(function()
		while true do
			local dt = task.wait(0.03)
			local moving = false
			for _, s in stations do
				local goal = s.on and 1 or 0
				if s.level ~= goal then
					s.level = s.on and math.min(s.level + dt / 0.8, 1) or math.max(s.level - dt / 0.5, 0)
					moving = true
				end
				if not s.on and s.level == 0 and s.player.IsPlaying then
					s.player:Stop()
				end
				s.fader.Volume = s.level * Sfx.music * (Songs[s.name][s.at][4] or 1)
			end
			if not moving then
				break
			end
		end
		fading = false
	end)
end
Sfx.refresh = fade -- call after changing Sfx.music

function Sfx.song(name: string?)
	if song == name then
		return
	end
	song = name
	for _, s in stations do
		s.on = false
	end
	if name and Songs[name] then
		local s = station(name)
		s.on = true
		if name == "boss" then
			s.player.TimePosition = 0 -- every boss gets the opening
		end
		startSong(s)
	end
	fade()
	-- have the fight music ready before the first fight
	if name == "menu" then
		task.delay(4, function()
			station("battle")
			station("boss")
		end)
	end
end

-- What is playing now: title, artist.
function Sfx.nowPlaying(): (string?, string?)
	local s = song and stations[song]
	if not s then
		return nil
	end
	local entry = Songs[s.name][s.at]
	return entry[2], entry[3]
end

return Sfx
