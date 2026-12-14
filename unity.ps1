$env:GAMEKIT_KIT = 'unity'
# Game kit installer for Windows (PowerShell 5.1 or newer). No admin needed.
#   irm https://raw.githubusercontent.com/KrushnaChaudhary/gamekit-install/main/install.ps1 | iex
#   $env:GAMEKIT_KIT='unity'; irm https://raw.githubusercontent.com/KrushnaChaudhary/gamekit-install/main/install.ps1 | iex
# Every step prints one line and is skipped when it is already done, so running it again is safe.
# Settings (environment variables, all optional):
#   GAMEKIT_KIT=h5|unity     which kit to set up (default h5)
#   GAMEKIT_REPO=owner/name  the kit repository (default Code-V09/game-pipelines), or a local folder
#   GAMEKIT_BRANCH=name      the kit branch (default stable, else main)
#   GAMEKIT_NAME=name        the first game's name (skips the question)
#   GAMEKIT_AGENT=claude|codex|antigravity  the agent to set up for when neither Claude Code nor Codex is there (skips the question;
#                            antigravity installs no other agent)
#   GAMEKIT_YES=1            answer yes to every question
#   GAMEKIT_BY_AGENT=1       run by an AI agent (also when no keyboard is attached): no questions, the GitHub code is copied to the
#                            clipboard, and no agent is opened at the end (the person opens the game folder in their app)
#   GAMEKIT_SKIP_DEPS=1      do not install Git, GitHub CLI, Node, Python, Unity Hub or an agent (tests)
#   GAMEKIT_DRY_AGENT=1      print the plugin, skill-link, PATH and launch commands instead of running them (tests)

