# How an update is made

Look, change, check, play, save, export, upload. The files in `tools/studio` are meant to be sent through `execute_luau`; always
pass `studio_id`, `datamodel_type` and a `timeout` (a call without a timeout once hung).

## 1. Is `src` the same as the game?

```
powershell -File tools/checksums.ps1
```

prints the number of scripts, their total and a list. `tools/studio/export.luau` prints the same count and total for Studio. Equal
means equal. If they differ, someone changed the game since the last commit: export first (step 6).

## 2. Change

- A bug: first make a check in `Tools.Tests` that fails because of it, then fix it. If the check never failed, it proves nothing.
- Look for the module that already does the job and extend it. Take the old way out in the same change.
- Copy `tools/studio/edit.luau` and fill in the replacements. It checks that every search text exists exactly once and that the result
  compiles, before it changes anything. If it reports an error, nothing was changed: fix it and send the whole thing again.
- New module: `Instance.new("ModuleScript")`, set name and parent, then `UpdateSourceAsync`.
- Edits made while a playtest runs only show up in the next playtest.

## 3. Check (Edit mode)

First run `tools/studio/refresh.luau`, or the tests use old code. Then, side by side in one message:

```lua
return require(game.ServerScriptService.Tools.Tests).run()        -- 148 checks, 12 s
return require(game.ServerScriptService.Tools.Tests).more()       -- 60 checks, 1 s
return require(game.ServerScriptService.Tools.Tests).extras()     -- 50 checks, a few seconds
return require(game.ServerScriptService.Tools.Tests).guildRaid()  -- 5 checks, up to 50 s
return require(game.ServerScriptService.Tools.Tests).profiles()   -- 94 checks; not at the same time as run()
return require(game.ServerScriptService.Tools.Tests).crafting()   -- 71 checks, a few seconds
return require(game.ServerScriptService.Tools.Tests).raids()      -- 38 checks, a few seconds; not at the same time as more() or guildRaid()
return require(game.ServerScriptService.Tools.Tests).history()    -- 15 checks, at once
return require(game.ServerScriptService.Tools.Tests).gear()       -- 9 checks: rarer is better, whatever the land, mutations too, and crafted beats found
return require(game.ServerScriptService.Tools.Tests).anime()      -- 7 checks, at once
return require(game.ServerScriptService.Tools.Tests).puppets()    -- 3 checks: the moving pieces together are the picture
return require(game.ServerScriptService.Tools.Validate).report()  -- "Content OK", about a minute
return require(game.ServerScriptService.Tools.Bot).play(25, 1)    -- a new player's first 25 runs, for balance
```

plus `tools/studio/client-check.luau`, and `tools/studio/effects-check.luau` after touching effects. A healthy bot loses now and
then from the fourth dungeon on, keeps getting stronger, and never gets stuck.

New server rules get checks in `Tests.more()`: `Bot.new(id)` gives a pretend player and profile, `call(player, "action", args)` goes
through the real handler, `fakeStore()` stands in for a DataStore (`s.fail = 1` makes the next write fail).

Saves, prizes, money, trades or a new request from the client: also get a second look from a fresh agent, see `docs/REVIEW.md`.

## 4. Play

`get_studio_state` first. Start with `start_stop_play`, wait about nine seconds, then skip ahead on the **Server**:

```lua
local player = game.Players:GetPlayers()[1]
local Dev = game:FindFirstChild("Dev", true)
Dev:Invoke(player, { coins = 900000, gems = 100, essence = 2000, unlock = 9, noGuide = true, gear = 40,
	heroes = { "captain_ada", "theo", "sumi", "solace", "velvet" } })
Dev:Invoke(player, { level = 60, floor = 65, playerXp = 60000, team = true })
return "ok"
```

`Dev` only exists in Studio. `items = { "axe.dewglass.shattering:Epic" }` gives finished gear, `journey = 8` skips that many goals.
Give `noGuide` while the start screen still shows, or the tutorial starts anyway. More options are listed above it in `Main.server.luau`. Theo + Sumi and Solace + Velvet are hero pairs. Other
good heroes: `nyx_carter`, `lucien_valor`, `jett:Gold`, `orion_pike`, `miles_rowe`.

