# Reincarnate — Henry's machine bootstrap (Windows)
# Idempotent. Safe to re-run.

$ErrorActionPreference = "Stop"

function Write-Section($msg) {
  Write-Host ""
  Write-Host "==> $msg" -ForegroundColor Cyan
}

function Write-Ok($msg) {
  Write-Host "    [ok] $msg" -ForegroundColor Green
}

function Write-Skip($msg) {
  Write-Host "    [skip] $msg" -ForegroundColor DarkGray
}

function Write-Step($msg) {
  Write-Host "    $msg"
}

function Fail($msg) {
  Write-Host ""
  Write-Host "[fail] $msg" -ForegroundColor Red
  exit 1
}

function Has-Command($name) {
  $null -ne (Get-Command $name -ErrorAction SilentlyContinue)
}

function Winget-Install($id) {
  Write-Step "winget install $id"
  $output = winget install --id $id -e --accept-package-agreements --accept-source-agreements 2>&1 | Out-String
  if ($LASTEXITCODE -ne 0 -and $output -notmatch "already installed|No newer package") {
    Fail "winget install failed for $id`n$output"
  }
}

# -- Banner ----------------------------------------------------------------
Write-Host ""
Write-Host "REINCARNATE -- Henry's machine bootstrap (Windows)" -ForegroundColor Cyan
Write-Host "==================================================" -ForegroundColor Cyan

# -- Step 1: winget present ------------------------------------------------
Write-Section "Checking winget"
if (-not (Has-Command winget)) {
  Write-Host ""
  Write-Host "winget is not installed. winget ships with Windows 10 1809+ via" -ForegroundColor Red
  Write-Host "the App Installer package. Update Windows or install App Installer" -ForegroundColor Red
  Write-Host "from the Microsoft Store, then re-run this script." -ForegroundColor Red
  exit 1
}
Write-Ok "winget present"

# -- Step 2: install CLIs via winget ---------------------------------------
Write-Section "Installing CLIs via winget (idempotent)"
$packages = @(
  "Git.Git",
  "OpenJS.NodeJS.LTS",
  "GitHub.cli",
  "Vercel.Vercel",
  "Supabase.cli"
)
foreach ($pkg in $packages) {
  Winget-Install $pkg
}
Write-Ok "winget packages installed (or already present)"

# Refresh PATH so newly-installed CLIs are visible in this process
$env:PATH = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [Environment]::GetEnvironmentVariable("Path", "User")

# -- Step 3: install Claude Code via npm -----------------------------------
Write-Section "Installing Claude Code (npm)"
if (-not (Has-Command npm)) {
  Fail "npm is not on PATH after Node install. Open a new shell and re-run."
}
if (Has-Command claude) {
  Write-Skip "claude already installed"
} else {
  Write-Step "npm install -g @anthropic-ai/claude-code"
  npm install -g "@anthropic-ai/claude-code"
  if ($LASTEXITCODE -ne 0) {
    Fail "npm install -g @anthropic-ai/claude-code failed"
  }
}
Write-Ok "Claude Code installed"

# -- Step 4: interactive auth prompts --------------------------------------
Write-Section "Interactive auth (you must run these by hand)"
Write-Host ""
Write-Host "  Open a new PowerShell window and run, in order:"
Write-Host ""
Write-Host "    gh auth login"        -ForegroundColor Yellow
Write-Host "    vercel login"         -ForegroundColor Yellow
Write-Host "    supabase login"       -ForegroundColor Yellow
Write-Host "    claude login"         -ForegroundColor Yellow
Write-Host ""
Write-Host "  These open browsers / prompt for codes -- they cannot be scripted."
Write-Host ""
Read-Host "  When all four are signed in, type 'done' and press Enter" | Out-Null

# -- Step 5: confirm gh is authed before proceeding ------------------------
Write-Section "Verifying gh auth"
if (-not (Has-Command gh)) {
  Fail "gh is not on PATH. Open a new shell so the new PATH is picked up, then re-run."
}
& gh auth status 2>&1 | Out-String | Write-Host
if ($LASTEXITCODE -ne 0) {
  Fail "gh is not authenticated. Run 'gh auth login' and re-run this script."
}
Write-Ok "gh authenticated"

# -- Step 6: ensure ~/code exists ------------------------------------------
Write-Section "Preparing C:\Users\$env:USERNAME\code"
$codeRoot = Join-Path $env:USERPROFILE "code"
if (-not (Test-Path $codeRoot)) {
  New-Item -ItemType Directory -Path $codeRoot | Out-Null
  Write-Ok "created $codeRoot"
} else {
  Write-Skip "$codeRoot already exists"
}

# -- Step 7: clone every hmhnyc1 repo not yet present ----------------------
Write-Section "Cloning hmhnyc1 repos into $codeRoot"
$reposJson = & gh repo list hmhnyc1 --limit 100 --json name,sshUrl 2>&1
if ($LASTEXITCODE -ne 0) {
  Fail "gh repo list failed:`n$reposJson"
}
$repos = $reposJson | ConvertFrom-Json
foreach ($r in $repos) {
  if ($r.name -eq "reincarnate") { continue }
  $dst = Join-Path $codeRoot $r.name
  if (Test-Path $dst) {
    Write-Skip "$($r.name) already cloned"
    continue
  }
  Write-Step "cloning $($r.name)"
  & gh repo clone "hmhnyc1/$($r.name)" $dst
  if ($LASTEXITCODE -ne 0) {
    Write-Host "    [warn] clone failed for $($r.name) -- continuing" -ForegroundColor Yellow
  }
}
Write-Ok "repo clone pass complete"

# -- Step 8: Obsidian (manual) ---------------------------------------------
Write-Section "Obsidian vault (manual -- Sync is GUI-only)"
Write-Host ""
Write-Host "  1. Install Obsidian from https://obsidian.md"
Write-Host "  2. Sign into the same Obsidian account you sync from"
Write-Host "  3. Open the existing remote vault and point local to:"
Write-Host "       $env:USERPROFILE\vault"
Write-Host ""
Read-Host "  When the vault is synced and ~\vault is populated, type 'done' and press Enter" | Out-Null

# -- Step 9: drop in parent CLAUDE.md --------------------------------------
Write-Section "Installing parent CLAUDE.md into ~\code"
$tpl = Join-Path $env:USERPROFILE "vault\reincarnate\code-claude-md.template"
$dst = Join-Path $codeRoot "CLAUDE.md"
if (-not (Test-Path $tpl)) {
  Fail "Vault template not found at $tpl. Confirm Obsidian Sync pulled the vault."
}
Copy-Item -Path $tpl -Destination $dst -Force
Write-Ok "wrote $dst"

# -- Done ------------------------------------------------------------------
Write-Host ""
Write-Host "Reincarnation complete." -ForegroundColor Green
Write-Host ""
Write-Host "  Sit down at any project: cd $codeRoot\<project-name>"
Write-Host "  Open Claude Code:        claude"
Write-Host "  Vault context auto-loads via parent CLAUDE.md."
Write-Host ""
