# Antigravity Skill für Claude Code

Lässt Claude Code via `agy` CLI eine Frage an **Google Antigravity** (Gemini 3.5 Flash, High Reasoning) stellen — als Second-Opinion-Agent, analog zum codex-Skill.

## Voraussetzungen

1. **Claude Code** installiert (`~/.claude/skills/` muss existieren)
2. **Antigravity CLI** (`agy`):
   - Windows: `irm https://antigravity.google/cli/install.ps1 | iex`
   - macOS/Linux: `curl -fsSL https://antigravity.google/cli/install.sh | bash`
3. **Einmaliger Login** in einem normalen Terminal (nicht headless, nicht aus Claude Code):
   ```
   agy
   ```
   → Browser-OAuth-Flow mit Google-Konto, Token landet im System-Keyring.

## Installation

```bash
git clone <repo-url> ~/.claude/skills/antigravity
```

Oder ZIP entpacken nach `~/.claude/skills/antigravity/`.

Danach im Claude Code:
- "frag antigravity ..."
- "agy ..."
- `/antigravity ...`

## Wie's funktioniert

`agy --print` hat in v1.0.0 einen TTY-Bug — schreibt direkt in den Console-Buffer statt stdout, ignoriert Pipe-Redirects. Workaround:

- **Windows** (`agy.ps1`): Spawnt hidden PowerShell mit `Start-Transcript`, parst danach das Transcript-File.
- **macOS/Linux** (`agy.sh`): Nutzt `script(1)` um ein echtes PTY zu allokieren, parst das Logfile.

Pre-Flight-Check beim ersten Lauf (30 s Healthcheck-Ping), Ergebnis wird 24 h in `.healthcheck` gecached — folgende Aufrufe sind snappy direkt zur Antwort.

## Exit-Codes

| Code | Bedeutung | Lösung |
|------|-----------|--------|
| 0 | OK | Antwort auf stdout |
| 2 | agy nicht installiert | Install-Befehl (s.o.) ausführen |
| 3 | agy installiert, kein Login | `agy` interaktiv starten und einloggen |
| 4 | Timeout | `-TimeoutSeconds` höher / Prompt kürzen |

## Dateien

- `SKILL.md` — Anleitung für Claude Code, wann/wie der Skill triggert
- `agy.ps1` — Windows-Wrapper (PowerShell)
- `agy.sh` — macOS/Linux-Wrapper (Bash)
