# Second look at risky changes

For the reviewer only. Whoever builds a change does not review it: start a fresh agent and give it the diff, one sentence on what the
player should get, and this file. Tell it nothing about why the change should be right. It reads and reports, it changes nothing.

## When

Before saving a change to: saves and profiles, gifts, coins, gems and tokens, passes, cases and odds, trades, duels, guilds, raid rewards, or any new request
from the client. Not needed for texts, pictures, sounds, layout or a number in a table: the checks and a playtest are enough there.

## Questions

Every answer names the file and line, and says whether it was **seen** (run, or read in the code) or **guessed**.

1. Can a changed client get something for nothing? Look at every value it sends: missing, negative, fractional, NaN, huge, a wrong type, an id that does not exist
   or is not theirs, the same request twice at once.
2. Can a player lose something? A save that fails halfway, leaving in the middle, changing profiles, an old profile without the new field, two servers at once.
3. Can a prize come twice? Rejoining, a new profile, a retry after an error, two devices.
4. Do ironman profiles still buy nothing, craft nothing, trade nothing and get half the prizes?
5. Do the shown odds and loot equal what the server rolls?
6. Were ids or saved fields renamed or removed, or does something now ask for a thing that opens later than itself?
7. Is an error swallowed without a warning in the console? (That hid the broken leaderboards.)
8. Does the same thing now happen in two places, and does everything the change starts also stop when the player leaves?
9. Which new rule has no check in `Tools.Tests`?

## Done when

Every question has an answer, and every real problem is fixed with a check that failed before the fix and passes after it. Tell the owner
what was found in plain words.
