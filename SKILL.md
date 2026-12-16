---
name: p4-lanes
description: Run parallel agents in a Perforce workspace, each in a p4 lane of its own (a folder and a narrow client beside the user's workspace, linked into it, with its own build folders) handing back a shelf, never a submit. Use when handing work to subagents or background agents in a Perforce project, when working as one in a lane, when unshelving a lane's shelf into the user's changelist, and when making, reusing, releasing or pruning lanes.
---

# p4 lanes: parallel agents in a Perforce workspace

A Perforce workspace has no worktrees. When a coordinating agent (the one the user talks to) hands
tasks to subagents working side by side, each subagent gets a p4 lane instead, a folder and a client
of its own, and its hand-off is a shelf. Never a lane in the user's workspace, and nothing is ever
submitted.

The script, `p4-lane.ps1`, is in this skill's own folder (beside this file). Run it with Windows
PowerShell and the p4 command line on the PATH.

## The lanes

- The lanes, several at once and pooled, live in the lanes' folder: the user's client's root with
  -lanes appended (`D:\Projects\UnrealGame` -> `D:\Projects\UnrealGame-lanes`), outside that root,
  so the user's reconcile or clean never sees a lane's files.
- Every lane builds on the user's own workspace, the base (the project's folder in it:
  `D:\Projects\UnrealGame`), at its revisions (synced to `@<the user's client>`). Each is a folder
  of its own (`<root>-lanes\lane-<n>`: `D:\Projects\UnrealGame-lanes\lane-1`, `lane-2`, ...) with a
  narrow classic client, `<user>-lane-<n>` (a stream client can't be narrowed when its stream is
  locked): real folders for the folders the task changes (synced, so p4 edit and shelve work) and
  for the lane's own build folders (where a build writes its output, caches and logs); every other
  folder is a junction into the base.
- Editing, building, generating code, and running and testing what was built all happen in a lane,
  their output in its own build folders.
- Builds key their files by absolute paths, so lanes are pooled whole and reused, their builds
  kept: a reused lane rebuilds only what changed; a new one builds from scratch, and seeding it with
  another lane's build output saves nothing.
- Each lane's build is its own, and large (an Unreal editor's, over 100 GB): a few lanes fill a
  drive, and a full drive fails every build on it, the user's too. So a free lane is always reused,
  a new one made only when none is free, and a lane released as soon as its shelf is handed back.

## The cautions

- Agents build on the user's current state, their open files included, and a sync of the user's
  workspace lands under running lanes: never sync the base while a lane is locked. The user syncs,
  never an agent; before they do, tell them which lanes are busy (`p4-lane.ps1 list`).
- Never save a file the lane reads through a junction (the user's assets and data, not only code):
  it is the user's.
- A write through a junction into one of the user's files fails while it is read-only (not open in
  their client): by design, never worked around.
- Tools walking the tree skip junctions (`dir /AL` lists them).
- A lane's sync deletes the files that left its view, so no junction may cover a path its have list
  still holds: through it they are the user's. `make` links such a folder only after its sync, once
  the have list holds nothing there; files the sync couldn't remove (writable copies) keep it
  unlinked, and said: move them out of the lane, then `make` again. Never link a lane's folder by
  hand; `p4-lane.ps1 verify` (or list) reports a junction over held files.

## p4-lane.ps1

In this skill's folder (its head says the rest):

```
powershell -ExecutionPolicy Bypass -File "<this skill's folder>\p4-lane.ps1" make -Lane D:\Projects\UnrealGame-lanes\lane-1 -Client <user>-lane-1 -Base <the project's folder in the user's workspace> -Folders <the task's folders, depot-relative, comma-separated> -Task <the task's id> -Agent <the subagent's id>
p4-lane.ps1 verify  -Lane <lane>               no build folder resolves outside the lane, no junction over held files
p4-lane.ps1 assign  -Lane <lane> -Task <id> [-Agent <id>]   reserved for a task: only its make takes the lane
p4-lane.ps1 release -Lane <lane> -Task <id> [-Force]        the lock released, by its task (its date kept for prune); -Force: another's
p4-lane.ps1 tag     -Lane <lane>               its shelf's tag (the lock's): [p4-lane lane-1 task 12]
p4-lane.ps1 list    [-Root <lanes' folder> | -Base <base>] [-Total]   each lane: free or locked by <task> <agent>, last use, size, client, shelves
p4-lane.ps1 remove  -Lane <lane> -Client <client>
p4-lane.ps1 prune   [-Root <lanes' folder> | -Base <base>] [-Days 14] [-MinFreeGB <n>]   free lanes unused for 14 days; then, below n GB free, the least recently used
```

