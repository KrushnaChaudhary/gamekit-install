#!/usr/bin/env bash
export GAMEKIT_KIT=unity
# Game kit installer for macOS and Linux. No admin needed.
#   curl -fsSL https://raw.githubusercontent.com/KrushnaChaudhary/gamekit-install/main/install.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/KrushnaChaudhary/gamekit-install/main/install.sh | GAMEKIT_KIT=unity bash
# Every step prints one line and is skipped when it is already done, so running it again is safe.
# Settings (environment variables, all optional):
#   GAMEKIT_KIT=h5|unity     which kit to set up (default h5)
#   GAMEKIT_REPO=owner/name  the kit repository (default Code-V09/game-pipelines), or a local folder
#   GAMEKIT_BRANCH=name      the kit branch (default stable, else main)
#   GAMEKIT_NAME=name        the first game's name (skips the question)
#   GAMEKIT_AGENT=claude|codex|antigravity  the agent to set up for when neither Claude Code nor Codex is there (skips the question;
#                            antigravity installs no other agent)
#   GAMEKIT_BY_AGENT=1       run by an AI agent (also when there is no terminal): no questions, the GitHub code is copied to the
#                            clipboard, and no agent is opened at the end
#   GAMEKIT_YES=1            answer yes to every question
#   GAMEKIT_SKIP_DEPS=1      do not install Git, GitHub CLI, Node, Python, Unity Hub or an agent (tests)
#   GAMEKIT_DRY_AGENT=1      print the plugin, skill-link, PATH and launch commands instead of running them (tests)

