# Writes the scripts that tools/studio/export.luau printed into src, and checks every one.
# powershell -File tools/unpack.ps1 -In <folder with the saved tool results>
param([Parameter(Mandatory=$true)][string]$In, [string]$Out = "$PSScriptRoot\..\src", [int]$Minutes = 6)
$Out = (Resolve-Path $Out).Path
Add-Type -TypeDefinition @'
using System; using System.IO; using System.Text; using System.Collections.Generic;
public static class Unpack {
  static int Find(byte[] d, byte[] p, int from) {
    for (int i = from; i <= d.Length - p.Length; i++) { int j = 0; while (j < p.Length && d[i+j] == p[j]) j++; if (j == p.Length) return i; }
    return -1;
  }
  public static List<string> Run(string file, string root) {
    var log = new List<string>(); byte[] d = File.ReadAllBytes(file); byte[] tag = Encoding.ASCII.GetBytes("@@@FILE ");
    int at = Find(d, tag, 0);
    while (at >= 0) {
      int nl = Array.IndexOf(d, (byte)10, at);
      string[] h = Encoding.UTF8.GetString(d, at + 8, nl - at - 8).TrimEnd('\r').Split('|');
      if (h.Length != 4) { log.Add("SKIP " + h[0]); return log; }
      int len = int.Parse(h[2]); uint want = uint.Parse(h[3]);
      uint a = 1, c = 0; bool fits = nl + 1 + len <= d.Length;
      if (fits) for (int i = 0; i < len; i++) { a = (a + d[nl+1+i]) % 65521; c = (c + a) % 65521; }
      bool ok = fits && (c * 65536 + a) == want;
      log.Add((ok ? "OK " : "BAD ") + h[0]);
      if (ok) {
        string ext = h[1] == "Script" ? ".server.luau" : h[1] == "LocalScript" ? ".client.luau" : ".luau";
        string path = Path.Combine(root, h[0].Replace('.', Path.DirectorySeparatorChar) + ext);
        Directory.CreateDirectory(Path.GetDirectoryName(path));
        byte[] body = new byte[len]; Array.Copy(d, nl + 1, body, 0, len); File.WriteAllBytes(path, body);
      }
      at = Find(d, tag, ok ? nl + 1 + len : nl + 1);
    }
    return log;
  }
}
'@
$all = @()
Get-ChildItem $In -Filter 'toolu_*.txt' | Where-Object { $_.LastWriteTime -gt (Get-Date).AddMinutes(-$Minutes) } | ForEach-Object {
  $first = Get-Content $_.FullName -TotalCount 1 -Encoding UTF8
  if ($first -match '^@@@FILE [\w.]+\|\w+\|\d+\|\d+$') { $all += [Unpack]::Run($_.FullName, $Out) }
}
$all | Where-Object { $_ -notlike 'OK *' }
"ok: $(($all | Where-Object { $_ -like 'OK *' } | Sort-Object -Unique).Count) scripts"
$f = Get-ChildItem $Out -Recurse -File
"written: $($f.Count) files, $(($f | Measure-Object Length -Sum).Sum) bytes"
