# Checksums of every file in src, to compare with the game in Studio (tools/studio/export.luau).
# Prints: number of files, their total, and the list to paste into export.luau.
param([string]$Src = "$PSScriptRoot\..\src")
Add-Type -TypeDefinition 'using System.IO; public static class SrcSum { public static uint Of(string f) { uint a = 1, c = 0; foreach (byte b in File.ReadAllBytes(f)) { a = (a + b) % 65521; c = (c + a) % 65521; } return c * 65536 + a; } }'
$total = [uint64]0
$list = Get-ChildItem (Resolve-Path $Src).Path -Recurse -File | ForEach-Object { $k = [SrcSum]::Of($_.FullName); $total = ($total + $k) % 4294967296; $k }
"$(@($list).Count) scripts, total $total"
$list -join ","