# How the game is put together

The whole game is 2D: there is no character walking around (`Players.CharacterAutoLoads` is off). Everything is drawn
with interface objects. Most files start with a comment that explains them; this page is the map.

## The big picture

```
Client (screens)  --Request:InvokeServer(action, args)-->  Main.server  -->  a Service handler
Client (State)    <-- success, result, patch ------------  (rate limit, one action at a time per player)
```

- `ReplicatedStorage.Remotes` holds `Request` (RemoteFunction) and `Push` (RemoteEvent, server to client).
- A service lists its actions in `handlers`, for example `H["item.bulk"] = function(player, args)`, and returns
  `true, result` or `false, "Message for the player."`.
- To change a profile: `Data.get(player)`, change it, then `Data.mark(player, "items", uid)`. Everything marked is sent
  back as a patch, and `Client.State` applies it. The client never changes its own copy.
- Money, items and heroes only move through `EconomyService` (`grant`, `spend`, `addItem`, `addCharacter`).
- `Main` allows bursts of 15 requests, then 7 a second. During a run it blocks changes to heroes, gear and teams.
- A new service must be added to the lists in `Main` **and** in `Tools.Bot`.

## Server: `ServerScriptService`

| Script | Job |
| --- | --- |
| `Services.DataService` | Loading and saving. One key per profile, `UpdateAsync` only, session lock, migrations. If loading fails the player is kicked rather than started from zero |
| `Services.EconomyService` | The only place that gives or takes anything |
| `Services.CaseService` | Case openings, on the same odds the client shows |
| `Services.CharacterService` | Levels, skills, evolution, prestige, awakening, release, teams |
| `Services.InventoryService` | Wearing, upgrading, selling, bulk clean-up, crafting and the forge |
| `Services.DungeonService` | Runs: builds rooms, simulates, holds the loot, pays out. Also Infinity |
| `Services.LootService` | Rolls the loot and picks most gear to suit the player's heroes. The chances are in `ItemData.Drops` |
| `Services.RaidService` | Raid groups, invitations (also from other servers), the rooms for up to four players, hired help for one player |
| `Services.DuelService` | Duels against house teams or players on the same server |
| `Services.TradeService` | Trading: any change removes both ready marks; then a pause and a second yes |
| `Services.WeeklyService` | Boss of the week, damage shared by all servers |
| `Services.GuildService` | Guilds, points, weekly chests |
| `Services.BaseService` | Bases, visits, likes |
| `Services.BoardService` | Leaderboards (OrderedDataStores) |
| `Services.QuestService` | Counts events (`bump`), pays quests, achievements, book and login rewards. Guild points listen here through `onBump` |
| `Services.LevelService` | The player's own level |
| `Services.GiftService` | Presents from the owner (`LIST`: gift id, user id, cases). With a user id: for that player, once, never in an ironman profile. Without one: for everybody, once in every profile, half in an ironman one. `everybody25` gives 25 Everyone Cases |
| `Services.FunnelService` | Tells Roblox how far each brand-new player gets (Creator Hub, Analytics, Funnel). Nine steps: joined, game loaded, pressed PLAY, opened a case, put a hero on the team, entered a dungeon, ended a run, equipped an item, entered a hidden dungeon. The server reads them from the profile; `funnel` in the profile is the last one reported. Players from before are never counted. Does nothing in Studio |
| `Services.ProfileService` | Several profiles per account: list, open, new |
| `Services.ShopService` | Shop, coin and gem swaps, settings, game passes |
| `Combat.UnitBuilder` | Turns heroes and enemies into fighters |
| `Combat.Simulator` | Runs a whole fight in a few milliseconds and returns a list of events |
| `Tools.*` | `Tests`, `Validate`, `Bot` (plays the real game rules), `JobCheck` |

## Shared: `ReplicatedStorage`

