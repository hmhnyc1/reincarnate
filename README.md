# Reincarnate

Cross-platform bootstrap for getting Henry's Claude Code workflow running on a fresh machine.

## Windows

```powershell
iwr -useb https://raw.githubusercontent.com/hmhnyc1/reincarnate/main/reincarnate.ps1 | iex
```

## macOS

```bash
curl -fsSL https://raw.githubusercontent.com/hmhnyc1/reincarnate/main/reincarnate.sh | bash
```

Both scripts:

- Install required CLIs (git, node, gh, vercel, supabase, claude)
- Prompt for interactive auth on each
- Clone every private repo under hmhnyc1/ to `~/code/`
- Set up the parent `CLAUDE.md` once Obsidian Sync has pulled the vault

## Prerequisites

- GitHub account with access to `hmhnyc1`
- Obsidian account with vault sync enabled
- Anthropic account (Claude Code)
- Vercel account
- Supabase account

## Manual fallback

See `vault/reincarnate/index.md` inside the synced vault for the step-by-step manual procedure when the script fails.
