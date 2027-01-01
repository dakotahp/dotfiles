# /start-day-mcp

Unattended version of `/start-day` that works only through the Obsidian vault MCP, so it can run in the cloud (for example as a daily 7 AM routine in Claude Duet) as well as in Claude Code. `/start-day` stays as it is for local runs with the `obsidian` CLI.

## Usage

```
/start-day-mcp Personal
/start-day-mcp Work
```

## How it differs from /start-day

- All note reads and writes go through the Obsidian vault MCP. No `obsidian` CLI, Python or shell.
- Takes the vault as an argument. Personal adds the quote, inspiration, air quality and Life Domains line; Work skips them.
- Never asks. A learning with no clear `2_Areas` folder is left unfiled and listed under "Needs a home" in the Distillation and in today's Morning Context.
- Safe to rerun: a prior note that already has a `## Distillation` is only archived, and the quote and inspiration are picked by day of the year.
- Fills today's note placeholders in place, so anything already written in the Brain Dump stays. Supports `<!-- weekly-focus -->` from the weekly note.
- Works out today's date in America/Los_Angeles itself, because the MCP's `daily_note_path` currently returns the vault root and a UTC date.
- Weather and air quality come from Open-Meteo by URL; if unreachable, they stay blank and the summary says so.