- `Shared.Config`: every tunable number that is not content. Start here for balance.
- `Shared.Stats`: the one formula for a hero's final numbers, used for fighting and for display.
- `Shared.*`: rules that server and client both need (`Bulk`, `Duos`, `Collection`, `Guilds`, `Base`, `Arena`, `Smithing`, `Crafting`,
  `PlayerLevel`, `Progress`, `Synergy`, `Rarity`, `Variation`, `Rarest`, `Fit`, `SaveCodec`, `Rng`).
- `CharacterData`: `Roster` (225 hand-written heroes; `FamousPeople` holds 45 of the 51 from history; the four `Anime…` modules hold 600 more), `Professions` + `Jobs` (real jobs), `People` (names), `Forge` (builds
  heroes from jobs, always the same for the same input), `Factory` (compiles a row), `Characters` (the database).
- `AbilityData.Ability`: the ability language. Skills, traits, item powers, blessings and boss moves are short strings that
  compile to data; `Describe` turns the same data into text, so descriptions cannot be wrong. Read its header first.
- `ItemData`, `DungeonData`, `CaseData`, `QuestData`: the content.
- `UIAssets`: all pixel art, as text. `LookSpec` describes how a look is written.

## Client: `StarterPlayerScripts.Client`

- `App`: goes between screens. A screen in `Screens/` returns `{ title, song, bare, solid, build(ctx, params) }`.
- `UI`: the kit all screens are built from. Places are `{ x, y, w, h }`: negative x or y counts from the right or bottom
  edge, `"c"` is centred, and w or h of 0 or less stretches to the far edge minus that margin.
- The look is a stone dungeon: colours in `Theme`, and in `UI` the parts `wall`, `torch`, `chain` and `rivet`. A new screen starts with
  `UI.wall(root)`; panels with `soft = true` get rivets, windows hang on chains, plain buttons are wood.
- `State`: the profile copy. `State.request(action, args)` asks the server.
- `Cards`: hero cards (with power and base power, `Stats.basePower`: level 1, no items or upgrades), item slots, reward chips, guild signs. `Sprite` draws the pixel art.
- `Effects` + `Films`: everything that flies and flashes. Films are frame-by-frame pixel animations. `Effects` lowers its own
  amount when the frame rate drops, and `UI.low` (the FX button) lowers it further. `glow`, `rays`, `embers` and `gather`
  are the light around big hits. An ultimate tints the field in the hero's rarity colour (`tint` in `Battle`).
- **Never cover the picture with black** (the owner asked for that): not between screens (`UI.wipe` slides), not while loading (`UI.loading` shows a small window after half a second), not between
  rooms (a band across the picture, the heroes run out and in) and not at an ultimate.
- **Opening cases** (`Screens.Cases`, `Reveal.backdrop`, `Reveal.field`): `crack` (3 to 5 blows, a tap is a blow, the last light is always the true best rarity, never a fake near miss), then one hero, `deal` for 2 to 10
  or `fountain` for more. `ctx.deaf` ignores the taps right after the case breaks, or fast tappers would skip the show. The server has already decided everything before the first blow.
- `Puppet`: a character in moving pieces (`SpriteArt.pieces`, cut per creature in `CUTS`): stepping legs, bending torso, arm, tail, wings, cape. `pose` for the battle, which does its own body movement; `live`
  does everything for Home and the start screen. `gaitOf`: walk, stomp, hop, float, crawl, scuttle or roll. With low effects it is one picture and an arm.
- `Moves`: the poses of every attack, kick, cheer and dodge. `Faces`: boss faces that react.
- **The block look** (the owner wanted the game to look like a trailer of coloured blocks): what matters most stands in the 3D world as real blocks, made from the same pixel pictures.
  - `Blocks`: turns a picture into blocks (`figure`, `hero`), big letters (`words`, with a dark edge), a land (`stage`: a floor of blocks that jumps and lights up, scenery, weather, `burst`), and the sun (`light`).
  - `World`: a room of blocks *behind* the interface, for cases, rare loot, the Road of History and the start screen. **Everything of the interface that lies over the middle must step aside while
    something is shown there**, or it hides it (the ten cards of `deal` once did).
  - `Board` with `solid = true`: the same for fights. Fighters, ground and scenery are blocks, and bars, numbers and effects are drawn on a clear board in front.
  - Low effects (`UI.low`, the FX button) is the old flat picture. In the middle of a fight FX takes away shadows, glow and debris at once (`Board.calm`), and the next fight is flat.
  - Items keep their colour as text: use `Sprite.number` before `SpriteArt.icon`.