- The user's client, its root and the lanes' folder are found by running p4 in the base folder (its
  P4CONFIG or P4CLIENT), its depot path by p4 where. The script's `make` command says the user's
  open files, and is refused for a lane inside the user's client's root (or holding it).
- Paths are absolute with a drive: from Git Bash quote them or use forward slashes (the script
  refuses others).
- `make` makes the lane's build folders (empty, or synced where versioned files live in them),
  junctions for the rest, refuses to sync while any build folder resolves through a junction, and
  takes junctions away before a sync could write through them. Again on a lane, it re-points it to
  new folders, its build folders kept (the build is incremental). With -Task and -Agent it takes the
  lane's lock (any labels you track the task and the subagent by) first, before it writes or syncs
  anything, and gives it back if it fails: two makes on one lane never run at once. The same -Task
  may make its lane again; another task's make is refused, naming the task holding it (taken, or
  assigned to it), and so is a make without -Task.
- The lock is the task's: `release -Task <id>` is refused for another task's lane (a lane given to
  another task since), and `assign` for a lane another task holds. `release -Force` frees a lane
  whatever holds it: only the coordinator or the user, once the agent holding it is gone.
- `make` on a path with no lane yet refuses while a lane beside it is free (it names them: make one
  of those again instead), unless `-New`, and while the drive has less free space than a build
  takes, `-MinFreeGB` (150 with the Unreal rules, 10 otherwise), naming the lanes' sizes and the free
  ones to remove. Again on a free lane, it refuses while its client still has files open (a task's
  left behind: revert them, its shelf keeps them).
- `list` puts free lanes first, most recently used first, each `free`, `locked by task <id>` or
  `assigned to task <id>`; `-Total` adds the lanes' sum and the drive's free space.