function Install-GameKit {
  $ErrorActionPreference = 'Continue'
  $kitKind = if ($env:GAMEKIT_KIT) { $env:GAMEKIT_KIT.ToLower() } else { 'h5' }
  if ($kitKind -ne 'h5' -and $kitKind -ne 'unity') { Write-Host "GAMEKIT_KIT must be h5 or unity (got $kitKind)."; return }
  $repo = if ($env:GAMEKIT_REPO) { $env:GAMEKIT_REPO } else { 'Code-V09/game-pipelines' }
  $yes = $env:GAMEKIT_YES -eq '1'
  $byAgent = $env:GAMEKIT_BY_AGENT -eq '1' -or [Console]::IsInputRedirected   # an agent's shell has no keyboard
  if ($byAgent) { $yes = $true }
  $skipDeps = $env:GAMEKIT_SKIP_DEPS -eq '1'
  $dry = $env:GAMEKIT_DRY_AGENT -eq '1'
  $home_ = if ($env:USERPROFILE) { $env:USERPROFILE } else { $HOME }
  $kitDir = Join-Path $home_ '.gamekit\kit'
  $gamesDir = Join-Path $home_ 'GameKitGames'
  $unityVersion = '6000.3.15f1'; $unityRevision = 'c1aa84e375f6'

  function Say($text) { Write-Host "  $text" }
  function Step($n, $text) { Write-Host ""; Write-Host "[$n/6] $text" -ForegroundColor Cyan }
  function Has($exe) { return [bool](Get-Command $exe -ErrorAction SilentlyContinue) }
  function Ask($question, $default) {
    if ($yes) { return $default }
    $a = Read-Host "  $question [$default]"
    if ([string]::IsNullOrWhiteSpace($a)) { return $default } else { return $a.Trim() }
  }
  function Refresh-Path {
    $m = [Environment]::GetEnvironmentVariable('Path', 'Machine'); $u = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = (@($m, $u, $env:Path) | Where-Object { $_ }) -join ';'
  }
  function Winget($id, $label) {
    if (-not (Has 'winget')) { Say "Please install $label yourself (winget is not available on this PC), then run this line again."; return $false }
    Say "installing $label ..."
    & winget install --id $id -e --source winget --silent --accept-package-agreements --accept-source-agreements | Out-Null
    Refresh-Path
    return $true
  }
  function Node-Ok { if (-not (Has 'node')) { return $false }; $v = (& node --version) -replace '^v', ''; return ([int]($v.Split('.')[0]) -ge 20) }

  Write-Host "Game kit installer ($kitKind kit)" -ForegroundColor Green

  # 1. tools
  Step 1 'Tools: Git, GitHub CLI, Node'
  if ($skipDeps) { Say 'skipped (GAMEKIT_SKIP_DEPS=1)' }
  else {
    if (Has 'git') { Say 'Git: already installed' } else { [void](Winget 'Git.Git' 'Git') }
    if (Has 'gh') { Say 'GitHub CLI: already installed' } else { [void](Winget 'GitHub.cli' 'the GitHub CLI') }
    if (Node-Ok) { Say 'Node: already installed' } else { [void](Winget 'OpenJS.NodeJS.LTS' 'Node (LTS)') }
    if ($kitKind -eq 'unity') {
      $pyOk = (Has 'py') -or ((Has 'python') -and ((& python --version 2>$null | Out-String) -match 'Python 3'))   # not the Store stub
      if ($pyOk) { Say 'Python: already installed' } else { [void](Winget 'Python.Python.3.12' 'Python 3') }
      $hub = Test-Path (Join-Path $env:ProgramFiles 'Unity Hub\Unity Hub.exe')
      if ($hub) { Say 'Unity Hub: already installed' } else { [void](Winget 'Unity.UnityHub' 'Unity Hub') }
      Say "Unity $unityVersion with Android Build Support: open this link once Unity Hub is signed in: unityhub://$unityVersion/$unityRevision"
      Say 'The Unity CLI: Unity Hub > Installs; then open a new terminal so "unity" is found.'
    }
  }
  foreach ($t in @('git', 'node')) { if (-not (Has $t)) { Say "$t is still missing. Install it, open a new PowerShell window and run this line again."; return } }
  if (-not (Node-Ok)) { Say 'Node 20 or newer is needed. Install it, open a new PowerShell window and run this line again.'; return }

  # 2. the agent
  Step 2 'Agent: Claude Code or Codex'
  $agents = @(@('claude', 'codex') | Where-Object { Has $_ })
  if ($agents.Count) { Say ("found: " + ($agents -join ', ')) }
  elseif ($skipDeps) { Say 'none found; skipped (GAMEKIT_SKIP_DEPS=1)' }
  elseif ($env:GAMEKIT_AGENT -eq 'antigravity') { Say 'Antigravity: the kit goes into it at step 5' }
  else {
    $pick = $env:GAMEKIT_AGENT
    if (-not $pick) { $n = Ask 'Which agent do you want? 1 = Claude Code, 2 = Codex' '1'; $pick = if ($n -eq '2') { 'codex' } else { 'claude' } }
    # Codex's own install.ps1 stops on Windows PowerShell 5.1 (OSArchitecture); npm (Node from step 1) installs the same CLI
    if ($pick -eq 'codex' -and (Has 'npm')) { & npm.cmd install -g @openai/codex }
    elseif ($pick -eq 'codex') { & powershell -NoProfile -ExecutionPolicy ByPass -c "irm https://chatgpt.com/codex/install.ps1 | iex" }
    else { & powershell -NoProfile -ExecutionPolicy ByPass -c "irm https://claude.ai/install.ps1 | iex" }
    Refresh-Path
    $local = Join-Path $home_ '.local\bin'; if (Test-Path $local) { $env:Path = "$local;$env:Path" }
    Say "installed $pick. The first time it opens, it asks you to log in."
    $agents = @(@('claude', 'codex') | Where-Object { Has $_ })
  }

  # 3. GitHub login (the kit repository is private: your GitHub account needs an invite)
  Step 3 'GitHub login'
  $localRepo = Test-Path -LiteralPath $repo
  if ($localRepo) { Say 'skipped (the kit comes from a folder on this PC)' }
  elseif (-not (Has 'gh')) { Say 'the GitHub CLI is missing: install it (winget install GitHub.cli) and run this line again.'; return }
  else {
    & gh auth status *> $null
    if ($LASTEXITCODE -eq 0) { Say 'already logged in' }
    elseif ($byAgent) {
      Say 'a GitHub page opens in the browser. The code is already copied: press Ctrl+V there, then Continue and Authorize.'
      '' | & gh auth login --web --clipboard --git-protocol https   # the empty line is the Enter gh waits for
    }
    else { Say 'a browser opens: log in to GitHub there.'; & gh auth login --web --git-protocol https }
    & gh auth setup-git *> $null
  }

  # 4. the kit
  Step 4 "Kit: $kitDir"
  $url = if ($localRepo) { (Resolve-Path -LiteralPath $repo).Path } else { "https://github.com/$repo.git" }
  $branch = $env:GAMEKIT_BRANCH
  if (-not $branch) {
    $heads = (& git ls-remote --heads $url stable 2>$null | Out-String)
    $branch = if ($heads -match 'refs/heads/stable') { 'stable' } else { 'main' }
  }
  if (Test-Path (Join-Path $kitDir '.git')) {
    & git -C $kitDir fetch -q origin $branch 2>$null
    & git -C $kitDir checkout -q $branch 2>$null
    & git -C $kitDir merge -q --ff-only "origin/$branch" 2>$null
    if ($LASTEXITCODE -eq 0) { Say "updated ($branch)" } else { Say 'could not update the kit folder (local changes in it?); keeping it as it is' }
  } else {
    New-Item -ItemType Directory -Force -Path (Split-Path $kitDir) | Out-Null
    $out = (& git clone -q --no-hardlinks --branch $branch $url $kitDir 2>&1 | Out-String)
    if ($LASTEXITCODE -ne 0) {
      if ($out -match 'not found|404|403|denied|Permission|Authentication|could not read|Repository') {
        $login = (& gh api user --jq .login 2>$null | Out-String).Trim()
        if (-not $login) { $login = '<your GitHub name>' }
        Say "No access yet: send your GitHub name ($login) to the kit owner and run this line again."
      } else { Say "Could not get the kit: $($out.Trim())" }
      return
    }
    Say "downloaded ($branch)"
  }
  $marker = @{ repo = $repo; branch = $branch; kit = $kitKind; installed = (Get-Date).ToString('s') } | ConvertTo-Json -Compress
  [IO.File]::WriteAllText((Join-Path $kitDir '.gamekit-install'), $marker + "`n")
  # the marker never makes the clone look changed (git status, updates)
  $ex = Join-Path $kitDir '.git\info\exclude'
  if (-not ((Test-Path $ex) -and (Select-String -Path $ex -SimpleMatch -Pattern '.gamekit-install' -Quiet))) {
    New-Item -ItemType Directory -Force -Path (Split-Path $ex) | Out-Null
    Add-Content -Path $ex -Value '.gamekit-install' -Encoding Ascii
  }
  $gk = Join-Path $kitDir 'bin\gamekit.mjs'
  if ($kitKind -eq 'unity' -and -not $skipDeps) {
    $py = if (Has 'py') { 'py' } else { 'python' }
    $pyArgs = if ($py -eq 'py') { @('-3', '-m', 'pip') } else { @('-m', 'pip') }
    & $py @pyArgs install --user -q -r (Join-Path $kitDir 'packages\py\requirements-look.txt')
    if ($LASTEXITCODE -eq 0) { Say 'Python art modules: installed' } else { Say 'Python art modules: could not install (gamekit doctor shows the fix)' }
  }

  # 5. hook the kit into the agent, find the tools, check the machine
  Step 5 'Set up gamekit'
  & node $gk install --agent auto
  $bin = Join-Path $(if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { Join-Path $home_ 'AppData\Local' }) 'gamekit\bin'
  if (($env:Path -split ';') -notcontains $bin) { $env:Path = "$bin;$env:Path" }
  & node $gk setup
  & node $gk doctor
  Say '(a WARN line above is fine for now; FAIL or "missing" lines say how to fix them)'

  # 6. the first game
  Step 6 'Your first game'
  $name = if ($env:GAMEKIT_NAME) { $env:GAMEKIT_NAME } else { Ask 'Name of your first game' 'my-first-game' }
  $slug = ($name.ToLower() -replace '[^a-z0-9]+', '-').Trim('-')
  if (-not $slug) { $slug = 'my-first-game' }
  $gameDir = Join-Path $gamesDir $slug
  New-Item -ItemType Directory -Force -Path $gamesDir | Out-Null
  if ((Test-Path $gameDir) -and @(Get-ChildItem -Force $gameDir).Count) { Say "$gameDir already exists: keeping it" }
  else {
    $verb = if ($kitKind -eq 'unity') { 'new-unity' } else { 'new-h5' }
    & node $gk $verb $name --dir $gameDir
    if ($LASTEXITCODE -ne 0) { Say "Could not create the game (gamekit $verb failed above)."; return }
  }
  $agent = if ($agents -contains 'claude') { 'claude' } elseif ($agents -contains 'codex') { 'codex' } else { 'claude' }
  $prompt = if ($kitKind -eq 'unity') { 'Read AGENTS.md, then help me make my first Unity game. My idea: ...' } else { 'Read AGENTS.md, then help me make my first game. My idea: ...' }
  Write-Host ""
  Write-Host "Done. To start:" -ForegroundColor Green
  Write-Host "  cd `"$gameDir`""
  Write-Host "  $agent"
  Write-Host "Then type: $prompt"
  Write-Host "Later: open a new terminal and use gamekit (gamekit help). The kit updates itself."
  if ($byAgent) { Write-Host "Run by an agent: open the folder $gameDir in Claude, Codex or Antigravity and say your game idea. Next time just ask: make a new game called ..."; return }
  $go = Ask "Open $agent in your game now? (y/n)" 'y'
  if ($go -match '^[yY]') {
    if ($dry) { Say "would run: cd `"$gameDir`"; $agent" }
    elseif (Has $agent) { Set-Location $gameDir; & $agent }
    else { Say "$agent is not installed yet: install it, then run the two lines above." }
  }
}

Install-GameKit