- `Screens.Title`: the start screen, always first (`App.start`). `BlockTitle` builds it: a gold cube hops in and bursts, the pieces become the title, the team lands on the letters, and PLAY blows it up.
  With low effects it is the flat picture before that: the ground is cut open: people at work in the rooms under the grass, a dragon at the
  bottom. The view climbs up, the title falls into the sky, PLAY sends the team down the shaft. Its pictures are in `UIAssets.TitleArt`. `UI.bleed` lets it paint beside a phone's notch.
  The tutorial and the daily gift wait until it is gone. With motion off it stands still. Making and opening profiles is shared with `Screens.Profiles`.
- `Smithy`: draws the smithy from blocks (wall, furnace, anvil, tub, tool rack, soft light) for `Screens.Craft` and `Screens.Forge`.
- `Board`: the battlefield is a flat board in the 3D world, filmed by the real camera. See "The camera" below.
- `Screens.Battle`: plays the events back. The biggest client file.
- `LootList`: the LOOT window of dungeons and raids.
- `TeamPanel` + `Screens.Characters`: the HEROES & TEAM screen. The panel is the team half (places, formation, bonuses, pairs), the screen the list of heroes. A tapped place waits for a hero.
- `RecipeTree`: every step of a recipe down to what has to be found, with search and a list of what is still missing.
- `Guide` (tutorial in 7 steps, the last one leads to the first hidden dungeon, and the short lessons that show how to do a goal, such as the first skill upgrade), `Daily` (daily gift), `Duels` and `Social` (messages from other players), `Reveal` (big moments).
- `Songs`: the music. To change it, swap the ids there and nothing else. All songs come from Roblox's own free library.

## Content and numbers

- 27,934 heroes: 225 hand-written, 600 anime heroes, 26,809 people with real jobs, 300 "Echoes" (generated and labelled as such in the game).
- 24,842 items, 334 enemies, 50 dungeons, 45 raids, 22,216 recipes.
- Ten rarities: Common, Uncommon, Rare, Epic, Legendary, Mythic, Divine, Celestial, Transcendent, Secret. A rarer hero always
  starts stronger (`Rarity` budget).
- **Mutations** (`Shared.Variation`, saved as `v`): one hero in eight from a case has one. They add to the five main stats at every level, so to base power too:
  Gold 10%, Shadow 14%, Neon 18%, Ancient 23%, Corrupted 28%, Diamond 35%, Rainbow 45%, Galaxy 60%, Cosmic 80%, plus a small extra each. The rarer, the stronger.
- 22 lands in order: forest, castle, crypt, desert, frozen, lava, cyber, sky, shadow, cosmic (level 1 to 52), then sunken, clockwork, toybox,
  circus, sweets, dino, pirates, giant, scrap, peaks, oldgods, bottom (level 56 to 96, all in `DungeonData.DeepLands`). One or two hidden dungeons
  behind each. All 50 have four difficulties; harder ones add levels, less and less the deeper the place is, so nothing goes above 106 (`Dungeons.TOP`).
- Hero growth: level caps 20, 40, 100 by evolution; skills up to 15 (the last five at hero level 60, 70, 80, 90 and 100); five awakening stars; five prestiges at +25% each, which take level
  60, 70, 80, 90 and 100 (`Config.PRESTIGE_LEVELS`). The cap was 530 in version 131: `migrations[2]` in `DataService` brings such heroes back to 100, and they keep everything else.
- Far below a place: up to 14 levels each one costs 4.5% damage, after that every level takes 8% of what is left (`Config.FAR_BELOW`, `FAR_LOSS`). Without it a level 41
  team with good gear won at level 85, because the lands now lie only 3 or 4 levels apart. Bots reach the last land after about 215 to 250 runs, with heroes near level 70.