main() {
  local kit_kind="${GAMEKIT_KIT:-h5}" repo="${GAMEKIT_REPO:-Code-V09/game-pipelines}"
  local kit_dir="$HOME/.gamekit/kit" games_dir="$HOME/GameKitGames"
  local unity_version=6000.3.15f1 unity_revision=c1aa84e375f6
  case "$kit_kind" in h5|unity) ;; *) echo "GAMEKIT_KIT must be h5 or unity (got $kit_kind)."; return 1 ;; esac

  say() { echo "  $*"; }
  step() { echo; echo "[$1/6] $2"; }
  has() { command -v "$1" >/dev/null 2>&1; }
  ask() {   # ask "question" default -> the answer on stdout; the terminal, not the piped script, answers
    if [ "${GAMEKIT_YES:-}" = 1 ] || ! { : </dev/tty; } 2>/dev/null; then echo "$2"; return; fi
    local a; printf '  %s [%s] ' "$1" "$2" >/dev/tty; read -r a </dev/tty || a=""
    echo "${a:-$2}"
  }
  local by_agent=0; { [ "${GAMEKIT_BY_AGENT:-}" = 1 ] || ! { : </dev/tty; } 2>/dev/null; } && by_agent=1   # an agent's shell has no terminal
  node_ok() { has node && [ "$(node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0)" -ge 20 ]; }
  pkg() {   # pkg <brew formula> <label>
    if has brew; then say "installing $2 ..."; brew install "$1" >/dev/null || say "could not install $2 with Homebrew"
    else say "Please install $2 yourself (with Homebrew, https://brew.sh, or your package manager), then run this line again."; fi
  }

  echo "Game kit installer ($kit_kind kit)"

  # 1. tools
  step 1 "Tools: Git, GitHub CLI, Node"
  if [ "${GAMEKIT_SKIP_DEPS:-}" = 1 ]; then say "skipped (GAMEKIT_SKIP_DEPS=1)"
  else
    # a fresh Mac has git and python3 stubs that only open Apple's installer: the command line tools come first
    if [ "$(uname)" = Darwin ] && ! xcode-select -p >/dev/null 2>&1; then
      say "Apple's command line tools (Git, Python) are needed: a window opens to install them. Finish it, then run this line again."
      xcode-select --install >/dev/null 2>&1; return 1
    fi
    has git && say "Git: already installed" || pkg git Git
    has gh && say "GitHub CLI: already installed" || pkg gh "the GitHub CLI"
    node_ok && say "Node: already installed" || pkg node "Node (20 or newer)"
    if [ "$kit_kind" = unity ]; then
      has python3 && say "Python: already installed" || pkg python@3.12 "Python 3"
      if [ -d "/Applications/Unity Hub.app" ] || has unityhub; then say "Unity Hub: already installed"
      elif has brew && [ "$(uname)" = Darwin ]; then say "installing Unity Hub ..."; brew install --cask unity-hub >/dev/null || say "could not install Unity Hub"
      else say "Please install Unity Hub yourself (unity.com/download), then run this line again."; fi
      say "Unity $unity_version with Android Build Support: open this link once Unity Hub is signed in: unityhub://$unity_version/$unity_revision"
      say 'The Unity CLI: Unity Hub > Installs; then open a new terminal so "unity" is found.'
    fi
    hash -r
  fi
  for t in git node; do has "$t" || { say "$t is still missing. Install it, open a new terminal and run this line again."; return 1; }; done
  node_ok || { say "Node 20 or newer is needed. Install it, open a new terminal and run this line again."; return 1; }

  # 2. the agent
  step 2 "Agent: Claude Code or Codex"
  local agents=() a
  for a in claude codex; do has "$a" && agents+=("$a"); done
  if [ ${#agents[@]} -gt 0 ]; then say "found: ${agents[*]}"
  elif [ "${GAMEKIT_SKIP_DEPS:-}" = 1 ]; then say "none found; skipped (GAMEKIT_SKIP_DEPS=1)"
  elif [ "${GAMEKIT_AGENT:-}" = antigravity ]; then say "Antigravity: the kit goes into it at step 5"
  else
    local pick="${GAMEKIT_AGENT:-}"
    if [ -z "$pick" ]; then [ "$(ask 'Which agent do you want? 1 = Claude Code, 2 = Codex' 1)" = 2 ] && pick=codex || pick=claude; fi
    if [ "$pick" = codex ]; then curl -fsSL https://chatgpt.com/codex/install.sh | sh; else curl -fsSL https://claude.ai/install.sh | bash; fi
    export PATH="$HOME/.local/bin:$PATH"; hash -r
    say "installed $pick. The first time it opens, it asks you to log in."
    for a in claude codex; do has "$a" && agents+=("$a"); done
  fi

  # 3. GitHub login (the kit repository is private: your GitHub account needs an invite)
  step 3 "GitHub login"
  local local_repo=0; [ -d "$repo" ] && local_repo=1
  if [ $local_repo = 1 ]; then say "skipped (the kit comes from a folder on this computer)"
  elif ! has gh; then say "the GitHub CLI is missing: install it and run this line again."; return 1
  else
    if gh auth status >/dev/null 2>&1; then say "already logged in"
    elif [ $by_agent = 1 ]; then say "a GitHub page opens in the browser. The code is already copied: paste it there, then Continue and Authorize."; echo | gh auth login --web --clipboard --git-protocol https
    else say "a browser opens: log in to GitHub there."; gh auth login --web --git-protocol https </dev/tty; fi
    gh auth setup-git >/dev/null 2>&1
  fi

  # 4. the kit
  step 4 "Kit: $kit_dir"
  local url branch="${GAMEKIT_BRANCH:-}"
  if [ $local_repo = 1 ]; then url="$(cd "$repo" && pwd)"; else url="https://github.com/$repo.git"; fi
  if [ -z "$branch" ]; then git ls-remote --heads "$url" stable 2>/dev/null | grep -q refs/heads/stable && branch=stable || branch=main; fi
  if [ -d "$kit_dir/.git" ]; then
    if git -C "$kit_dir" fetch -q origin "$branch" && git -C "$kit_dir" checkout -q "$branch" && git -C "$kit_dir" merge -q --ff-only "origin/$branch"; then say "updated ($branch)"
    else say "could not update the kit folder (local changes in it?); keeping it as it is"; fi
  else
    mkdir -p "$(dirname "$kit_dir")"
    local out
    if ! out="$(git clone -q --no-hardlinks --branch "$branch" "$url" "$kit_dir" 2>&1)"; then
      if echo "$out" | grep -qiE 'not found|404|403|denied|permission|authentication|could not read|repository'; then
        local login; login="$(gh api user --jq .login 2>/dev/null)"
        say "No access yet: send your GitHub name (${login:-<your GitHub name>}) to the kit owner and run this line again."
      else say "Could not get the kit: $out"; fi
      return 1
    fi
    say "downloaded ($branch)"
  fi
  printf '{"repo":"%s","branch":"%s","kit":"%s","installed":"%s"}\n' "$repo" "$branch" "$kit_kind" "$(date -u +%Y-%m-%dT%H:%M:%S)" > "$kit_dir/.gamekit-install"
  # the marker never makes the clone look changed (git status, updates)
  grep -qx '.gamekit-install' "$kit_dir/.git/info/exclude" 2>/dev/null || { mkdir -p "$kit_dir/.git/info"; echo '.gamekit-install' >> "$kit_dir/.git/info/exclude"; }
  local gk="$kit_dir/bin/gamekit.mjs"
  if [ "$kit_kind" = unity ] && [ "${GAMEKIT_SKIP_DEPS:-}" != 1 ]; then
    local req="$kit_dir/packages/py/requirements-look.txt"
    if python3 -m pip install --user -q -r "$req" 2>/dev/null || python3 -m pip install --user -q --break-system-packages -r "$req"; then say "Python art modules: installed"
    else say "Python art modules: could not install (gamekit doctor shows the fix)"; fi
  fi

  # 5. hook the kit into the agent, find the tools, check the machine
  step 5 "Set up gamekit"
  node "$gk" install --agent auto
  export PATH="$HOME/.local/bin:$PATH"
  node "$gk" setup
  node "$gk" doctor
  say '(a WARN line above is fine for now; FAIL or "missing" lines say how to fix them)'

  # 6. the first game
  step 6 "Your first game"
  local name slug game_dir verb agent prompt
  name="${GAMEKIT_NAME:-$(ask 'Name of your first game' my-first-game)}"
  slug="$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//')"
  slug="${slug:-my-first-game}"; game_dir="$games_dir/$slug"
  mkdir -p "$games_dir"
  if [ -d "$game_dir" ] && [ -n "$(ls -A "$game_dir" 2>/dev/null)" ]; then say "$game_dir already exists: keeping it"
  else
    [ "$kit_kind" = unity ] && verb=new-unity || verb=new-h5
    node "$gk" "$verb" "$name" --dir "$game_dir" || { say "Could not create the game (gamekit $verb failed above)."; return 1; }
  fi
  agent=claude; has claude || { has codex && agent=codex; }
  [ "$kit_kind" = unity ] && prompt='Read AGENTS.md, then help me make my first Unity game. My idea: ...' || prompt='Read AGENTS.md, then help me make my first game. My idea: ...'
  echo
  echo "Done. To start:"
  echo "  cd \"$game_dir\""
  echo "  $agent"
  echo "Then type: $prompt"
  echo "Later: open a new terminal and use gamekit (gamekit help). The kit updates itself."
  if [ $by_agent = 1 ]; then echo "Run by an agent: open the folder $game_dir in Claude, Codex or Antigravity and say your game idea. Next time just ask: make a new game called ..."; return 0; fi
  case "$(ask "Open $agent in your game now? (y/n)" y)" in
    y*|Y*)
      if [ "${GAMEKIT_DRY_AGENT:-}" = 1 ]; then say "would run: cd \"$game_dir\" && $agent"
      elif has "$agent"; then cd "$game_dir" && exec "$agent" </dev/tty
      else say "$agent is not installed yet: install it, then run the two lines above."; fi ;;
  esac
}

main "$@"
