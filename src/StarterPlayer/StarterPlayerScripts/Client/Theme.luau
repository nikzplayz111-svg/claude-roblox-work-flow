--!strict
-- Colours and fonts for the whole interface: stone, old bronze, wood and torchlight.
local function hex(n: number): Color3
	return Color3.fromRGB(bit32.rshift(n, 16), bit32.band(bit32.rshift(n, 8), 255), bit32.band(n, 255))
end

local Theme = {
	hex = hex,
	ink = hex(0x0F0D12), -- outlines, deepest shade
	night = hex(0x1B1922), -- screen background
	mortar = hex(0x131118), -- between the stones of a wall
	panel = hex(0x302C38),
	raised = hex(0x494453),
	slot = hex(0x1F1C25),
	trim = hex(0x8C7A5C),
	text = hex(0xF6F0DE),
	muted = hex(0xBFB4A6),
	gold = hex(0xF2BE2E),
	good = hex(0x74DB74),
	bad = hex(0xFF7272),
	info = hex(0x6DB9F2),
	coins = hex(0xF2BE2E),
	gems = hex(0x5FD0F5),
	tokens = hex(0x74DB74),
	essence = hex(0xC08CFF),
	title = Font.fromName("PressStart2P"),
	body = Font.fromName("Inconsolata", Enum.FontWeight.SemiBold),
	bold = Font.fromName("Inconsolata", Enum.FontWeight.Bold),
}

function Theme.lighter(c: Color3, t: number): Color3
	return c:Lerp(Color3.new(1, 0.97, 0.88), t)
end
function Theme.darker(c: Color3, t: number): Color3
	return c:Lerp(Theme.ink, t)
end

-- Currency icon and colour; also used for reward chips.
Theme.currency = {
	coins = { icon = "coin", color = 0xF2BE2E, name = "Coins", tip = "Earned in dungeons and quests. Opens cases and pays for upgrades." },
	gems = { icon = "gem", color = 0x5FD0F5, name = "Gems", tip = "Earned from first clears, quests and the Collection Book." },
	tokens = { icon = "sigil", color = 0x74DB74, name = "Dungeon Tokens", tip = "Dropped by bosses. Trade them in the shop." },
	essence = { icon = "spark", color = 0xC08CFF, name = "Essence", tip = "From elites, bosses and released heroes. Pays for skills and evolution." },
	xp = { icon = "star", color = 0x74DB74, name = "XP", tip = "Shared by the whole team." },
} :: { [string]: any }
Theme.currencyOrder = { "coins", "gems", "tokens", "essence" }

-- Ribbons: in use on the active team, in use somewhere else.
Theme.onTeam = Theme.hex(0x2F9A47)
Theme.otherTeam = Theme.hex(0xB5702A)

return Theme