- Player level 10 opens trading, after roughly half an hour of play.
- Levels get slower on purpose. Heroes: `Config.xpForLevel` rises faster from level 15: about 2.8 runs a level at 40, 4.3 at 60, 7 at 80, 12 at the top. What dungeons pay follows
  `Config.xpBase`, the old curve; if both used the same one, the change would cancel itself out. The player's own level: `PlayerLevel.need`
  (about 16 minutes for a level at 20, over an hour at 50), with bigger gifts later on.

## The larger systems

- **Hidden dungeons** (`DungeonData.Hidden`, their enemies in `HiddenFoes`, both in `DeepLands` for the later lands): 28 open ones, one or two per land (`d.land`, `d.nr`, list `Hidden.open`). 60 more are closed: raids still use their rooms. The first opens when the land is
  cleared, each next one when the one before it is. They are never needed to go on. Each has its own boss, scenery, order of rooms,
  one rule for the whole run (`rule`, written in the ability language) and one thing it is best for (`pay`: more materials, more coins,
  only boots and so on). `tough` sets how hard its enemies are. Teams that just cleared the land won about 85 and 65 of 100 tries
  at the first and second. After changing a rule, a foe or `tough`, measure again with many fights; small rules can matter a lot.

- **Blessings** (`Dungeons.boons`): 26, in three tiers (common, rare, epic; weights in `Dungeons.boonTiers`). Three to choose from after
  every room, treasure included. Three other ones once per run (`run.reroll`).
- **Auto blessings** (setting `autoBoon`, off at first): the window marks the best one and takes it after a moment. `Dungeons.bestBoon`
  picks by how much each blessing raised the wins in 260 test fights, by how hurt the team is and by which rooms are left. It never
  takes a harder fight or new choices, and any tap stops it for that room. Works in raids too.
- **Harder fights** (`Dungeons.DARE`): the player may make the next room harder (+60% HP, +30% damage) for twice the loot and at least
  one rare blessing. Only in normal dungeons, never on treasure, and not offered in the very first run. Bots win 72% (elites 87%, bosses 68%);
  normal fights about 96%. At +40% HP there was no risk, bots that always took it did best.
- **Stars** (`Dungeons.stars`, profile `stars`): win, no hero down after any fight, boss within 40 seconds of fight time. Saved as bits
  per dungeon and difficulty. 3 gems each in the lands, 1 in hidden dungeons.
- **Goals** (`Quests.journey`): 44 steps, from the free cases to the bottom of the dungeon. Achievements have a screen of their own. The Home screen always shows the next one.
- **Daily gifts** wait for a player who was away; nothing starts over. Claiming all three daily quests pays a bonus (`Quests.dailyAll`).
- **Infinity dungeon** (`DungeonData.Endless`): deeper floors give more and rarer loot. A spin gives one blessing every three
  floors. Boss every tenth floor.
- **Raids** (`DungeonData.Raids`, `raid.coins`: 2,600 for the first raid, 3,300 for the third, 74,000 for the last, each at least 4% more than the one before): 45, from level 8 to 100, plus the guild raid with three other places every week, as strong as the
  heroes who enter. Each has three wings with a boss, its own rule, one thing it pays best and one prize nothing else drops (always on the
  first win, 1 in 8 after). Four heroes per player, 12 to 20 enemies in every fight, played 1.5 times as fast. `Raids.POWER` sets the enemies by number of
  players: many enemies need much health but soft hits. Simulated teams of the right level with Epic gear
  win nearly always, the last raid about half the time.
- **Raid invitations**: players on the same server get a question on screen; Roblox friends get Roblox's own message, whose launch data
  carries server and group. `RaidService.arrive` sends them to the right server. Bringing in friends from elsewhere only works in the live game and has not been tried yet.
- **What drops** (`ItemData.Drops`): chances for every room, read by the server and by the LOOT window. `Rarity.gearWeights` turns a place's
  `shift` into rarities; the best rarities gain less per step, or late places would hand out Secrets. At least one Secret in a run of the first
  land: 1 in 71,000 on Normal, 1 in 2,200 on Nightmare. The sure piece of a win is Rare or better. Epic and up is mostly for the smithy, on purpose.
