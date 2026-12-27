-- Client, while playing. Lists every button on screen with the point to click for user_mouse_input.
-- On a simulated phone with a notch the tool is off sideways: set NOTCH to 47 (Galaxy A16).
local NOTCH = 0
local out = {}
for _, b in game.Players.LocalPlayer.PlayerGui:GetDescendants() do
	if (b:IsA("GuiButton") or b:IsA("TextBox")) and b.Visible and b.Name ~= "Hit" then
		local c = b.AbsolutePosition + b.AbsoluteSize / 2
		table.insert(out, ("%s %d,%d"):format(b.Name, c.X + NOTCH, c.Y))
	end
end
return table.concat(out, "\n")
