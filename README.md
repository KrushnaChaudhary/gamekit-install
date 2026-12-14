# Game kit installer

One line sets up everything: the tools, your agent (Claude Code or Codex), the kit and your first game.
These two files are published in the public repository `KrushnaChaudhary/gamekit-install`; the kit itself is private, so
your GitHub account needs an invite first (send your GitHub name to the kit owner).

## The one line

| Your computer | H5 kit (web games, start here) | Unity kit |
|---|---|---|
| Windows (PowerShell) | `irm https://raw.githubusercontent.com/KrushnaChaudhary/gamekit-install/main/h5.ps1 \| iex` | `irm https://raw.githubusercontent.com/KrushnaChaudhary/gamekit-install/main/unity.ps1 \| iex` |
| macOS / Linux (Terminal) | `curl -fsSL https://raw.githubusercontent.com/KrushnaChaudhary/gamekit-install/main/h5.sh \| bash` | `curl -fsSL https://raw.githubusercontent.com/KrushnaChaudhary/gamekit-install/main/unity.sh \| bash` |

Run it again at any time: every step checks first and skips what is already done.

## What it does
1. **Tools:** installs what is missing: Git, the GitHub CLI and Node (Windows: winget; macOS: Apple's command line tools first, then Homebrew). For the Unity kit
   also Python 3 and Unity Hub, and it prints the Unity Hub link for the right Unity version with Android support.
2. **Agent:** finds Claude Code or Codex. If you have neither, it asks which one you want and runs its official installer.
   The first time the agent opens, it asks you to log in.
3. **GitHub:** logs you in to GitHub in your browser (`gh auth login`), so the private kit can be downloaded.
4. **Kit:** downloads the kit into `~/.gamekit/kit` (Windows: `%USERPROFILE%\.gamekit\kit`), or updates it if it is there.
   No access yet? It prints your GitHub name to send to the kit owner.
5. **gamekit:** puts the `gamekit` command on your PATH, adds the kit to Claude Code (a plugin) and/or Codex (its skills),
   finds your browser, Python and Unity (`gamekit setup`) and checks the machine (`gamekit doctor`).
6. **First game:** asks for a name (default `my-first-game`), creates it in `~/GameKitGames`, and tells you the two lines
   that start your agent in it. It can open the agent there for you.

Nothing needs admin rights. Your PATH is changed for your user only.

## Your first session
The game is a starting kit and everything in it is yours. In the first session the agent asks which game it should look like: save 2 to 4 screenshots into the
game's `reference/look/` and it restyles the whole game to match (colours, font, logo; with Codex also new painted shapes).
After that, name any element in plain words ("make the play button purple", "a bigger coin icon") and it finds and changes it.

## Read it before you run it
Download the script, read it, then run the file:

- Windows: `irm https://raw.githubusercontent.com/KrushnaChaudhary/gamekit-install/main/install.ps1 -OutFile install.ps1; notepad install.ps1`
  then `powershell -ExecutionPolicy Bypass -File .\install.ps1`
- macOS / Linux: `curl -fsSL https://raw.githubusercontent.com/KrushnaChaudhary/gamekit-install/main/install.sh -o install.sh; less install.sh`
  then `bash install.sh`

## Settings
Optional environment variables: `GAMEKIT_KIT=h5|unity`, `GAMEKIT_NAME=<first game name>`, `GAMEKIT_AGENT=claude|codex`,
`GAMEKIT_YES=1` (yes to every question). For testing the installer: `GAMEKIT_REPO=<a local kit folder>`,
`GAMEKIT_BRANCH=<branch>`, `GAMEKIT_SKIP_DEPS=1` (installs no tools) and `GAMEKIT_DRY_AGENT=1` (prints the plugin, link,
PATH and launch commands instead of running them).

## For the kit owner
The source of truth is `installer/` in the kit repository. After a change, copy both files to the public
`gamekit-install` repository.

`h5.*` and `unity.*` are `install.*` with the kit fixed; `node installer/build.mjs <folder>` writes all six files for the gamekit-install repo.