- **One of a kind items** (`ItemData.Uniques`, `RaidUniques`, built in `Specials`): 8 for each of the 50 dungeons and 45 raids, 760 in all, each 1 in 40,000 for every win (loot luck helps).
  One row is a key, name, slot, icon, colour, kind and line; slot and kind make the effect (`Specials.uniqueEffect`). They grow with their hero from the start
  (`Items.tierMult`). `Loot.unique` rolls them once at the end of a won run, not in the Infinity dungeon or the guild raid. In a playtest, `Dev` with `unique = true` makes every win bring one.
- **Where things drop** (`Drops.where`): gear, materials, food and relics in a land and the hidden dungeons behind it; special pieces in two dungeons; potions in at
  most three; jokes and treasures in three down to one, the rarer the fewer. Books, keys, sigils, shards and evolution materials drop widely on purpose.
  Every info window says "Drops in ...".
- **The farther, the better** (`Drops.far`, `Items.step`): each land's gear is 2.5% stronger than the one before, and rarer. On Normal a Legendary turns up in 1.8% of the runs in the
  first land and 4.7% in the last (Nightmare 14% and 20%), an Epic in 7% and 15%. The last raid gives a Legendary in a third of the wins.
- **How strong a piece is** (`Items.stats`): growth with the wearer's level x 1.025 per land x rarity (Common 0.94 to Secret 4.3) x quality (found 1, crafted 1.12 to 1.50, `Items.quality`) x upgrades. So rarity
  beats land: an Epic from the first land is about as good as a Common from the last. `Items.viewLevel` is the level the client shows numbers for when nobody wears the piece.
- **Anime** (`Categories.anime`, source `"anime"`): twelve categories of 50 with their own family. They are not in `Categories.order` (no Echoes) and stand last in
  `Categories.all`, because names and Echoes depend on the order. A colleague of the same category can awaken them, as with jobs. Media and Anime share the Viral Spark.
  Their sprite parts are in `UIAssets.AnimeArt`; `HeroArt` and `CreatureArt` take them in.
- **Useful drops** (`Shared.Fit`, `Drops.FITS`): three of four pieces of gear are picked to suit the heroes on the team. The result screen marks an UPGRADE.
- **Crowded fights**: with more than 12 fighters `Effects` turns calm (`fx.calm`): fewer numbers at once and skill effects on a few targets only.
- **Leaderboards** (`BoardService`): a new score is written within seconds and read every 20 seconds while somebody looks, at once when a server starts, and again after 10 s if
  a read failed. Boards hold everybody, online or not: `keep` leaves a player who left on the list, and `fill` goes through all saves once for the whole game (read only;
  progress in the store `Board_Fill_v1`) and adds scores that were never written. It starts 30 s after a live server does, and never runs in Studio.
- **Chat**: Roblox's own (`TextChatService`), which filters words and knows who may chat. `Client.Main` closes it at the start and gives it the game's dark colour.
- **Boss of the week** (`DungeonData.WeekBoss`): changes Monday 00:00 UTC. Three attacks a day, sixty seconds each. Ten levels
  that all players beat together; each beaten level pays everyone who hit the boss. The total is spread over ten keys and
  written once a minute, to stay inside the DataStore limits. Last week's rewards can still be claimed.
- **Guilds** (`Shared.Guilds`): 5,000 coins to found, 30 members, points from normal play, five weekly chests, levels that give
  +1% coins and XP each. One record per guild plus one that reserves its name.
- **Hero pairs** (`Shared.Duos`): 49 pairs of categories and jobs and 13 pairs of two exact heroes (`#hero_id`, such as Napoleon and Wellington),
  which are stronger and are looked for first. Two such heroes on a team strike together now and then.
- **Road of History** (`Shared.History`, `history.claim`, `Client.HistoryRoad`): eight gifts for meeting people of the category Historical, once per profile:
  free History Cases, gems, Joan of Arc at 18, Napoleon at 32, Alexander at 40, the last gift at 50 of 51 (the secret one is not needed). Echoes do not count.
  The History Case holds only the hand-written ones (`only = "authored"`).
