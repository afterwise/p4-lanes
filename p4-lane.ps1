<#
p4-lane.ps1: a Perforce project's p4 lanes, one per agent working in parallel (SKILL.md beside it:
what lanes are, the cautions, the agents' rules, the shelf they hand back; README.md: for people).
A lane builds on the user's own workspace, the base (-Base, the project's folder in it:
D:\Projects\UnrealGame). The user's client and its root are found by running p4 in the base folder
(its P4CONFIG or P4CLIENT: p4 -ztag info's clientName and clientRoot), and p4's settings there
(p4 set -q: P4PORT, P4USER, ...) are used for every p4 command here. The lanes live in the lanes'
folder, that root with -lanes appended (D:\Projects\UnrealGame -> D:\Projects\UnrealGame-lanes):
outside the user's client root, so their reconcile or clean never sees a lane's files.
A lane is a folder of its own (<root>-lanes\lane-<n>, client <user>-lane-<n>) with a narrow classic
client: real folders for what the agent changes and for everything a build writes, junctions (no
admin needed) into the base for everything else, at the base's revisions (@<the user's client>).
Its plan is in .p4-lane-plan.json in its folder (what makes a folder a lane), its lock in
.p4-lane.json. Nothing here submits, and nothing writes in the user's workspace or changes their
client.

