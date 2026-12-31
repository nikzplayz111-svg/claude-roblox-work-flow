# Everything Pixel: notes for Claude

A Roblox game, a pixel-art dungeon collector: open cases, collect heroes, build a team of five, watch
automatic battles, get loot, grow stronger. It was built in Roblox Studio by Claude for the owner of this
repository. This file is loaded at the start of every session. Read the others when you need them:

- `docs/GAME.md`: how the game is put together, system by system, with the numbers that matter
- `docs/WORKFLOW.md`: how to change, test, save and upload it, step by step
- `docs/HISTORY.md`: what was asked for and decided, what was turned down, what is still untested
- `docs/REVIEW.md`: for the reviewer of a risky change (saves, prizes, money, trades, new client requests)
- `docs/ADDING-JOBS.md`: how to add more real-world jobs as heroes
- `tools/`: the scripts used in the workflow

## The most important thing

**The real game lives in Roblox** (the place "Everything Pixel", a Team Create place on the owner's account).
`src/` is an exact copy of its scripts, made after each update. So:

1. Change scripts **in Studio** through the Roblox Studio tools, not in `src/`.
2. Then save the place, export to `src/`, commit and push (see `docs/WORKFLOW.md`).

Changing `src/` alone changes nothing in the game. `src/` is handy for reading and searching, after you made
sure it matches Studio: other people or sessions may have worked on the place since the last commit.

## Starting on a new computer

1. Call `list_roblox_studios`. If none is listed, ask the owner to open Everything Pixel in Studio and to turn
   on the MCP server in the Assistant settings. The `studio_id` is different every time; look it up.
2. Several places may be open. Work only in "Everything Pixel". Never touch the owner's other games.
3. Call `get_studio_state`. If a playtest is running that you did not start, it is the owner playing: ask
   before you click or stop anything.
4. Compare Studio with `src/` (checksums, `docs/WORKFLOW.md`). If Studio is newer, export first.
5. Game code that uses engine features changes fast: the Roblox tools ask you to look at `list_roblox_skills` and
   `get_best_practices` before planning something new. Do that.

## The owner

- Not a programmer. Explain in short, plain words, no code or jargon, and say what they will see in the game.
- Wants things done for them, not instructions, and wants it to be really good, not just present.
- Often sends several wishes in one message, or a new one while you work. Do all of them.
- When they ask for ideas, list them and wait for a yes before building.
- Likes to know what was tested and what was not. Say it honestly.

## Lines not to cross without a clear yes in the chat

- **Publishing the place.** The game is live and public since 28 December 2026 (version 199 went live on 30 December; `docs/WORKFLOW.md` says how to see which). Saving is fine (`save_place` never
  publishes); players only see what is published.
- Changing game or account settings (HTTP requests, Studio access to API services, "Allow Mesh / Image APIs"), buying
  anything, downloading files.
- Never ask for, accept or type a password or token. The owner signs in themselves.
- This repository is **public**. Never commit real names, email addresses, keys, chat logs or paths from
  someone's computer.
- Never force-push.

## Rules of the game itself

- **The server decides everything.** The client only asks and shows. Every request is checked on the server.
- **No wagering.** Roblox does not allow gambling with things of value, so nobody can stake items, heroes or coins
  in duels. The game pays the prizes. Plain trading is fine, from player level 10.
- **Coins and gems are never sold for Robux** (the owner decided that). Players swap one for the other in the shop, and swapping back
  must always lose. Only game passes cost Robux. Cases cost coins, gems or tokens, and show their exact odds. Selling coins or gems would
  make cases **paid random items** with extra Roblox rules.
- A dungeon already beaten on a difficulty pays slightly fewer coins (15%), never much less: replaying must stay worth it.
- Crafting has no luck in it, and the owner wants it that way: a recipe always makes one fixed item in one fixed rarity, and the quality
  of the work only changes its stats. Rare and better must stay hard to make.
- Strong gear should mostly come from the smithy: Epic and up drops rarely, crafting is the sure way. Some things can only be found (`Recipes.FOUND`, boss relics, the one of a kind items).
- Crafted gear is stronger than most dungeon loot (the owner asked for it): a quick craft beats loot one rarity higher.
- The art stays as it is. A finer, less pixelated look was built and the owner turned it down. What they do want is the same art as chunky 3D blocks (`Blocks`, `World`, `Board`), flat only with low effects. New creatures need an entry in `CUTS` (`SpriteArt`) for legs and tails that move.
- Joke items stay few (30). At least 8,000 crafts must be real, usable things, from weak to overpowered, the strong ones much harder to make.
- Raids: four heroes per player, 12 to 20 enemies in every fight, 40 to 50 raids that follow the levels up to 100, each one its own. The owner set all of that.
- Heroes stop at level 100 (the owner's number; it was 530 for one day). Rare loot from dungeons and raids must stay rare.
- Every dungeon and raid has 8 items of its own at 1 in 40,000 a win (`Drops.UNIQUE`), very strong but below the best wonders. Nobody can make them, and a full bag never costs a player one.
- The LOOT window shows exactly what drops. Loot chances live in `ItemData.Drops` only; the server rolls with the same numbers.
- There are exactly 50 dungeons (22 lands, 28 hidden), as the owner asked. Closed hidden dungeons stay in the data: raids and old saves use them.
- Most loot belongs to two or three dungeons, the rarest to one. Only what everybody always needs drops widely. Loot should mostly be useful to
  the player's own heroes, and the farther a dungeon is, the stronger and rarer its loot.
- The game should be slightly grindy: a beginner must not be able to craft much. Nothing may ask for something that opens later than itself.
- Roblox's own chat stays on. It starts closed; the button at the top left opens it.
- Ironman profiles buy nothing, craft nothing, trade nothing and get half the prizes. Passes never count for them.
- Passes and products on Roblox cannot be deleted once made. Look at the existing ones before creating any.
- Famous people from history are welcome (the owner asked for them), but only those who died more than 100 years ago, with a true, respectful line about each.
  No founders of religions, no recent politicians. Living or recently famous people and brands stay out without their permission, not even with a letter changed.
- Anime heroes are original people in well-known styles. Never copy a character from a show, game or comic: not the name, not the look, not the story.
- Mutations (Gold to Cosmic) must make a hero clearly stronger, base power included; the rarer, the stronger. Raids pay well in coins: more than a Nightmare run, and each raid more than the one before.
- Smith levels come fairly quickly (the owner found them too slow); what things cost keeps strong gear hard to make.
- A rarer piece of gear must be better than a commoner one of the same kind. Rarity counts more than the land it comes from.
- Leaderboards must be full at any time, also when nobody on them is playing.
- Player-written text (guild names) goes through Roblox's text filter before anyone sees it.
- No cap on heroes. Four items per hero: a weapon, two pieces of gear, one charm.
- The player must never get stuck: after a loss there is always something that makes them stronger.
- Text in the game is short, plain and concrete. No filler, no made-up-sounding names. The owner disliked those.

## Things that break saves

**The game is live, so this counts now.** Players' saves store ids. Never rename or remove hero, item, dungeon, case, quest or guild
fields and ids, nor `Config.STORE_NAME`. New profile fields go into `newProfile()` in `DataService` with a default; a
changed meaning needs a step in `migrations` and a higher `Config.DATA_VERSION`.

## Checks before every save

All in Studio's Edit mode, details in `docs/WORKFLOW.md`:

| Check | Expect |
| --- | --- |
| `Tools.Tests` `.run()`, `.more()`, `.extras()`, `.guildRaid()`, `.profiles()`, `.crafting()`, `.raids()`, `.history()`, `.gear()`, `.anime()`, `.puppets()` | 148, 60, 50, 5, 94, 71, 38, 15, 9, 7 and 3 checks, all passed. Not `run` and `profiles` at the same time, nor two of `more`, `guildRaid` and `raids` |
| `Tools.Validate.report()` | "Content OK" (about a minute) |
| `tools/studio/client-check.luau` | 54 modules, none bad |
| `tools/studio/effects-check.luau` | about 9,450 calls, 0 bad (after changing effects) |
| Play it, on desktop and on a simulated phone | looks right, console clean |

Risky changes get a second look from a fresh agent with `docs/REVIEW.md`. New server rules get a new check in `Tools.Tests`. Run slow checks side by side, and never skip them to save time.
