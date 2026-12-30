--!strict
--[[
	The appearance language. A look is a short string:
		human:    "s3 hair=short:brown hat=cap top=jersey legs=shorts held=basketball face=beard c=red/white"
		creature: "beast=wolf c=slate/white"
	s1..s6 is skin tone; c is primary/secondary colour. Only `c` is required for creatures.
	Each part name maps to pixel rows in UIAssets.HeroArt / UIAssets.CreatureArt.
]]
local LookSpec = {}

local function set(text: string): { [string]: boolean }
	local out = {}
	for w in text:gmatch("%S+") do
		out[w] = true
	end
	return out
end

LookSpec.hair = set("none short spiky long bun afro mohawk ponytail curly bob swept braids cowlick drills flow fringe hime messy sidetail super topknot twintails wild")
LookSpec.hat = set("none cap hardhat wizard crown knight ninja pirate headband halo horns chef police firehat space headphones beret hood tophat antenna laurel grad visor bandana miner feather cowl mitre scrubcap nurse straw bowler captain cowboy aviator headwrap bicorne corinthian nemes furhat uraeus bunnyears catears flower foxears foxmask goggles cloakhood kasa oni pilothelm ribbon schoolcap starpin tiara")
LookSpec.top = set("tee jersey suit robe armor coat vest hoodie uniform gi space overalls tunic apron scrubs labcoat hivis sweater toga ruff battlegi blazer haori idol jacket kimono magical mantle pilot sailor shrine")
LookSpec.legs = set("pants shorts robe boots hakama skirt stockings")
LookSpec.face = set("none beard mustache glasses shades mask eyepatch paint bigbeard blueeyes blushblue blushgreen blushred blushviolet calm fangs goldeyes greeneyes halfmask monocle redeyes scar violeteyes warpaint")
LookSpec.back = set("none cape wings pack quiver tank aura bigblade darkwings foxtails jets petals rings scarf")
LookSpec.held = set("none basketball soccer football bat stick racket sword greatsword dagger katana axe hammer spear staff wand bow blaster book camera phone mic guitar pan wrench flask gavel shield torch flag briefcase clipboard drill hose sign orb scythe trident brush coin cutlass gloves baton controller whip syringe cards puck tennis scissors broom saw shovel rake pickaxe plate mug laptop microscope stetho letter box globe ruler scale magnifier bouquet basket fish rod megaphone yarn wheel paper telescope bucket lantern trumpet clapper bone pizza cake bread key vase quill apple violin scroll crook eagle mirror playmask twinswords armcannon beamblade charms handclaws darkblade egg energy fan glowstick heartwand keystaff kunai longblade micstand naginata parasol shuriken sickle starwand")
LookSpec.beast = set("wolf cat bear bird frog turtle snake robot mech slime ghost golem eye spider bat skeleton dragon treant shark flame crystal mimic rat crab shroom bee octopus worm scorpion penguin owl bell train vault clock page elephant glider dragonling kitsune mecha ogre")

LookSpec.colors = {
	red = 0xD9404A, crimson = 0x9E2138, orange = 0xF0833A, amber = 0xF2A73B, yellow = 0xF7D94C, lime = 0xA5DB4B, green = 0x4BB35A, teal = 0x2F9E8F,
	cyan = 0x4FD6E0, sky = 0x6DB9F2, blue = 0x3F6FE0, navy = 0x2B3A78, purple = 0x7A48C9, violet = 0xA878F0, pink = 0xF28CB8, magenta = 0xD1459F,
	brown = 0x8A5A3A, tan = 0xCFA06B, white = 0xF2F2F7, silver = 0xB4BDCC, slate = 0x6B7690, black = 0x33334A, gold = 0xE8B923, cream = 0xF5E3BC,
	rust = 0xA84E2A, olive = 0x7C8442, mint = 0x8FE3B8,
} :: { [string]: number }
LookSpec.skins = { 0xFBD9BD, 0xF1BE94, 0xDB9C6C, 0xB5764A, 0x8A5535, 0x5F3A28 }

function LookSpec.parse(text: string): { [string]: any }
	local look: { [string]: any } = { skin = 2, hair = "short", hairColor = "brown", hat = "none", top = "tee", legs = "pants", face = "none", back = "none", held = "none", c1 = "blue", c2 = "white" }
	for word in text:gmatch("%S+") do
		local s = word:match("^s(%d)$")
		if s then
			look.skin = tonumber(s)
		else
			local key, value = word:match("^(%a+)=(.+)$")
			assert(key, "bad look word: " .. word)
			if key == "c" then
				local a, b = (value :: string):match("^(%a+)/?(%a*)$")
				look.c1 = a
				if b and b ~= "" then
					look.c2 = b
				end
			elseif key == "hair" then
				local style, color = (value :: string):match("^(%a+):?(%a*)$")
				look.hair = style
				if color and color ~= "" then
					look.hairColor = color
				end
			else
				look[key :: string] = value
			end
		end
	end
	return look
end

-- Returns nil when valid, otherwise the problem.
function LookSpec.check(text: string): string?
	local ok, look = pcall(LookSpec.parse, text)
	if not ok then
		return tostring(look)
	end
	for _, key in { "c1", "c2", "hairColor" } do
		if not LookSpec.colors[look[key]] then
			return "unknown colour " .. tostring(look[key])
		end
	end
	if look.beast then
		return if LookSpec.beast[look.beast] then nil else "unknown beast " .. look.beast
	end
	for _, key in { "hair", "hat", "top", "legs", "face", "back", "held" } do
		if not (LookSpec :: any)[key][look[key]] then
			return "unknown " .. key .. " " .. tostring(look[key])
		end
	end
	if not LookSpec.skins[look.skin] then
		return "unknown skin"
	end
	return nil
end

return LookSpec
