---
name: antigravity
description: Google Antigravity (Gemini 3.5 Flash, High Reasoning) als Second-Opinion-Agent. Use when the user explicitly asks for Antigravity, agy, a Gemini second opinion, or types /antigravity. Do NOT use for routine questions that Claude can answer alone.
---

# Antigravity — Second Opinion Agent (Gemini 3.5 Flash)

**Purpose**: Antigravity (`agy` CLI) als externes Modell für Second-Opinion, alternative architektonische Sicht, Cross-Check zu Code-Patterns.

## Trigger

- User sagt "antigravity", "agy", "frag antigravity", "ask antigravity"
- `/antigravity` Slash-Command
- User will eine *unabhängige* Verifikation einer Implementierung

NICHT nutzen wenn die Frage Claude allein gut beantworten kann oder lokalen Codebase-Context braucht den `agy` nicht hat.

## Aufruf

**Windows (PowerShell):**
```powershell
& "$env:USERPROFILE\.claude\skills\antigravity\agy.ps1" -Prompt "DIE FRAGE HIER"
```

**macOS / Linux (Bash):**
```bash
bash "$HOME/.claude/skills/antigravity/agy.sh" "DIE FRAGE HIER"
```

Mit längerem Timeout (Default 300s):
```powershell
& "$env:USERPROFILE\.claude\skills\antigravity\agy.ps1" -Prompt "..." -TimeoutSeconds 600
```
```bash
bash "$HOME/.claude/skills/antigravity/agy.sh" "..." 600
```

Output ist die reine Antwort von `agy` auf stdout.

## Fehler-Behandlung

Die Wrapper liefern klare Exit-Codes. Wenn der Aufruf scheitert: lies die Fehlermeldung von stderr und gib sie 1:1 an den User weiter — sie enthält die Lösung.

| Exit | Bedeutung | Was tun |
|------|-----------|---------|
| 0 | OK | Antwort steht auf stdout |
| 2 | agy CLI nicht installiert | User: Install-Befehl ausführen (siehe Fehlermeldung) |
| 3 | agy installiert, aber Login fehlt / antwortet nicht | User: einmal `agy` interaktiv starten, einloggen |
| 4 | Timeout | Längeren `-TimeoutSeconds` setzen oder Prompt kürzen |

Beim ersten Aufruf läuft ein **Healthcheck** (kurze "OK"-Anfrage, 30 s). Bei Erfolg wird `.healthcheck` mit Timestamp markiert und 24 h lang übersprungen — danach **snappy direkt zur Antwort**, kein Vorab-Ping mehr.

## Modell

- Default: **Gemini 3.5 Flash (High Reasoning)**
- Kein CLI-Switch zum Modellwechsel
- `--dangerously-skip-permissions` ist gesetzt, damit Tool-Approvals im Print-Mode den Aufruf nicht aufhalten

## Wie Anfragen strukturieren

Wie beim [[skill-codex]]:
- Klare Frage, kein offenes Brainstorming
- Bei Code-Fragen: relevante Files lokal lesen, dann nur den relevanten Teil im Prompt mitschicken
- Auf Fakten / Risiken / Next-Steps zielen, nicht generische Best-Practices

## Technischer Hintergrund

agy 1.0.0 hat keinen sauberen Headless-Mode (siehe [[reference-antigravity-cli]]):
- Print-Mode (`agy -p`) braucht echtes Console-TTY
- agy schreibt direkt in den Console-Buffer statt stdout → `>` Redirect funktioniert nicht
- Daher PTY-Wrapper: Windows via `Start-Transcript` in Hidden-PowerShell, macOS/Linux via `script(1)`