- The build folders: in an Unreal Engine project `make` finds them by itself (Unreal Engine projects
  below); in another kind, name them: `-BuildFolders` the folder names a build writes, matched at
  any depth (made empty, never synced), `-SyncWhole` depot-relative folders a build writes into
  that hold versioned files (synced whole); for a CMake or dotnet project,
  `-BuildFolders build,out,bin,obj`. With neither, only the task's folders are real: anything a
  build writes goes through a junction (and fails, or lands in the user's workspace): check where it
  writes first.
- `make` says which rules it planned by and why (`Unreal Engine rules (...\UnrealGame.uproject)`,
  `generic rules`). The lane's plan keeps them and the lists: `make` again, verify and remove go by
  them; given again, they re-plan the lane (a build folder no longer planned is kept, and said).

## Handing a task on (the coordinator)

- Only the coordinator picks and makes lanes, before handing the task on; a subagent never runs
  `release`, `remove` or `prune`, nor `make` but on the one lane its brief tells it to make.
- Run `p4-lane.ps1 list` and take a free lane (`state : free`; the most recent one used for
  overlapping folders, else the first listed), `make` it again with the task's folders, -Task and
  -Agent, and tell the subagent its lane and client. To leave the make to the subagent, `assign
  -Lane <lane> -Task <id>` first (no other task's make takes it then) and say so in its brief.
- One lane, one task: once a lane is handed to another task, don't send its previous agent work that
  needs a lane (a follow-up, a fix after review): give it a free lane of its own, made with its
  task's -Task, or wait for the lane's new task to hand back.
- A new lane only when none is free (`make` refuses one while a lane is free; `-New` only when a
  free lane can't be used): its first build is from scratch (copying another lane's build output
  doesn't help: everything is built again), and it takes a build's room on the drive. When `make`
  refuses for the drive's free space, remove free lanes (`prune -MinFreeGB`), or wait for a lane to
  be released; never lower -MinFreeGB to squeeze one in.
- In its brief: the lane's folder and client, made already (never "make lane-N": the subagent
  never makes a lane); work, build and test in the lane; p4 edit before changing a file (p4 add for
  new ones); never sync, submit or touch another client; skip junctions walking the tree; at the
  end, shelve (below) and report the CL.
- Release the lane as soon as its shelf is handed back (below), not after the merge: `release -Lane
  <lane> -Task <its task>`. `-Force` only for a lane whose agent is gone (stopped, crashed).

## Working in a lane (the subagent)

- Work, build and run in its folder only, with `p4 -c <its client>`; p4 edit (add, delete) before
  changing a file.
- Never sync, submit, revert another's files or touch the user's workspace. The lane's other folders
  are junctions into the user's workspace: read them, never write there.
- Your lane is the one your brief names, and only that one, taken once: the coordinator made it for
  you, or your brief tells you to make it (with your task's -Task: `make` refuses a lane another
  task holds, and you never work around that). Never release or remove a lane, yours or another. No
  lane given: ask for one.
- Once your shelf is handed back your lane is released, and may be another task's: never run `make`
  on it again, never work in it. A follow-up that needs a lane (a message waking you later, a fix
  after review): ask the coordinator for a lane.
- Your hand-off is a shelf, its description starting with the lane's tag (`p4-lane.ps1 tag -Lane
  <lane>`): `[p4-lane lane-<n> task <id>] <the task's title>`; its number in your report.

## The hand-off: a shelf

- The subagent shelves: `p4 -c <its client> change -o`, its description the tag and the task's
  title, `[p4-lane lane-<n> task <id>] <the task's title>` (lane-<n> the lane folder's name, the
  task the lock's -Task; `p4-lane.ps1 tag` prints it), `p4 change -i`, `p4 reopen -c <CL> //<its
  client>/...`, `p4 shelve -c <CL>`; it reports the CL.
- On the hand-off the coordinator releases the lane at once: the shelf holds the work, and
  unshelving it needs no lane. It checks the shelf (`p4 describe -S -s <CL>`), gives the lane back
  its depot files, `p4 -c <its client> revert -c <CL> //<its client>/...` (the shelf kept), then
  `p4-lane.ps1 release -Lane <lane> -Task <its task>`. The lane is free for the next task while the
  shelf waits for the merge, and no longer the subagent's.
- The tag tells a lane's shelf apart in P4V or Swarm. All of them: `p4 changes -s shelved -l -u
  <user> | findstr /c:"[p4-lane"`; one lane's: `p4 changes -s shelved -c <its client>` (`list`
  shows each lane's).
- The coordinator unshelves it into the user's workspace, in a pending changelist of theirs (`p4
  change -o`, `-i` first): `p4 unshelve -s <CL> -c <theirs>`, resolves, and shows the user the
  result.
- After the merge it takes the shelf away: `p4 -c <its client> shelve -d -c <CL>`, `change -d
  <CL>` (only that changelist, though the lane may be another task's by then). `prune` removes lanes
  free for 14 days; `prune -MinFreeGB <n>` then free lanes, least recently used first, until the
  drive has n GB free.
- It leaves their changelist to them: they submit, no agent does.

## Unreal Engine projects

`p4-lane.ps1 make` finds an Unreal Engine tree by itself, a base holding a *.uproject or with
Engine/Build/Build.version in it or a folder above it, and plans by Unreal's rules, added to any
-BuildFolders and -SyncWhole. `-UnrealEngine` is the override: it turns the rules on where nothing
is found, `-UnrealEngine:$false` off on an Unreal tree (powershell -File can't pass `:$false`: run
the script with `-Command "& '<script>' make ... -UnrealEngine:$false"`).

- The lane's own build folders: every Intermediate, Binaries and Saved (the engine's, the projects',
  the plugins' and the programs'), each dotnet obj beside a .csproj, and a project's or plugin's
  Binaries and Intermediate (and a project's Saved) even where the base has none yet. Intermediate,
  Saved and obj start empty; a Binaries folder's versioned Win64 and DotNET are synced, the build's
  output on top (its ThirdParty, Linux and Mac stay junctions). Synced whole too, since builds write
  there: Engine/Programs, each plugin's Source holding a *.prebuild.cs, and the bundled .NET SDKs.
- Compiling the editor, client or server, generating script bindings, and cooking, staging and
  running the game all happen in a lane; cooking's DerivedDataCache is in its Intermediate, staged
  builds in its Saved.
- Never save content from an editor run in a lane: its Content is the user's, through a junction.
- A first build failing on a missing .generated.h of code generated during it: build again.
- Measured on a large Unreal project (an editor build of 5,900 actions, Horde's build pool): a new
  lane syncs 3,500 files (4 GB) in about 15 s, links 3,100 junctions in about 25 s and builds from
  scratch in about 6 minutes (134 GB); a reused one builds one changed file in 9 to 12 s, nothing
  changed in 4 s, and re-pointed to another task's folders in 30 s, its build 19 s. Seeding a new
  lane with another's Intermediate saves nothing (every action runs again).

## Never

By any agent:

- Submitting: never `p4 submit`; the user submits their changelist.
- Touching another agent's lane: its files, its client, its shelf.
- Writing in the user's workspace outside the merge: a subagent never writes there (through a lane's
  junctions either), never syncs it or changes their client; the coordinator changes it only by
  unshelving a lane's shelf and by its own tasks' edits.