Clicking: run `tools/studio/buttons.luau` on the Client to get the points. On desktop the y of a click is the y in the screenshot minus 58.
If the mouse tool reports an error, take a screenshot before trying again: the click may have worked.

Phone: in Edit mode, before starting play:

```lua
game:GetService("StudioDeviceSimulatorService"):SetDeviceAsync("samsung_galaxy_a16") -- tablet: "ipad_9th_generation"
```

On that phone add 47 to every x (the notch). Afterwards always `:StopSimulationAsync()`.

Movement: record with `video_capture`, then `tools/contact-sheet.ps1` makes one picture out of many frames. A fight ends within seconds, so
the boss of the week (it lasts up to a minute) is the best place to look at effects and the camera.

Videos for the game page: use the simulated device `hd_1080`, one recording lasts at most 30 seconds. Record one boss fight with the sound effects off for clean
music and lay it under the muted clips. Roblox wants real gameplay, no spoken words, no advertising text, and gives 3 uploads a month.

At the end read the console. These lines are normal in Studio: the DataStore ones ("Saving is off in this Studio session") and
"EditableImage is not accessible". Anything else is a bug. Then stop the playtest you started.

Measuring speed only means something when the computer is not busy with other things. Compare two versions in the same session, not
against numbers from another day.

## 5. Save

`save_place` in Edit mode. It makes a new version on Roblox and never publishes.

## 6. Export to `src`

1. `powershell -File tools/checksums.ps1`, copy the list.
2. Paste it into `HAVE` in `tools/studio/export.luau` and run that in Edit mode. It says how many bins there are.
3. Run `return _G.X(1)`, `return _G.X(2)` and so on, each in its own call, all in the same message. Each answer is so long that Claude
   Code saves it to a file in this session's `tool-results` folder and shows the path.
4. `powershell -File tools/unpack.ps1 -In "<that tool-results folder>"` within six minutes. It writes the files and checks each one.
5. `powershell -File tools/checksums.ps1` again. Count and total must match what Studio printed.

One answer holds at most 100,000 characters. `Tools.Tests` is longer: fetch it as two halves (`Source:sub(1, 60000)` and the rest), join them, and let
step 5 prove that nothing is missing.

The scripts never pass through the chat, so nothing can be mistyped. A script that was renamed or deleted in Studio leaves its old file in
`src`: then the count is too high. Delete that file.

File names: Script `.server.luau`, LocalScript `.client.luau`, ModuleScript `.luau`.

## 7. Upload

- If something big was added, update `README.md` and the files in `docs`.
- Check for private things before committing: names, email addresses, paths with a user name, keys.
- Commit with a no-reply GitHub address, not a real one: this repository is public.
- `git push origin main`. If it asks for a login, the owner signs in themselves in the browser window that Git opens.
- Confirm that `git rev-parse HEAD` equals `git ls-remote origin refs/heads/main`, then tell the owner in plain words what is new, what was
  tested, what was not, and that players only see it once the owner publishes it (File, Publish) and new servers start.

## What to improve first

When the owner asks how to get more players or keep them, work from the top and fix the first weak step before the ones below it:

1. Do people who see the game click on it? (picture and name)
2. The first minute: something to do, a first reward and a first upgrade, on a phone
3. How long they stay: always one goal for now, one for a few minutes, one for later
4. Do they come back the next day, and after a week?
5. Do they bring friends?
6. Only then: what they buy. Never sell coins or gems, and never make winning depend on paying.

Use the real numbers on the Creator Hub, not a feeling. For the first minute: Analytics, Funnel, Onboarding shows where new players stop (`Services.FunnelService`).
It started with version 194 (30 December 2026), and Roblox needs about a day to draw it.

## Mistakes already made, so you do not have to

When the same nuisance comes a second time, do not write it down again: build a tool or a check that makes it impossible.

