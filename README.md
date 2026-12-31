# Everything Pixel

A pixel-art dungeon collector for Roblox. Open cases, collect heroes, build a team of five,
and watch them fight through dungeons for loot. All the code of the game is in this repository.

## What is in the game

- Cases with listed odds, opened one, ten, a hundred or as many as you can afford at a time
- Over 27,000 heroes from real jobs and hobbies, with their own looks, skills and mutations, and 600 original anime heroes
- Automatic battles and 50 dungeons (28 of them hidden), all the way to level 100, plus an endless Infinity dungeon
- 45 raids for up to four players, with 12 to 20 enemies in every fight and invitations for friends
- A list for every dungeon and raid of what it can drop, with rarities and chances. Most loot has its own two or three dungeons, most drops
  suit your heroes, and the farther you go, the stronger and rarer it gets
- A choice after every room: one of three blessings (or let the game pick), and whether the next fight is a harder one for double loot
- Three stars to earn on every difficulty of every dungeon
- Loot, four item slots per hero, and a searchable recipe book with more than 22,000 recipes: gear, relics, potions, food and the ingots they need.
  Thousands of them take things you crafted before, and a recipe tree shows every step.
  Every recipe always makes the same thing; your timing at the forge decides how high its stats are
- A smith with 20 levels who learns rarer recipes, and a workbench that improves the gear you already have
- Duels, trading from player level 10, chat, and leaderboards across all servers
- 51 people from history, from Diogenes to Napoleon, Cleopatra and Alexander the Great, with a case of their own and a road of gifts for meeting them
- Hero pairs with team-up attacks, prestige for maxed heroes, and set bonuses from the collection book
- A boss of the week that all players fight together, guilds with raids and weekly chests, and a base to decorate
- A battle camera that follows the action, and a low effects mode for weak devices
- How rare every hero is (1 in how many), shown the moment it comes out of a case
- Several save profiles per account, and an ironman mode: no buying, no crafting, no trading, half the prizes, a helmet by the name
- Six optional game passes. Coins and gems cannot be bought, only swapped for each other
- Quests, daily gifts, a tutorial, and screens that fit computers, tablets and phones

## Working on it with Claude on another computer

1. Install the Claude app, Roblox Studio and [Git](https://git-scm.com/downloads), and sign in to each.
2. Open **Everything Pixel** in Studio. In Studio's Assistant settings, turn on the MCP server, so Claude can reach the game.
3. In the Claude app, start a new Code session and send this:

   > Clone https://github.com/nikzplayz111-svg/claude-roblox-work-flow into a new folder, read CLAUDE.md and the docs folder, then
   > check that you can reach Everything Pixel in Roblox Studio.

[CLAUDE.md](CLAUDE.md) and the [docs](docs) folder explain the game, how updates are made, and what was decided so far.

## Where things are

| Folder | What it holds |
| --- | --- |
| `src/ServerScriptService/Main.server.luau` | Starts the server and checks every request from players |
| `src/ServerScriptService/Services` | Saving, cases, dungeons, raids, trading, duels, shop, quests, leaderboards |
| `src/ServerScriptService/Combat` | The battle engine. The server works out every fight |
| `src/ServerScriptService/Tools` | Tests, content checks and a bot that plays the game |
| `src/ReplicatedStorage` | Heroes, abilities, items, dungeons, cases, quests and pixel art |
| `src/StarterPlayer/StarterPlayerScripts/Client` | Everything the player sees: screens, effects, sound |
| `docs`, `CLAUDE.md` | How the game works, how updates are made, and what was decided |
| `tools` | Scripts for checking the game and copying it from Studio into this folder |

## Opening it with Rojo

[Rojo](https://rojo.space) copies these files into Roblox Studio. With Rojo and its Studio plugin installed:

```
rojo serve
```

Then press Connect in the Rojo plugin. Try it in an empty place first: Rojo replaces the scripts in the
place with the ones in this folder.

## Running the checks

In the Studio command bar:

```lua
print(require(game.ServerScriptService.Tools.Tests).run())
print(require(game.ServerScriptService.Tools.Tests).more())
print(require(game.ServerScriptService.Tools.Tests).extras())
print(require(game.ServerScriptService.Tools.Tests).guildRaid())
print(require(game.ServerScriptService.Tools.Tests).profiles())
print(require(game.ServerScriptService.Tools.Tests).crafting())
print(require(game.ServerScriptService.Tools.Tests).raids())
print(require(game.ServerScriptService.Tools.Validate).report())
```

## Good to know

- The game is live on Roblox. Saving and leaderboards work across servers only there. In Studio, progress only lasts for the session
  unless "Enable Studio Access to API Services" is on.
- Turning on "Allow Mesh / Image APIs" in Game Settings, Security lets the game draw its pixel art as real
  images instead of many small frames.
