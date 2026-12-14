# p4 lanes

A skill for coding agents that lets several of them work side by side in one Perforce workspace.
Git has worktrees for this; Perforce doesn't, so each agent gets a **lane**: a folder and a narrow
client of its own, beside your workspace, that builds on it.

- **Outside your workspace.** The lanes live beside your client's root, in the same path with
  `-lanes` added (`D:\Projects\UnrealGame` gives `D:\Projects\UnrealGame-lanes\lane-1`, `lane-2`,
  ...), so your reconcile or clean never sees their files.
- **Linked into it.** Most of a lane's folders are junctions into your workspace: it reads your
  files rather than copying them. Only the folders its task changes are real, synced through its own
  client at your revisions, so the agent can open, edit and shelve them.
- **Its own build folders.** Where a build writes (its output, caches and logs) is the lane's own,
  so an agent builds, runs and tests without touching your builds.
- **A shelf back, never a submit.** An agent ends by shelving its work; the coordinating agent
  unshelves it into a pending changelist of yours for you to review. You submit; agents never do.
  A lane's shelf says whose it is: its description starts `[p4-lane lane-1 task 12]`.
- **Pooled.** A free lane is reused for the next task, keeping its build (a changed file rebuilds in
  seconds); a new one is made only when none is free (its first build is from scratch). Lanes
  unused for two weeks are pruned.

A lane for a task in `Game/Source/Inventory`:

```
D:\Projects\UnrealGame-lanes\lane-1\
└── Game\
    ├── Binaries\         the lane's own build folder
    ├── Intermediate\     the lane's own build folder
    ├── Content\          junction to your workspace
    └── Source\
        ├── Inventory\    the task's folder: synced, edited, shelved
        └── ...\          every other folder: a junction to your workspace
```

The folder holds:

- `SKILL.md`: the skill, what an agent reads (the lanes, the cautions, the commands, the rules for
  the coordinator and for an agent in a lane, the shelf hand-off).
- `p4-lane.ps1`: the script that makes, verifies, lists, releases, removes and prunes lanes. Its
  head documents every command and the rules it builds a lane by.

## Requirements

- Windows (lanes link folders with junctions) and Windows PowerShell.
- The `p4` command line on the PATH, with your workspace's settings (P4CONFIG or P4CLIENT, P4PORT,
  P4USER) working from its folder.
- A classic or stream client for your workspace; each lane gets a classic client of its own.
- Where your build writes: Unreal Engine's build folders are found by themselves; in another kind
  of project, name them (`-BuildFolders build,out,bin,obj`, `-SyncWhole` for folders a build writes
  into that hold versioned files).

## Unreal Engine projects

The script finds an Unreal Engine project by itself (a *.uproject in the base, or the engine's
Build.version in it or above it) and keeps its build folders per lane: every Intermediate, Binaries
and Saved (the engine's, the projects' and the plugins'), and dotnet's obj. An agent in a lane
compiles the editor, cooks, stages and runs the game there, its DerivedDataCache and staged builds
its own; your Content it reads through a junction and never saves. `-UnrealEngine` overrides what
it finds (`-UnrealEngine:$false`: the generic rules on an Unreal tree).

## Other projects

Name the folders your build writes: `-BuildFolders build,out,bin,obj` (folder names, at any depth:
each lane's own, made empty) and `-SyncWhole` (depot-relative folders a build writes into that
hold versioned files: synced whole). With neither, only the task's folders are real, so check
where your build writes first. Each lane keeps its rules and lists for the next `make`.

## Installing it as a skill

Copy this folder, whole, where your agent finds skills:

- Claude Code: `~/.claude/skills/p4-lanes/` (every project) or `<project>/.claude/skills/p4-lanes/`
  (one project).
- Another harness with skills in the same format: its skills folder.
- A harness without skills: tell the agent to read `SKILL.md` in this folder before handing work to
  subagents in your Perforce workspace.

The script is found beside `SKILL.md`, so keep the two together.

## An example

You ask your agent for two changes in `D:\Projects\UnrealGame`. It makes or reuses a lane for each:

```
powershell -ExecutionPolicy Bypass -File "%USERPROFILE%\.claude\skills\p4-lanes\p4-lane.ps1" make -Lane D:\Projects\UnrealGame-lanes\lane-1 -Client <user>-lane-1 -Base D:\Projects\UnrealGame -Folders Game/Source/Inventory -Task 12 -Agent inv
powershell -ExecutionPolicy Bypass -File "%USERPROFILE%\.claude\skills\p4-lanes\p4-lane.ps1" make -Lane D:\Projects\UnrealGame-lanes\lane-2 -Client <user>-lane-2 -Base D:\Projects\UnrealGame -Folders Game/Source/Audio -Task 13 -Agent audio
```

Each subagent edits, builds and tests in its lane with `p4 -c <user>-lane-1` (or `-2`), then shelves
and reports the changelist. The coordinator unshelves each into a pending changelist of yours,
deletes the shelf and releases the lane:

```
p4-lane.ps1 list    -Base D:\Projects\UnrealGame                which lanes are busy (before you sync), their shelves
p4-lane.ps1 release -Lane D:\Projects\UnrealGame-lanes\lane-1   free again, its build kept
p4-lane.ps1 prune   -Base D:\Projects\UnrealGame                lanes unused for 14 days removed
```

Don't sync your workspace while a lane is busy: a sync lands under every running lane. Don't link
a lane's folders by hand either: a lane's sync deletes the files that left its view, and through a
junction those are yours (`make` links a folder only once the lane's have list holds nothing there).