- When the monitor sleeps or Studio is minimized, `screen_capture` and mouse clicks fail with a timeout. Wake the screen, then start the playtest again.
- Publishing for the owner, only when they ask for it: File, Publish needs real clicks, so it takes full-screen control, which they must approve. Never Publish As.
- What is live: ask Open Cloud for `/assets/v1/assets/<place id>/versions`; the entry with `"published": true` is what players see. Do not guess it from the notes.
- `Duos.luau` has a comment that ends before the list does. Add new pairs before the `]]` that closes `ROWS`, not the first one in the file.
- Code run with `execute_luau` in the Client gets its own copies of the modules. Calling `App.go` there fails and puts an error in the console that is not the game's.
- Closing and opening the place gives Studio a new `studio_id`; ask `list_roblox_studios` for it before `open_place`.
- The buttons on Home must leave the team's heads free, and a phone has room for only one row under the level bar (`low` in `Screens.Home`).

- Every `refresh.luau`, test round and bot run leaves old copies in Studio's script memory. Near 4 GB Studio crashes ("not enough memory").
  Look at `gcinfo()` (in KB) now and then. Above 2 GB: save, then close the place and open it again. Team Create kept all edits in the crash.
- `Dev:Invoke(player, { passes = { "speed" } })` gives passes for one playtest, `{ passes = {} }` takes them away (the owner owns them all).
- Roblox's own buy window does not show in `screen_capture`, but it is there and blocks clicks. Its text is in `CoreGui.FoundationOverlay`.
- `OrderedDataStore:SetAsync` refuses a list of owners (error 517). It was given one, so no leaderboard score was ever kept, and nobody saw it because the
  error was swallowed. The pretend store in `Tests` is now just as strict, and `BoardService` writes a warning when saving fails.
- A white picture where the 3D world should be means that the Studio window is minimized, not that the game is broken. Ask the owner to open it and leave it open.
- To see rare loot, `Dev:Invoke(player, { unique = true })` puts a 1 in 40,000 item in every win. Always look at a rare reveal after changing `Reveal`, `World` or `Screens.Results`: a mistake there freezes the loot screen,
  and no automatic check notices.
- The start screen's opening is over before a recording can begin. Put `task.wait(6)` before `mount("Title", {})` in `App.start`, start the playtest, and take it out again at once.
- Roblox's own chat and top bar do not show in `screen_capture`. A picture of the Studio window shows them.
- Typing with the keyboard tool does not reach text boxes. On the Client: `CaptureFocus()`, set `Text`, `ReleaseFocus(true)`.
- If Windows refuses to run `.ps1` files, do not change that setting: the same checksum takes a few lines of Node.
- A `local` table used by a function must stand above that function. The compile check does not notice, a playtest does.
- `]]` inside `[[ ]]` ends the text early. Use `[==[ ]==]`.
- `require` on the running Server from `execute_luau` gives a separate copy of a module, without the live data. Use `Dev`.
- `user_mouse_input` counts y from below Roblox's top bar, like `AbsolutePosition`; a `screen_capture` starts 58 pixels higher.
- To look at the start screen with full profiles, put a made-up list in place of the answer to `profile.list` in `Screens.Title`, and take it out again.
- Clicking INVITE ROBLOX FRIENDS in Studio opens a window that cannot be seen and swallows clicks. It is not a bug in the game.
- Raids and the harder fight both use `DungeonService.enemies`. A change for one once broke the other: `Tests.extras()` and `Tests.raids()` catch it.
- Hats and held things of new enemies must be words from `LookSpec`. `Validate` lists the wrong ones.
- A compile check does not find errors inside functions. The effects check exists because of that.
- The first look at big effect animations froze the game for half a second. They are now drawn ahead of time (`Effects.prepare`) and frame
  by frame. Do not compute a whole big film during a fight.
- Throwing away and rebuilding pooled pieces caused stutter. Pools are large, and give back one piece at a time.
- Damage numbers on top of each other are unreadable. `fx.text` joins repeated hits that share a key.
- Tiny title letters turn to mush on phones. `UI.text` switches to the body font below a certain size.
- Text must fit on the phone too. Check every new screen there.
- After opening many cases the Done button waits a second, and rapid clicking must never buy another case.