- **Collection** (`Shared.Collection`): a finished set in the Book gives a bonus for good. Not in duels.
- **Prestige**: a hero at the last cap goes back to level 1 with a star, a new colour and +25% main stats, and keeps gear, skill
  levels and awakening.
- **Base** (`Shared.Base`): 8 rooms, 9 pieces of furniture, 7 heroes, 8 shelf places, 34 trophies that must be won.
- **Forge** (`Shared.Smithing`): heat, hammer, quench. The server works the score out again from the raw taps. Bad work is never worse than
  quick craft.
- **Recipes** (`ItemData.Recipes`): 22,216. One recipe, one fixed thing. A piece of gear has its own unless its effect can only be found, at a rarity that
  only depends on its id (found-only ones are counted here too): in each place 210 Common, 210 Uncommon, 190 Rare, 120 Epic, 70 Legendary, 35 Mythic, 17 Divine, 8 Celestial,
  3 Transcendent and 1 Secret. Every land's relic from Legendary to Secret (the first step takes a found Epic one, each later step the one below), 1,500 potions, 88 meals, 98 parts, 6 books and keys. `get(id)` builds a
  recipe, `book(tab)` lists them for the screen, `maker(material)` finds what makes an ingredient.
- **Found only** (`Recipes.FOUND`, `Recipes.foundOnly(id)`): gear with the effects echoes, command, giants, haste, greed and learning, and the special versions Chilled, Gilded, Grim, Explorer's and
  Guardian. No recipe, and the workbench cannot put these effects on either. About 3,700 things, besides the one of a kind items. Whoever already owns one keeps it.
- **Pieces** (`r.pieces`): 5,589 recipes also take finished things made before: gear from Legendary up, special pieces from Epic up, relics, wonders and a few jokes. A piece is always less rare, comes from
  the same place or an earlier one, and opens no later. Worn, locked and upgraded things are never used up. All steps together cost about 15% more than without.
- **Special pieces, wonders and jokes** (`ItemData.Specials`): 100 special pieces (ten per place: a flail, a harpoon, a chainsaw) in 50 versions, so
  5,000; the version adds a second effect, fixes the rarity, and wants a fitting potion worked into the metal (a Venomous one takes Thorn
  Potions), or an easier one while the place of that potion is still ahead. 22 wonders are one of a kind and far too strong; they are built
  around Wonder Cores, a made part. 30 jokes, most of them weak, three as strong as wonders. Nothing here
  ever drops, merges, changes its effect or goes in a bulk sale (`def.fixed`). Measured with five heroes wearing the same piece against a
  cosmic Nightmare boss: strong wonders hold 1.1 to 1.9 times what gear of their own rarity does, the best Secret ones 2.3 to 3.1 times.
- **What a rarity costs**: each one clearly more than the one below it. Epic needs fine ingots, Legendary a perfect ingot and a boss mark (10% per boss on Normal, 40% on
  Nightmare), Divine and up Nightmare Shards (one per Nightmare boss), Secret perfect ingots from ten places. The bill is `BILL`. Runs needed on Normal: Rare 4, Epic 10,
  Legendary 25 to 29, Mythic about 60; on Nightmare Divine 74, Secret 240 to 280.
- **Crafting rules** (`Shared.Crafting`, both sides use it): smith levels 1 to 20 (`profile.smith` is the XP; 825 for level 12, 2,337 for level 20; a quick craft teaches 70%). Uncommon opens at 3, Rare 6, Epic 9, Legendary
  12, Mythic 15, Divine 17, Celestial 18, Transcendent 19, Secret 20. Each level takes 2% off the coins. The first time a recipe is
  made counts double (`profile.made`). Up to 12 recipes can be pinned (`profile.pins`). The screen can make missing parts in one go.
  The READY tab lists everything from all kinds and places that can be made right now, by kind and rarity, best or easiest first.