Every -Lane, -Root and -Base must be an absolute path with a drive: from Git Bash quote it
('D:\Projects\UnrealGame-lanes\lane-1') or use forward slashes
(D:/Projects/UnrealGame-lanes/lane-1), since Bash strips unquoted backslashes
(D:\Projects\UnrealGame-lanes\lane-1 arrives as D:ProjectsUnrealGame-laneslane-1, a drive-relative
path: refused, exit 1).

  p4-lane.ps1 make    -Lane D:\Projects\UnrealGame-lanes\lane-1 -Client <user>-lane-1 -Base D:\Projects\UnrealGame
                      [-Folders a/b,c/d] [-BuildFolders build,obj] [-SyncWhole a/gen]
                      [-UnrealEngine | -UnrealEngine:$false] [-Task 379 -Agent <id>] [-New] [-MinFreeGB 150]
      plans the lane from the base's tree (its depot path by p4 where), says the user's open files
      (p4 opened) and the rules it plans by, writes the client (p4 client -i), takes away junctions
      the plan no longer has, makes the real folders and junctions, verifies, and only then syncs
      (to @<the user's client>), a junction over files the lane's have list holds linked after it.
      Again on a lane: re-pointed to new -Folders, its build folders
      kept, its rules and lists the plan's unless given again (a build folder no longer planned is
      kept, and said). -Task/-Agent: the lane's lock (.p4-lane.json) taken first, before anything
      is written or synced, and given back if make fails; the same -Task may make its lane again.
      Refused, naming the holder, while another task holds the lane (taken, or assigned to it),
      -Task or not. Refused when the base
      names no client, is outside that client's root, or when -Lane is the user's client's root or
      AltRoot, inside it or holds it; again on a lane not locked by this -Task while its client
      still has files open (a shelved task's: revert them, the shelf keeps them).
      A new lane (no lane at -Lane yet) is refused while a lane beside it is free (reuse it: make
      it again with the task's folders), unless -New; and while its drive has less free space than
      a build takes, -MinFreeGB (by default 150 with the Unreal rules, 10 with the generic ones; 0:
      not checked): said with the lanes' sizes and the free ones to prune.
  p4-lane.ps1 verify  -Lane D:\Projects\UnrealGame-lanes\lane-1
      no build folder of the lane's plan resolves outside the lane, and no junction covers files the
      lane's have list holds (p4 sync -n: a sync would delete the base's copies through it)
  p4-lane.ps1 assign  -Lane D:\Projects\UnrealGame-lanes\lane-1 -Task 379 [-Agent <id>]
      a free lane reserved for a task before it's handed on: only that task's make takes it (list:
      assigned to task 379); refused while another task holds it
  p4-lane.ps1 release -Lane D:\Projects\UnrealGame-lanes\lane-1 -Task 379 [-Force]
      the lock released (its date kept for prune and list), as soon as the lane's shelf is handed
      back; files its client still has open are said (revert them: the shelf keeps them). Refused
      unless -Task is the task holding it (taken, or assigned to it); -Force releases another's,
      for the coordinator or the user once its agent is gone. A free lane: nothing to release.
  Every change to the lock is made by one process at a time (.p4-lane.take, made with CreateNew,
  deleted on close), so two makes racing for a lane can't both take it.
  p4-lane.ps1 tag     -Lane D:\Projects\UnrealGame-lanes\lane-1
      the tag a shelf's description starts with, from the lock: [p4-lane lane-1 task 379]
  p4-lane.ps1 list    [-Root D:\Projects\UnrealGame-lanes | -Base D:\Projects\UnrealGame] [-Total]
      each lane in -Root (by default the lanes' folder of -Base, else of the folder it runs in),
      free ones first, most recently used first: its state (free, locked by <task> <agent>, or
      assigned to <task>), its last use (taken, assigned, released, else made), its size on disk (junctions not followed), client,
      rules, the last task's folders, open shelves (p4 changes -s shelved -c <client>), junctions
      over files its have list holds (heldUnderJunctions: make again). -Total: then the lanes' sum
      and the drive's free space.
  p4-lane.ps1 remove  -Lane D:\Projects\UnrealGame-lanes\lane-1 -Client <user>-lane-1 [-Base D:\Projects\UnrealGame]
      p4 revert -k, client -d, junctions removed one by one (never walked), then the folder. p4's
      settings from -Base, else from the base the lane's plan names, else from the folder it runs in.
  p4-lane.ps1 prune   [-Root D:\Projects\UnrealGame-lanes | -Base D:\Projects\UnrealGame] [-Days 14] [-MinFreeGB 150]
      remove every free lane unused for -Days; with -MinFreeGB, then free lanes least recently
      used first while the drive has less free space than that

Rules the plan follows:
- Synced whole, real: -Folders (what the task changes) and -SyncWhole (depot-relative folders a
  build writes into that hold versioned files).
- The lane's own build folders, real, never links, made empty, never synced: every folder named in
  -BuildFolders (build,out,bin,obj: names a build writes, matched at any depth). A -SyncWhole
  folder right inside one is synced.
- A folder is real when a build folder or a synced folder lies below it; its own files are synced
  ('dir/*' in the view).
- Every other depot folder at each level is a junction into -Base (with no build folders, only
  -Folders and -SyncWhole are real). Local-only folders are left out.
- Junctions are removed before p4 sync whenever they would become real: a sync through a junction
  would write into the user's workspace. A write through a junction into one of the user's files
  fails while it is read-only (not open in their client): by design.
- No junction covers a path the lane's have list holds while it syncs: a sync deletes the files
  that left the view, and through a junction they are the user's. make previews the sync (p4 sync
  -n); such a junction is unlinked (or not made, the folder real or missing) until after the sync,
  and linked then only if the have list holds nothing there. Files the sync couldn't remove
  (writable copies, noclobber) keep the folder unlinked, and said: move them out of the lane, then
  make again.
- The lane's plan keeps the rules and the lists (profile, why, buildFolders, syncWhole): make again,
  verify, list and remove go by them; -UnrealEngine, -BuildFolders or -SyncWhole given again
  re-plan the lane.

With Unreal Engine (from building an Unreal editor in a lane), added to the lists: these rules are
on by themselves when the base holds a *.uproject or Engine/Build/Build.version is in the base or a
folder above it. -UnrealEngine turns them on where nothing is found, -UnrealEngine:$false off
(powershell -File can't pass :$false: use -Command "& '<script>' make ... -UnrealEngine:$false").
- Build folders besides: every Intermediate, every Binaries, every Saved (engine, project, plugins,
  programs) and obj (dotnet's, beside a .csproj) found in the base's tree (Content not walked), and
  a project's or plugin's (a folder holding a *.uproject or *.uplugin) Binaries and Intermediate,
  and a project's Saved, even where the base has none yet. A Binaries folder's versioned Win64 and
  DotNET (where builds write) are synced, the build's output on top; its other children
  (ThirdParty, Linux, Mac: builds never write there) are junctions.
- Synced whole besides: Engine/Programs (tools' logs), each plugin's Source (or engine module
  folder) holding a *.prebuild.cs (code generated into source at build time), and the bundled .NET
  SDKs' win-x64 folders (dotnet writes into its own metadata).
#>
param(
    [Parameter(Position = 0, Mandatory)][ValidateSet('make', 'verify', 'assign', 'release', 'tag', 'list', 'remove', 'prune')][string]$Command,
    [string]$Lane, [string]$Client, [string]$Base, [string[]]$Folders = @(),
    [string[]]$BuildFolders = @(), [string[]]$SyncWhole = @(), [switch]$UnrealEngine,
    [string]$Task = '', [string]$Agent = '', [string]$Root, [int]$Days = 14,
    [switch]$New, [double]$MinFreeGB = 0, [switch]$Total, [switch]$Force
)
$ErrorActionPreference = 'Continue'   # (p4 writes 'no such file' to stderr: not an error here)
function Split-List($a) {   # (powershell -File passes a,b as one string)
    , @($a | ForEach-Object { "$_" -split ',' } | ForEach-Object { $_.Trim().Trim('/', '\').Replace('\', '/') } | Where-Object { $_ })
}
$Given = $PSBoundParameters
$Folders = Split-List $Folders; $BuildFolders = Split-List $BuildFolders; $SyncWhole = Split-List $SyncWhole
foreach ($v in 'Lane', 'Root', 'Base') {
    $p = Get-Variable $v -ValueOnly
    if (-not $p) { continue }
    if ($p -notmatch '^[A-Za-z]:[\\/]') {
        "refusing -$v '$p': not an absolute path with a drive. From Git Bash quote it ('D:\Projects\UnrealGame-lanes\lane-1') or use forward slashes (D:/Projects/UnrealGame-lanes/lane-1): Bash strips unquoted backslashes."
        exit 1
    }
    $p = [IO.Path]::GetFullPath($p); if ($p.Length -gt 3) { $p = $p.TrimEnd('\') }
    Set-Variable $v $p
}
$UeOut = @('binaries', 'intermediate', 'saved', 'obj')   # (with the Unreal rules)
$UeSyncBin = @('win64', 'dotnet')
$RP = [IO.FileAttributes]::ReparsePoint

function Test-Junction([string]$p) { [IO.Directory]::Exists($p) -and (([IO.File]::GetAttributes($p) -band $RP) -ne 0) }
function Get-Dirs([string]$p) {
    try { [IO.Directory]::GetDirectories($p) | Where-Object { -not (Test-Junction $_) } } catch { @() }
}
function P4Dirs([string[]]$rels) {   # depot child folder names of each rel, batched
    $map = @{}
    foreach ($r in $rels) { $map[$r.ToLower()] = [Collections.Generic.List[string]]::new() }
    for ($i = 0; $i -lt $rels.Count; $i += 100) {
        $chunk = @($rels[$i..([Math]::Min($i + 99, $rels.Count - 1))] | ForEach-Object { if ($_) { "$Depot/$_/*" } else { "$Depot/*" } })   # (an array: @ of one string splats its characters)
        foreach ($l in (p4 -ztag dirs @chunk 2>$null)) {
            if ($l -notlike '... dir *') { continue }
            $rel = $l.Substring(8).Trim().Substring($Depot.Length + 1)
            $k = $rel.LastIndexOf('/'); $parent = if ($k -lt 0) { '' } else { $rel.Substring(0, $k) }
            if ($map.ContainsKey($parent.ToLower())) { $map[$parent.ToLower()].Add($rel.Substring($k + 1)) }
        }
    }
    $map
}
function Lock-Path { Join-Path $Lane '.p4-lane.json' }
function Read-Lock([string]$at = $Lane) { $p = Join-Path $at '.p4-lane.json'; if (Test-Path $p) { Get-Content $p -Raw | ConvertFrom-Json } }
function Write-Lock($l) { [IO.File]::WriteAllText((Lock-Path), ($l | ConvertTo-Json), (New-Object Text.UTF8Encoding $false)) }
function Update-Lock([scriptblock]$change) {
    # The lock read, changed and written by one process at a time: .p4-lane.take, made with CreateNew
    # (it fails while another holds it) and deleted on close, or when its process dies. $change gets
    # the lock (or $null) and returns the new one to write, or a string: refused, the lock unchanged.
    $p = Join-Path $Lane '.p4-lane.take'
    for ($i = 0; ; $i++) {
        try { $m = [IO.FileStream]::new($p, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None, 1, [IO.FileOptions]::DeleteOnClose); break }
        catch { if ($i -ge 300) { throw "$p held for 30 s: another p4-lane.ps1 on this lane?" }; Start-Sleep -Milliseconds 100 }
    }
    try { $r = & $change (Read-Lock); if ($r -and $r -isnot [string]) { Write-Lock $r }; $r } finally { $m.Dispose() }
}
function Get-Holder($l) {   # who holds a lock: taken by a task, else assigned to one; nothing when free
    if (-not $l) { return }
    if ($l.taken) { return "taken by task $($l.task)$(if ($l.agent) { " agent $($l.agent)" }) since $($l.taken)" }
    if ($l.assigned) { return "assigned to task $($l.assigned)$(if ($l.assignedAgent) { " agent $($l.assignedAgent)" }) since $($l.assignedAt)" }
}
function Get-Clients([string[]]$p4args) {   # p4 -ztag clients <args>: each client's name and root
    $c = $null
    foreach ($l in (p4 -ztag clients @p4args 2>$null)) {
        if ($l -like '... client *') { if ($c) { $c }; $c = [pscustomobject]@{ client = $l.Substring(11).Trim(); root = '' } }
        elseif ($l -like '... Root *' -and $c) { $c.root = $l.Substring(9).Trim() }
    }
    if ($c) { $c }
}
function Test-Under([string]$a, [string]$b) {   # $a is $b or inside it (paths, case ignored)
    $a = [IO.Path]::GetFullPath($a).TrimEnd('\') + '\'; $b = [IO.Path]::GetFullPath($b).TrimEnd('\') + '\'
    $a.StartsWith($b, [StringComparison]::OrdinalIgnoreCase)
}
function Use-Base([string]$dir) {   # p4 run in $dir: its settings used from here on; the user's client, its roots and the lanes' folder
    if (-not [IO.Directory]::Exists($dir)) { Write-Host "refusing: no folder $dir"; exit 2 }
    $set = @(p4 -d $dir set -q 2>$null); $info = @(p4 -d $dir -ztag info 2>$null)   # (-d: p4 reads PWD, not the process's folder)
    foreach ($l in $set) { if ($l -match '^(P4PORT|P4USER|P4CHARSET|P4TICKETS|P4TRUST)=(.+)$') { Set-Item "env:$($Matches[1])" $Matches[2] } }
    $f = @{}; foreach ($l in $info) { if ($l -match '^\.\.\. (\w+) (.*)$') { $f[$Matches[1]] = $Matches[2].Trim() } }
    $name = $f['clientName']
    if (-not $name -or $name -eq '*unknown*') { Write-Host "refusing: p4 run in $dir names no client (no P4CONFIG file or P4CLIENT there)"; exit 2 }
    $roots = @($f['clientRoot']); $alt = $false
    foreach ($l in (p4 client -o $name 2>$null)) { if ($l -match '^AltRoots:\s*$') { $alt = $true } elseif ($alt -and $l -match '^\s+(\S.*)$') { $roots += $Matches[1].Trim() } else { $alt = $false } }
    $roots = @($roots | Where-Object { $_ -and $_ -notmatch '^null$' })
    $r = if ($roots) { [IO.Path]::GetFullPath($roots[0]).TrimEnd('\') } else { '' }
    if ($r -notmatch '^[A-Za-z]:\\.') { Write-Host "refusing: $name's root '$($roots[0])' is no folder to put <root>-lanes beside: give -Root"; exit 2 }
    [pscustomobject]@{ client = $name; user = $f['userName']; roots = $roots; home = "$r-lanes" }
}
function Find-Root {   # -Root, else the lanes' folder of -Base, else of the folder this runs in; p4's settings from the base
    if (-not $Root) { return (Use-Base $(if ($Base) { $Base } else { (Get-Location).Path })).home }
    if (-not $Base) {   # (a lane's plan names its base)
        $pf = Get-ChildItem $Root -Directory -ErrorAction SilentlyContinue | ForEach-Object { Join-Path $_.FullName '.p4-lane-plan.json' } | Where-Object { Test-Path $_ } | Select-Object -First 1
        if ($pf) { $Base = (Get-Content $pf -Raw | ConvertFrom-Json).base }
    }
    if ($Base -and [IO.Directory]::Exists($Base)) { $null = Use-Base $Base }
    $Root
}
function Assert-Apart($b) {   # -Lane outside the user's client's Root and AltRoots
    foreach ($r in $b.roots) {
        if ((Test-Under $Lane $r) -or (Test-Under $r $Lane)) {
            Write-Host "refusing: $Lane is $($b.client)'s root $r, inside it or holds it: a lane needs a folder outside it ($($b.home)\lane-<n>)"; exit 2
        }
    }
}

function Find-Unreal([string]$dir) {   # why $dir is an Unreal Engine tree (a *.uproject in it, Engine/Build/Build.version in it or above), else nothing
    $p = @([IO.Directory]::GetFiles($dir, '*.uproject')) | Select-Object -First 1
    if ($p) { return $p }
    for ($d = $dir; $d; $d = [IO.Path]::GetDirectoryName($d)) {
        $p = [IO.Path]::Combine($d, 'Engine', 'Build', 'Build.version'); if ([IO.File]::Exists($p)) { return $p }
    }
}
function Get-OutNames($plan) {   # the folder names a plan's build folders go by, lower case
    @($plan.buildFolders | ForEach-Object { $_.ToLower() }) + $(if ($plan.profile -eq 'unreal') { $UeOut } else { @() })
}

function New-Plan([string]$kind, [string]$why) {   # ($Base, $Folders, $BuildFolders, $SyncWhole; $Depot for p4 dirs)
    $ue = $kind -eq 'unreal'
    $Out = Get-OutNames ([pscustomobject]@{ profile = $kind; buildFolders = $BuildFolders })
    $Skip = @('.git', '.vs', 'node_modules') + $(if ($ue) { @('content') } else { @() })
    $real = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $whole = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $outs = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $null = $real.Add('')
    foreach ($f in @($Folders) + @($SyncWhole)) {
        if (-not [IO.Directory]::Exists((Join-Path $Base $f))) { throw "no folder $f in $Base" }
        $null = $whole.Add($f)
    }
    if ($ue) { $null = $whole.Add('Engine/Programs') }
    function Add-Up([string]$rel) { while ($real.Add($rel)) { $k = $rel.LastIndexOf('/'); $rel = if ($k -lt 0) { '' } else { $rel.Substring(0, $k) } } }
    $stack = [Collections.Generic.Stack[string]]::new(); if ($ue -or $Out.Count) { $stack.Push('') }   # (no build folders: no walk)
    while ($stack.Count) {
        $rel = $stack.Pop(); $abs = if ($rel) { Join-Path $Base $rel } else { $Base }
        $files = if ($ue) { @([IO.Directory]::GetFiles($abs, '*.prebuild.cs')) + @([IO.Directory]::GetFiles($abs, '*.uplugin')) + @([IO.Directory]::GetFiles($abs, '*.uproject')) } else { @() }
        foreach ($f in $files) {
            $fn = [IO.Path]::GetFileName($f)
            if ($fn -like '*.prebuild.cs') {
                # the plugin's Source (code generated into its modules), else the module folder
                $parts = $rel.Split('/'); $at = [Array]::LastIndexOf(($parts | ForEach-Object { $_.ToLower() }), 'source')
                $isPlugin = $at -gt 0 -and @([IO.Directory]::GetFiles((Join-Path $Base ($parts[0..($at - 1)] -join '/')), '*.uplugin')).Count
                $null = $whole.Add($(if ($isPlugin) { $parts[0..$at] -join '/' } else { $rel }))
            } elseif ($fn -like '*.uplugin' -or $fn -like '*.uproject') {
                # a project's or plugin's build folders, the base's or not yet built there
                $p = if ($rel) { "$rel/" } else { '' }
                $null = $outs.Add("${p}Binaries"); $null = $outs.Add("${p}Intermediate")
                if ($fn -like '*.uproject') { $null = $outs.Add("${p}Saved") }
                Add-Up $rel
            }
        }
        foreach ($d in Get-Dirs $abs) {
            $name = [IO.Path]::GetFileName($d); $c = if ($rel) { "$rel/$name" } else { $name }
            if ($Out -contains $name.ToLower()) { $null = $outs.Add($c); Add-Up $rel; continue }
            if ($whole.Contains($c)) { Add-Up $rel; continue }
            if ($Skip -contains $name.ToLower()) { continue }
            $stack.Push($c)
        }
    }
    if ($ue) {
        foreach ($sdk in Get-Dirs (Join-Path $Base 'Engine\Binaries\ThirdParty\DotNet')) {
            if (Test-Path (Join-Path $sdk 'win-x64')) { $null = $whole.Add("Engine/Binaries/ThirdParty/DotNet/$([IO.Path]::GetFileName($sdk))/win-x64") }
        }
    }
    # Whole folders below a junction-to-be: their ancestors real.
    foreach ($w in @($whole)) { $k = $w.LastIndexOf('/'); if ($k -gt 0) { Add-Up $w.Substring(0, $k) } }
    $view = [Collections.Generic.List[string]]::new(); $junctions = [Collections.Generic.List[string]]::new()
    $outs = @($outs | Sort-Object)
    $realList = @($real) | Sort-Object
    $dmap = P4Dirs $realList
    $outSet = [Collections.Generic.HashSet[string]]::new([string[]]$outs, [StringComparer]::OrdinalIgnoreCase)
    foreach ($r in $realList) {
        if ($outSet.Contains($r)) { continue }   # a build folder holding a whole folder: below
        $view.Add($(if ($r) { "$r/*" } else { '*' }))
        foreach ($c in $dmap[$r.ToLower()]) {
            $cr = if ($r) { "$r/$c" } else { $c }
            if ($real.Contains($cr)) { continue }
            if ($whole.Contains($cr)) { $view.Add("$cr/..."); continue }
            if ($outSet.Contains($cr)) { continue }
            $junctions.Add($cr)
        }
    }
    $bins = if ($ue) { @($outs | Where-Object { $_ -match '(^|/)binaries$' }) } else { @() }
    $bmap = if ($bins.Count) { P4Dirs $bins } else { @{} }
    foreach ($o in $bins) {   # (Intermediate, Saved and obj: made empty, never synced)
        $view.Add("$o/*")
        foreach ($c in $bmap[$o.ToLower()]) {
            $cr = "$o/$c"
            if ($UeSyncBin -contains $c.ToLower() -or $whole.Contains($cr)) { $view.Add("$cr/...") }
            elseif (-not $real.Contains($cr)) { $junctions.Add($cr) }
        }
    }
    # Other build folders made empty, but for a whole folder (-SyncWhole) right inside one: synced.
    foreach ($w in @($whole | Sort-Object)) {
        $k = $w.LastIndexOf('/'); if ($k -lt 0) { continue }
        $o = $w.Substring(0, $k)
        if ($outSet.Contains($o) -and $bins -notcontains $o -and $view -notcontains "$w/...") { $view.Add("$w/...") }
    }
    [pscustomobject]@{
        base = $Base; profile = $kind; why = $why; buildFolders = @($BuildFolders); syncWhole = @($SyncWhole)
        real = $realList; outs = $outs; junctions = @($junctions); view = @($view)
    }
}

function Test-Lane($plan) {
    $bad = [Collections.Generic.List[string]]::new()
    $whole = @($plan.view | Where-Object { $_.EndsWith('/...') } | ForEach-Object { $_.Substring(0, $_.Length - 4) })
    foreach ($o in @($plan.outs) + $whole) {
        $cur = $Lane
        foreach ($part in $o.Split('/')) {
            $cur = Join-Path $cur $part
            if (Test-Junction $cur) { $bad.Add("junction on the way to $o`: $cur"); break }
        }
    }
    # every junction outside the synced paths, and none named as a build folder
    $prefixes = $whole | ForEach-Object { $_.ToLower() + '/' }; $names = Get-OutNames $plan
    foreach ($j in $plan.junctions) {
        $jl = $j.ToLower()
        if ($names -contains $jl.Substring($jl.LastIndexOf('/') + 1)) { $bad.Add("build folder is a junction: $j") }
        foreach ($p in $prefixes) { if ($jl.StartsWith($p)) { $bad.Add("junction inside a synced folder: $j"); break } }
    }
    $bad
}

function Remove-Junctions([string]$under, $keep) {
    # junctions taken away one by one with rmdir (the link only); folders walked only when real
    $n = 0; $stack = [Collections.Generic.Stack[string]]::new(); $stack.Push($under)
    while ($stack.Count) {
        $d = $stack.Pop()
        foreach ($c in [IO.Directory]::GetDirectories($d)) {
            if (Test-Junction $c) {
                $rel = $c.Substring($Lane.Length + 1).Replace('\', '/')
                if (-not $keep -or -not $keep.Contains($rel)) { [IO.Directory]::Delete($c, $false); $n++ }
            } else { $stack.Push($c) }
        }
    }
    $n
}
function Get-Pending([string]$c, [string]$spec) {   # the local paths a sync of the lane would touch (p4 sync -n): out of the view, the files its have list still holds
    foreach ($l in (p4 -ztag -c $c sync -n $spec 2>$null)) {
        if ($l -notlike '... clientFile *') { continue }
        $p = $l.Substring(15).Trim()
        if ($p.StartsWith("//$c/", [StringComparison]::OrdinalIgnoreCase)) { $p = Join-Path $Lane $p.Substring($c.Length + 3).Replace('/', '\') }
        $p
    }
}
function Get-Held($paths, $junctions) {   # junction (of $junctions) -> the pending paths below it
    $set = [Collections.Generic.HashSet[string]]::new([string[]]@($junctions), [StringComparer]::OrdinalIgnoreCase); $held = @{}
    foreach ($p in $paths) {
        if (-not $p.StartsWith("$Lane\", [StringComparison]::OrdinalIgnoreCase)) { continue }
        $rel = $p.Substring($Lane.Length + 1).Replace('\', '/')
        for ($k = $rel.LastIndexOf('/'); $k -gt 0; $k = $rel.LastIndexOf('/', $k - 1)) {
            $a = $rel.Substring(0, $k)
            if ($set.Contains($a)) { if (-not $held.ContainsKey($a)) { $held[$a] = [Collections.Generic.List[string]]::new() }; $held[$a].Add($p); break }
        }
    }
    $held
}
function Get-LaneHeld($plan) {   # for verify and list: the lane's linked junctions over files its have list holds (a sync would delete them in the base); $null: no client found (p4's settings the base's)
    $c = Find-Client $Lane $plan
    if (-not $c) { return $null }
    Get-Held @(Get-Pending $c "//$c/...") @($plan.junctions | Where-Object { Test-Junction (Join-Path $Lane $_) })
}
$LaneClients = $null
function Find-Client([string]$at, $plan) {   # a lane's client: its plan's, else the one (*-lane-*) whose root it is (p4's settings the base's)
    if ($plan -and $plan.client) { return $plan.client }
    if ($null -eq $script:LaneClients) { $a = @('-E', '*-lane-*'); if ($env:P4USER) { $a = @('-u', $env:P4USER) + $a }; $script:LaneClients = @(Get-Clients $a) }
    $script:LaneClients | Where-Object { $_.root -and (Test-Under $_.root $at) -and (Test-Under $at $_.root) } | Select-Object -First 1 -ExpandProperty client
}
function Get-Bytes([string]$p) {   # the size of a folder's own files, junctions not followed
    $n = 0L; $stack = [Collections.Generic.Stack[IO.DirectoryInfo]]::new(); $stack.Push([IO.DirectoryInfo]::new($p))
    while ($stack.Count) {
        $d = $stack.Pop()
        try { foreach ($e in $d.EnumerateFileSystemInfos()) { if ($e.Attributes -band $RP) { continue }; if ($e -is [IO.DirectoryInfo]) { $stack.Push($e) } else { $n += $e.Length } } } catch { }
    }
    $n
}
function GB([double]$n) { [Math]::Round($n / 1GB, 1) }
function Get-FreeBytes([string]$p) { ([IO.DriveInfo]::new([IO.Path]::GetPathRoot($p))).AvailableFreeSpace }
function Get-Lanes([string]$dir) {   # each lane in $dir: lock, plan, free or not, last use, size on disk; free ones first, most recently used first
    $all = foreach ($d in Get-ChildItem $dir -Directory -ErrorAction SilentlyContinue) {
        $pf = Join-Path $d.FullName '.p4-lane-plan.json'; if (-not (Test-Path $pf)) { continue }
        $l = Read-Lock $d.FullName; $free = -not (Get-Holder $l)
        $last, $how = if ($l.taken) { [datetime]$l.taken, 'taken' } elseif ($l.assigned) { [datetime]$l.assignedAt, 'assigned' } elseif ($l -and $l.released) { [datetime]$l.released, 'released' } else { $d.LastWriteTime, 'made' }
        [pscustomobject]@{ lane = $d.FullName; lock = $l; plan = (Get-Content $pf -Raw | ConvertFrom-Json); free = $free; last = $last; how = $how; bytes = Get-Bytes $d.FullName }
    }
    @($all | Sort-Object @{ e = { -not $_.free } }, @{ e = { $_.last }; Descending = $true })
}
function Get-State($x) {
    if ($x.free) { 'free' } elseif ($x.lock.taken) { "locked by task $($x.lock.task)$(if ($x.lock.agent) { " agent $($x.lock.agent)" })" }
    else { "assigned to task $($x.lock.assigned)$(if ($x.lock.assignedAgent) { " agent $($x.lock.assignedAgent)" })" }
}
function Format-Lane($x) { "$(Split-Path $x.lane -Leaf) ($(Get-State $x), $(GB $x.bytes) GB, last used $($x.last.ToString('yyyy-MM-dd HH:mm')))" }

switch ($Command) {
    'make' {
        foreach ($v in 'Lane', 'Client', 'Base') { if (-not (Get-Variable $v -ValueOnly)) { "make needs -$v"; exit 1 } }
        $b = Use-Base $Base
        if (-not @($b.roots | Where-Object { Test-Under $Base $_ }).Count) { "refusing: $Base is outside $($b.client)'s root ($($b.roots -join ', '))"; exit 2 }
        Assert-Apart $b
        $w = p4 -ztag -c $b.client where "$Base\..." 2>$null | Where-Object { $_ -like '... depotFile *' } | Select-Object -First 1
        if (-not $w -or $w -notmatch '/\.\.\.$') { "refusing: $Base is not in $($b.client)'s view"; exit 2 }
        $Depot = $w.Substring(14).Trim(); $Depot = $Depot.Substring(0, $Depot.Length - 4)
        $At = "@$($b.client)"
        $opened = @(p4 -ztag -c $b.client opened 2>$null | Where-Object { $_ -like '... depotFile *' }).Count
        "on your workspace: $Base ($($b.client), $opened files open): agents build on its current state, your open files included; a sync of it lands under running lanes: sync it only while no lane is locked (p4-lane.ps1 list)"
        # The lock first, before anything is written or synced (one make at a time on a lane): refused
        # while another task holds the lane (taken, or assigned to it); the same -Task may make it again.
        $madeDir = -not [IO.Directory]::Exists($Lane); if ($madeDir) { $null = [IO.Directory]::CreateDirectory($Lane) }
        $prev = $null; $had = $false; $ok = $false
        $r = Update-Lock { param($l)
            $script:prev = $l; $h = Get-Holder $l
            $mine = $Task -and $(if ($l.taken) { "$($l.task)" -eq $Task } else { -not $l.assigned -or "$($l.assigned)" -eq $Task })
            if ($h -and -not $mine) { return "refusing: $Lane is $h. $(if ($Task) { "Task $Task" } else { 'A make without -Task' }) can't make it: ask the coordinator for a lane (the holder releases it: release -Task <its task>; -Force only when its agent is gone)" }
            if (-not $Task) { return }   # (no -Task: no lock taken)
            $script:had = [bool]$l.taken
            [pscustomobject]@{ task = $Task; agent = $(if ($Agent) { $Agent } elseif ($l.taken) { $l.agent } else { $l.assignedAgent }); folders = $Folders; taken = (Get-Date).ToString('s'); released = $l.released }
        }
        if ($r -is [string]) {
            if ($madeDir -and -not @([IO.Directory]::EnumerateFileSystemEntries($Lane)).Count) { [IO.Directory]::Delete($Lane) }
            $r; exit 2
        }
        try {
            # The rules: -UnrealEngine[:$false] given, else the lane's plan's, else found in the base; the lists likewise.
            $pf = Join-Path $Lane '.p4-lane-plan.json'; $old = if (Test-Path $pf) { Get-Content $pf -Raw | ConvertFrom-Json }
            if ($script:Given.ContainsKey('UnrealEngine')) {
                $kind = if ($UnrealEngine) { 'unreal' } else { 'generic' }; $why = if ($UnrealEngine) { '-UnrealEngine' } else { '-UnrealEngine:$false' }
            } elseif ($old -and $old.profile) { $kind = $old.profile; $why = $old.why }
            else { $why = Find-Unreal $Base; $kind = if ($why) { 'unreal' } else { 'generic' } }
            if (-not $script:Given.ContainsKey('BuildFolders') -and $old) { $BuildFolders = @($old.buildFolders) }
            if (-not $script:Given.ContainsKey('SyncWhole') -and $old) { $SyncWhole = @($old.syncWhole) }
            $rules = "$(if ($kind -eq 'unreal') { 'Unreal Engine rules' } else { 'generic rules' })$(if ($why) { " ($why)" })"
            if ($BuildFolders.Count) { $rules += ", -BuildFolders $($BuildFolders -join ',')" }
            if ($SyncWhole.Count) { $rules += ", -SyncWhole $($SyncWhole -join ',')" }
            $rules + $(if ($old -and $old.profile -and -not $script:Given.ContainsKey('UnrealEngine')) { ": the lane's plan's" })
            if ($old -and -not $had) {   # a free lane: a shelved task's files reverted first (the shelf keeps them)
                $open = @(p4 -ztag -c $Client opened 2>$null | Where-Object { $_ -like '... change *' } | ForEach-Object { $_.Substring(11).Trim() })
                if ($open.Count) { "refusing: $Client still has $($open.Count) files open (changes $(@($open | Sort-Object -Unique) -join ', ')): a task's work left in a free lane? Its shelf keeps it: revert them (p4 -c $Client revert -c <CL> //$Client/...), then make again"; exit 2 }
            }
            if (-not $old) {   # a new lane: none free beside it, and room on its drive for a build
                $lanes = @(Get-Lanes (Split-Path $Lane))
                $free = @($lanes | Where-Object { $_.free })
                if ($free.Count -and -not $New) {
                    $f = $free[0]; $fc = Find-Client $f.lane $f.plan
                    "refusing: a new lane at $Lane while $($free.Count) beside it $(if ($free.Count -eq 1) { 'is' } else { 'are' }) free: $(@($free | ForEach-Object { Format-Lane $_ }) -join '; '). Reuse one, its build kept (a new lane builds from scratch): make it again with the task's folders, -Lane $($f.lane)$(if ($fc) { " -Client $fc" }). -New makes a new one all the same"
                    exit 2
                }
                $need = if ($script:Given.ContainsKey('MinFreeGB')) { $MinFreeGB } elseif ($kind -eq 'unreal') { 150 } else { 10 }
                $have = Get-FreeBytes $Lane; $drive = [IO.Path]::GetPathRoot($Lane)
                if ($need -gt 0 -and $have -lt $need * 1GB) {
                    $sum = ($lanes | Measure-Object bytes -Sum).Sum
                    $prune = @($free | Sort-Object last)   # (least recently used first)
                    "refusing: a new lane at $Lane`: $drive has $(GB $have) GB free, less than a build takes (-MinFreeGB $need)." +
                    $(if ($lanes.Count) { " The lanes beside it, $(GB $sum) GB: $(@($lanes | ForEach-Object { Format-Lane $_ }) -join '; ')." } else { '' }) +
                    $(if ($prune.Count) { " Free lanes to remove, least recently used first: $(@($prune | ForEach-Object { Split-Path $_.lane -Leaf }) -join ', ') (p4-lane.ps1 remove -Lane <lane> -Client <its client>, or prune -MinFreeGB $need); or reuse one." } else { " No lane is free to remove: wait for one to be released, or make room on $drive." })
                    exit 2
                }
            }
            $t0 = Get-Date
            $plan = New-Plan $kind $why
            if ($old) {   # build folders the new plan no longer has: kept, never emptied (a junction only where the plan links one and no file is left)
                $synced = @($plan.view | Where-Object { $_.EndsWith('/...') } | ForEach-Object { $_.Substring(0, $_.Length - 3) })
                foreach ($o in @($old.outs) | Where-Object { $plan.outs -notcontains $_ -and [IO.Directory]::Exists((Join-Path $Lane $_)) }) {
                    $in = "$o/"; if (-not @($synced | Where-Object { $in.StartsWith($_, [StringComparison]::OrdinalIgnoreCase) }).Count) { "no longer a build folder, kept: $(Join-Path $Lane $o)" }
                }
            }
            $cl = "//$Client"
            $esc = { param($s) $s.Replace('%', '%25').Replace('@', '%40').Replace('#', '%23') }
            $lines = $plan.view | ForEach-Object { "`t`"$Depot/$(& $esc $_)`" `"$cl/$(& $esc $_)`"" }
            $spec = "Client: $Client`nOwner: $($b.user)`nHost: $($env:COMPUTERNAME.ToLower())`nRoot: $Lane`n" +
                    "Options: noallwrite noclobber nocompress unlocked nomodtime normdir`nSubmitOptions: leaveunchanged`nLineEnd: local`n" +
                    "Description:`n`tA lane of agents on $($b.client). Shelve, never submit.`nView:`n$($lines -join "`n")`n"
            if (-not $b.user) { $spec = $spec.Replace("Owner: `n", '') }
            $specFile = [IO.Path]::Combine([IO.Path]::GetTempPath(), "p4-lane-$Client.spec")
            [IO.File]::WriteAllText($specFile, $spec, (New-Object Text.UTF8Encoding $false))   # (no BOM: p4 reads it as a field)
            cmd /c "p4 client -i < `"$specFile`"" | Out-Host
            if ($LASTEXITCODE) { throw 'p4 client -i failed' }
            $null = New-Item -ItemType Directory -Force $Lane
            $keep = [Collections.Generic.HashSet[string]]::new([string[]]$plan.junctions, [StringComparer]::OrdinalIgnoreCase)
            $gone = Remove-Junctions $Lane $keep
            foreach ($r in @($plan.real) + @($plan.outs)) {
                $cur = $Lane
                foreach ($part in ($r.Split('/') | Where-Object { $_ })) {
                    $cur = Join-Path $cur $part
                    if (Test-Junction $cur) { throw "refusing: $cur is a junction on the way to $r" }
                    if (-not [IO.Directory]::Exists($cur)) { $null = [IO.Directory]::CreateDirectory($cur) }
                }
            }
            # What the sync will touch: a path its have list holds out of the view is deleted by it, and
            # through a junction that would delete the base's own copy. No junction is there during the sync.
            $held = Get-Held @(Get-Pending $Client "$cl/...$At") $plan.junctions
            $made = 0; $deferred = [Collections.Generic.List[string]]::new()
            foreach ($j in $plan.junctions) {
                $dst = Join-Path $Lane $j; $to = Join-Path $Base $j
                if ($held.ContainsKey($j)) {   # (a task's folder before, real or moved aside: its files leave the lane's have list first)
                    if (Test-Junction $dst) { [IO.Directory]::Delete($dst, $false); "unlinked for the sync: $dst (the lane's have list holds $($held[$j].Count) files there)" }
                    $deferred.Add($j); continue
                }
                if (Test-Junction $dst) {
                    if ((Get-Item -LiteralPath $dst).Target -eq $to) { continue }
                    [IO.Directory]::Delete($dst, $false)   # another base: the link only
                } elseif (Test-Path -LiteralPath $dst) { $deferred.Add($j); continue }   # a task's folder before: after the sync
                $null = New-Item -ItemType Junction -Path $dst -Target $to; $made++
            }
            $plan | Add-Member -Force client $Client
            $plan | ConvertTo-Json -Depth 3 -Compress | Set-Content (Join-Path $Lane '.p4-lane-plan.json') -Encoding utf8
            $bad = Test-Lane $plan
            if ($bad) { $bad | Out-Host; throw 'not synced: a build folder resolves outside the lane' }
            $t1 = Get-Date
            p4 -c $Client sync -q "$cl/...$At" | Out-Host
            $still = if ($deferred.Count) { Get-Held @(Get-Pending $Client "$cl/...$At") $deferred } else { @{} }
            foreach ($j in $deferred) {
                # out of the view now, its depot files gone with the sync: a junction if nothing is left, and never over a file the have list still holds
                $dst = Join-Path $Lane $j; $real = Test-Path -LiteralPath $dst
                if ($still.ContainsKey($j)) {
                    "not linked, $(if ($real) { 'left real' } else { 'left missing' }): $dst. The lane's have list still holds $($still[$j].Count) files there, out of its view, that the sync couldn't remove (writable? e.g. $($still[$j][0])): a junction there would let the next sync delete the base's copies. Move them out of the lane (keeping what you need), then make again"
                    continue
                }
                if ($real) {
                    $left = @(Get-ChildItem -LiteralPath $dst -Recurse -File -Attributes !ReparsePoint)
                    if ($left.Count) { "left real (files remain, $($left.Count) not p4's: none in the lane's have list, untracked or built, e.g. $($left[0].FullName)): $dst"; continue }
                    cmd /c rmdir /s /q "$dst"
                }
                $null = New-Item -ItemType Junction -Path $dst -Target (Join-Path $Base $j); $made++
            }
            $t2 = Get-Date
            "{0}: {1} real, {2} build folders, {3} junctions ({4} made, {5} taken away), {6} view lines; planned and linked in {7:N1} s, synced to {8} in {9:N1} s" -f
                $Lane, $plan.real.Count, $plan.outs.Count, $plan.junctions.Count, $made, $gone, $plan.view.Count, ($t1 - $t0).TotalSeconds, $At, ($t2 - $t1).TotalSeconds
            $ok = $true
        } finally {   # make failed (refused, thrown, stopped): the lock it took given back as it was
            if (-not $ok -and $Task) {   # (made again by its task: still its own)
                $null = Update-Lock { param($l)
                    if (-not ($l.taken -and "$($l.task)" -eq $Task)) { return }
                    if ($prev) { $prev } else { [IO.File]::Delete((Lock-Path)) }
                }
                if ($madeDir -and -not @([IO.Directory]::EnumerateFileSystemEntries($Lane)).Count) { [IO.Directory]::Delete($Lane) }
                if ($had) { "make failed: $Lane's lock as it was (task $Task's)" }
                else { "make failed: $Lane's lock given back$(if ($prev -and (Get-Holder $prev)) { " ($(Get-Holder $prev))" } elseif ($prev) { ' (free)' })" }
            }
        }
    }
    'verify' {
        $pf = Join-Path $Lane '.p4-lane-plan.json'
        if (-not (Test-Path $pf)) { "$Lane is no lane (no .p4-lane-plan.json)"; exit 2 }
        $plan = Get-Content $pf -Raw | ConvertFrom-Json
        $bad = @(Test-Lane $plan)
        if ($plan.base -and [IO.Directory]::Exists($plan.base)) { $null = Use-Base $plan.base }   # (p4's settings as the base has them)
        $held = Get-LaneHeld $plan
        if ($held) { foreach ($j in $held.Keys) { $bad += "junction over files the lane's have list holds (a sync would delete the base's copies): $(Join-Path $Lane $j) ($($held[$j].Count) files, e.g. $($held[$j][0])): run make again" } }
        if ($bad) { $bad | Out-Host; exit 2 }
        "$Lane`: no build folder resolves outside it ($($plan.profile) rules, $($plan.outs.Count) build folders, $($plan.junctions.Count) junctions), $(if ($null -eq $held) { "its have list not checked (no client has it as its root)" } else { 'no junction over files its have list holds' })"
    }
    'assign' {
        if (-not $Lane -or -not $Task) { 'assign needs -Lane and -Task'; exit 1 }
        if (-not (Test-Path (Join-Path $Lane '.p4-lane-plan.json'))) { "$Lane is no lane (no .p4-lane-plan.json): a new lane is made with -Task, taken at once"; exit 2 }
        $r = Update-Lock { param($l)
            $h = Get-Holder $l
            if ($h -and "$(if ($l.taken) { $l.task } else { $l.assigned })" -ne $Task) { return "refusing: $Lane is $h`: released first (release -Task <its task>)" }
            if ($l.taken) { return "$Lane is taken by task $Task already" }
            $n = if ($l) { $l } else { [pscustomobject]@{ task = ''; agent = ''; folders = @(); taken = $null; released = $null } }
            $n | Add-Member -Force assigned $Task; $n | Add-Member -Force assignedAgent $Agent; $n | Add-Member -Force assignedAt (Get-Date).ToString('s')
            $n
        }
        if ($r -is [string]) { $r; if ($r -like 'refusing*') { exit 2 }; break }
        "$Lane assigned to task $Task`: only its make takes it (make -Task $Task), until it's released (release -Task $Task)"
    }
    'release' {
        if (-not $Lane) { 'release needs -Lane'; exit 1 }
        if (-not (Test-Path (Join-Path $Lane '.p4-lane-plan.json'))) { "$Lane is no lane (no .p4-lane-plan.json)"; exit 2 }
        $forced = $null
        $r = Update-Lock { param($l)
            $h = Get-Holder $l
            if (-not $h) { return "$Lane is free already$(if ($l.task) { " (task $($l.task)'s, released $($l.released))" }): nothing to release" }
            $mine = $Task -and "$(if ($l.taken) { $l.task } else { $l.assigned })" -eq $Task
            if (-not $mine) {
                if (-not $Force) { return "refusing: $Lane is $h$(if ($Task) { ", not task $Task's" } else { ': give -Task <its task>' }). A lane given to another task is no longer yours: ask the coordinator for a lane. -Force releases it all the same, for the coordinator or the user once its agent is gone" }
                $script:forced = $h
            }
            [pscustomobject]@{ task = $l.task; agent = $l.agent; folders = @($l.folders); taken = $null; released = $(if ($l.taken) { (Get-Date).ToString('s') } else { $l.released }) }
        }
        if ($r -is [string]) { $r; if ($r -like 'refusing*') { exit 2 }; break }
        "$Lane released$(if ($forced) { " (-Force: it was $forced)" })"
        $pf = Join-Path $Lane '.p4-lane-plan.json'; $plan = if (Test-Path $pf) { Get-Content $pf -Raw | ConvertFrom-Json }
        if ($plan -and $plan.base -and [IO.Directory]::Exists($plan.base)) {   # (p4's settings as the base has them)
            $null = Use-Base $plan.base; $c = Find-Client $Lane $plan
            $open = if ($c) { @(p4 -ztag -c $c opened 2>$null | Where-Object { $_ -like '... change *' } | ForEach-Object { $_.Substring(11).Trim() }) } else { @() }
            if ($open.Count) { "$c still has $($open.Count) files open (changes $(@($open | Sort-Object -Unique) -join ', ')): once shelved, revert them before the lane's next task (p4 -c $c revert -c <CL> //$c/...): the shelf keeps them" }
        }
    }
    'tag' {
        if (-not $Lane) { 'tag needs -Lane'; exit 1 }
        $l = Read-Lock; if (-not $l -or -not $l.task) { "$Lane has no task in its lock (make it with -Task)"; exit 2 }
        "[p4-lane $(Split-Path $Lane -Leaf) task $($l.task)]"
    }
    'list' {
        $Root = Find-Root
        $lanes = @(Get-Lanes $Root)
        foreach ($x in $lanes) {
            $Lane = $x.lane; $l = $x.lock; $pl = $x.plan; $c = Find-Client $Lane $pl
            $sh = if ($c) { @(p4 -ztag changes -s shelved -c $c 2>$null | Where-Object { $_ -like '... change *' } | ForEach-Object { $_.Substring(11).Trim() }) -join ',' }
            $hj = if ($c) { @((Get-Held @(Get-Pending $c "//$c/...") @($pl.junctions | Where-Object { Test-Junction (Join-Path $Lane $_) })).Keys) -join ',' }   # (make again fixes them)
            [pscustomobject]@{ lane = $Lane; state = Get-State $x; lastUsed = "$($x.last.ToString('yyyy-MM-dd HH:mm')) $($x.how)$(if ($x.free -and $l.task) { " (task $($l.task))" })"; sizeGB = GB $x.bytes
                client = $c; rules = $pl.profile; folders = ($l.folders -join ','); shelves = $sh; heldUnderJunctions = $hj }
        }
        if ($Total) {
            $nf = @($lanes | Where-Object { $_.free }).Count; $drive = [IO.Path]::GetPathRoot($Root)
            [pscustomobject]@{ lanes = "$($lanes.Count) ($nf free, $($lanes.Count - $nf) locked or assigned)"; sizeGB = GB (($lanes | Measure-Object bytes -Sum).Sum); drive = $drive; driveFreeGB = GB (Get-FreeBytes $Root); driveSizeGB = GB ([IO.DriveInfo]::new($drive)).TotalSize }
        }
    }
    'remove' {
        if (-not $Lane -or -not $Client) { 'remove needs -Lane and -Client'; exit 1 }
        if (-not $Base) { $pf = Join-Path $Lane '.p4-lane-plan.json'; if (Test-Path $pf) { $Base = (Get-Content $pf -Raw | ConvertFrom-Json).base } }
        if ($Base -and [IO.Directory]::Exists($Base)) { $null = Use-Base $Base }   # (p4's settings as the base has them)
        p4 -c $Client revert -k "//$Client/..." 2>$null | Out-Null
        foreach ($cl in (p4 -ztag changes -s shelved -c $Client 2>$null) | Where-Object { $_ -like '... change *' }) { "shelf $($cl.Substring(11)) kept: delete it once merged (p4 shelve -d -c N, then p4 change -d N)" }
        p4 client -d $Client | Out-Host
        # the lane's own processes (MSBuild's idle dotnet nodes linger for minutes) hold its files
        Get-CimInstance Win32_Process | Where-Object { $_.ExecutablePath -and $_.ExecutablePath.StartsWith("$Lane\", 'OrdinalIgnoreCase') } |
            ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
        Start-Sleep -Milliseconds 500
        $n = Remove-Junctions $Lane $null
        if (Remove-Junctions $Lane $null) { throw "junctions came back in $($Lane): left" }
        cmd /c rmdir /s /q "$Lane"   # (rmdir /s never follows a junction either)
        if (Test-Path -LiteralPath $Lane) { throw "$Lane not removed: a process still holds a file there" }
        "$Lane removed ($n junctions taken away first)"
    }
    'prune' {
        $Root = Find-Root
        $free = @(Get-Lanes $Root | Where-Object { $_.free } | Sort-Object last)   # (least recently used first)
        $left = [Collections.Generic.List[object]]::new()
        foreach ($x in $free) {
            if (((Get-Date) - $x.last).TotalDays -lt $Days) { $left.Add($x); continue }
            $c = Find-Client $x.lane $x.plan
            if (-not $c) { "$($x.lane): no client has it as its root; left"; continue }
            & $PSCommandPath remove -Lane $x.lane -Client $c
        }
        if ($MinFreeGB -gt 0) {   # then free lanes least recently used first, while the drive has less free than that
            foreach ($x in $left) {
                $have = Get-FreeBytes $Root; if ($have -ge $MinFreeGB * 1GB) { break }
                $c = Find-Client $x.lane $x.plan
                if (-not $c) { "$($x.lane): no client has it as its root; left"; continue }
                "$([IO.Path]::GetPathRoot($Root)) has $(GB $have) GB free, less than -MinFreeGB $MinFreeGB`: removing $(Format-Lane $x)"
                & $PSCommandPath remove -Lane $x.lane -Client $c
            }
            $have = Get-FreeBytes $Root
            if ($have -lt $MinFreeGB * 1GB) { "$([IO.Path]::GetPathRoot($Root)) has $(GB $have) GB free, still less than -MinFreeGB $MinFreeGB`: no free lane left to remove" }
        }
    }
}