- **Recipes open step by step** (`Recipes.CLEARS`): the three kinds of gear of a place after 1, 3 and 6 wins there, special pieces likewise. After the first win in the forest a new player
  has 111 recipes, not thousands.
- **Words about items** (`ItemData.ItemText`): what a piece is good for, where it comes from, which heroes its effect suits. All of it must be true.
- **Potions and meals** (`ItemData.Brews`): 24 kinds in 5 strengths, every pair as a mix, and 4 dishes per place. One potion and one meal per
  dungeon run (`run.start`). A stronger potion takes two of the one below, a mix takes one of each.
- **Baths** (`Items.baths`, field `b` on an item): oil attack, herbs skill power, brine defense and resistance, honey health, quicksilver
  speed. They grow with the item.
- **Workbench**: reforge (the better quality stays), quench, change the effect, merge (three spares of the same type and rarity go into a
  fourth piece, up to Epic, to Legendary from smith level 14). Worn, locked, upgraded, relic and masterwork pieces are never used up.
- Nothing can be crafted and sold for more than it cost. Keep it so when prices change: `Tests.crafting()` checks every recipe.

- **Profiles** (`Services.ProfileService`): three per account, six with the pass. `User_<id>` is the first, `User_<id>_2` the second and so
  on; `Slots_<id>` remembers which is open and which purchases were paid out. One is loaded at a time, four seconds between changes.
  Leaderboards and guilds use `Shared.ProfileId`, so profiles do not mix there. The tutorial is only
  skipped when another profile already has heroes. Profiles cannot be deleted in the game.
- **Ironman** (`Shared.Ironman`): chosen when a profile is made, never changed. No shop, passes, crafting or trading; half the coins, gems and
  tokens; 2x speed at most. `Main` blocks the actions, `Economy.reward` cuts the prizes. In a simulation of 90 runs two ironmen
  reached the last dungeon at run 74, two normal players at 35 and 60. Nobody got stuck.
- **Robux** (`Config.PASSES`, `Config.PRODUCTS`): an id of 0 hides the offer. The six passes exist on Roblox. `PRODUCTS` (coins or gems for Robux) is empty on purpose.
  The owner of the game owns every pass by default, so the shop says OWNED for them.
  Prices on screen come live from Roblox. Packs, should there ever be any, go through one `ProcessReceipt`, which answers "granted" only after the save worked and
  remembers the purchase, so nothing is paid twice.
- **Swaps** (`ItemData.Shop`, tab SWAP): 10, 55 or 200 gems cost 1,200, 6,000 or 20,000 coins, and bring 600, 4,000 or 16,000 coins.
  A gem never costs less than it brings, or players could make coins out of nothing. A check guards that.
- **Dungeons again** (`Config.REPEAT_COINS`): 0.85 of the coins once that dungeon is beaten on that difficulty. Nothing else gets less.
  Not in Infinity, raids or the boss of the week.
- **1 in X** (`Rarest.score`): the chance of that hero with that mutation in a basic case. Better cases have better odds than the badge says.
  The DETAILS button on a case lists the exact chance of every hero in it.

## The camera

- Zooming the interface itself (a UIScale on the battlefield) halved the frame rate. So the field is a `SurfaceGui` on a part far
  above the map, and only the camera moves. This costs about 2 ms a frame.
- Do not set `AlwaysOnTop` on that `SurfaceGui`: it hides the whole board.
- `Board` turns off post effects and uses the Retro tone mapper, or the colours look dull.
- In `Battle`, `cam.look` and `cam.punch` steer it. It frames the living fighters, looks at whoever uses an
  ultimate, kicks on critical hits, creeps in when a boss charges and slows down on the last kill. With reduced motion it stays still.
- Ultimates must never pause the fight. The owner asked for that.

## Known limits

- Sprites are built from many small frames, because `EditableImage` needs "Allow Mesh / Image APIs" in the game's security settings.
  Only the owner may turn that on. It would make the game faster. The code already uses it when available.
- In Studio nothing is saved unless "Enable Studio Access to API Services" is on: every playtest starts from zero.
