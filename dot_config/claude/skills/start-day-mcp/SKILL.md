---
name: start-day-mcp
description: Use when I say "start day" or "start my day" for a vault, or when a scheduled routine asks to run start-day unattended for my Personal or Work Obsidian vault. Same workflow as /start-day, but through the Obsidian vault MCP instead of the local obsidian CLI, and it never stops to ask questions.
argument-hint: "[Personal|Work]"
---

# /start-day-mcp

Morning setup for one of my Obsidian vaults (PARA layout), done entirely through the Obsidian vault MCP. It closes out earlier daily notes, then fills in today's note. Built to run unattended (for example as a scheduled 7 AM routine in Claude Duet), so it never stops to ask: where the interactive `/start-day` would ask, do what this skill says instead and flag it.

**Vault:** `$ARGUMENTS`. Accept `Personal` or `Work` (case-insensitive). If empty, use `Personal`. Steps marked **[Personal only]** are skipped for Work.

## Setup

- "Today" is the current date in America/Los_Angeles. Compute it yourself. Do not use the MCP's daily_note_path tool: it currently returns the vault root and a UTC date.
- Use only the Obsidian vault MCP (find_notes, read_note, read_notes, list_notes, search_notes, edit_note, append_note, create_note, move_note) for every note read and write, always with `vault` set to the chosen vault. Never touch the other vault.
- First read the vault's own rules: `find_notes` with `frontmatter_key: agent-context`, `frontmatter_value: vault`, and read each result (including `2_Areas/Personal Knowledge Management/Vault Conventions.md`). Follow them.
- Before editing any note, read it and pass its `version` to `edit_note`. Prefer small edits. Never rewrite a whole note.
- New notes you create (idea stubs, new learning notes) get the `agent-work` tag next to their other tags. Never change an existing `Idea - <Title>.md` note. Never edit a note that is already in `4_Archive/`.
- If any single read or lookup fails, treat it as empty and keep going.

## Gather

- **Project context:** `find_notes` with `frontmatter_key: agent-context`, `frontmatter_value: project`, `fields: ["last-touched", "status"]`, excluding `4_Archive`. Read the ones whose `last-touched` is within the last 14 days. Build a map of project name -> goal, current state, blockers.
- **Project staleness:** the `last-touched` field of each canonical project note `1_Projects/<Name>/<Name>.md` (same list). Ignore projects with no `last-touched`, and projects whose `status` is `done`, `paused` or `archived`.
- **Avoidance Radar:** `2_Areas/Personal Knowledge Management/Avoidance Radar.md`.
- **Weekly note (optional):** `4_Archive/Weekly Notes/<YYYY-WW>.md` for today's ISO week. It often does not exist; then its values are empty.
- **Calendar:** today's events on the Google Calendar `dakotah.pena@apartmentiq.io`, 00:00 to 23:59 America/Los_Angeles, in start-time order. Leave out all-day events and events I declined.
- **Weather:** fetch `https://api.open-meteo.com/v1/forecast?latitude=47.6777&longitude=-116.7805&daily=temperature_2m_max,temperature_2m_min,precipitation_probability_max&timezone=America/Los_Angeles&forecast_days=1&temperature_unit=fahrenheit`. Value: `High X°F, Low Y°F, with a Z% chance of precipitation.` If it can't be fetched, the value is empty and the summary says "Weather unavailable".
- **Air quality [Personal only]:** fetch `https://air-quality-api.open-meteo.com/v1/air-quality?latitude=47.6777&longitude=-116.7805&hourly=us_aqi&timezone=America/Los_Angeles&forecast_days=1` and take the highest non-null `us_aqi` value. 100 or below: empty. 101-150 `Air quality N (unhealthy for sensitive groups)`; 151-200 `(unhealthy)`; 201-300 `(very unhealthy)`; above 300 `(hazardous)`. If that one request fails or returns bad data, air quality is **unavailable**: leave it empty and the summary says "Air quality unavailable". Never take air quality, smoke or advisories from any other source, and never retry another way.
- **Personal extras [Personal only]:** `2_Areas/Life Domains.md`, `2_Areas/Quotes.md`, and the notes tagged `inspiration` under `2_Areas/` (`find_notes` with `tags: ["inspiration"]`, `folders: ["2_Areas"]`, `fields: ["summary"]`, sorted by path).
- **Inbox:** `list_notes` on `0_Inbox`. The **prior notes** are those named exactly `YYYY-MM-DD.md` with a date before today, oldest first. Ignore every other file in the inbox.

## Phase 1: Close out each prior note

Do these steps for each prior note in turn.

1. **Already distilled?** If the note already has a `## Distillation` heading, an earlier run processed it. Skip to step 5 (archive). This keeps a rerun from filing anything twice.
2. **Read and resolve links.** If the note is empty or only the template skeleton, skip to step 5. For each `[[link]]`, use `search_notes` limited to `1_Projects` and `2_Areas`. If it matches a project or area not yet in the map, read its canonical note and add it.
3. **Classify** every meaningful item, most specific match wins:
   - Hard todo: an explicit next action ("I need to", "call X", "book Y").
   - Avoidance item: something put off, repeated across notes, or reluctant in tone.
   - Reflection: mood or observations, not actionable.
   - Learning: a fact, concept or insight from reading, a call or experience.
   - Idea fragment: a half-formed thought with no clear next step.
   Unchecked items under `## ☑️ Today's Priorities` are hard todos. Checked ones there are **completed work**: not rolled over, but used to resolve Radar items. Attribute each hard todo to a project in the map (by name, wikilink or clear domain), or mark it unattributed.
4. **Route:**
   - Idea fragments: create `0_Inbox/Idea - <4-6 word title>.md` with tags `idea`, `stub`, `agent-work`, frontmatter `source: "[[YYYY-MM-DD]]"`, and the raw thought as the body. Do not expand it. If a note with that name exists, add a number to the title rather than touching it.
   - Avoidance items: if the Radar has no similar open item, append `- [ ] <item>, *first noted: YYYY-MM-DD*`.
   - Radar resolutions: a completed item resolves an open Radar item when it names the same project and the Radar item is generic ("move something forward"), or names a deliverable that meets the Radar item's intent. Change that line to `- [x] <item>, resolved: <today> (completed in [[<note date>]])`. When unsure, leave the Radar line alone.
   - Learnings: if one `2_Areas/` subfolder clearly fits, append to a matching note there (or create one), ending with `Source: [[YYYY-MM-DD]]`; a note tagged `inspiration` also needs a one-sentence `summary:`. **If no subfolder clearly fits, do not file it and do not create a folder.** List it under "Needs a home" in the Distillation and in today's Morning Context (see Phase 2). This replaces the question the interactive skill would ask.
5. **Distill and archive.** If the note has no `## Distillation` yet, append this, leaving out empty subsections:

   ```
   ## Distillation

   **Day in brief:** <1-2 sentences on the day's tone, themes and energy, informed by project context>

   **Action items:**

   *[[Project Name]]:*
   - [ ] <item> *(<short context from project state>)*

   *Unattributed:*
   - [ ] <item> *(<short context>)*

   **Avoiding** *(added to Avoidance Radar):*
   - <item>

   **Ideas stubbed to Inbox:**
   - [[Idea - <title>]]

   **Filed to 2_Areas:**
   - [[<Area Note>]] <- <learning summary>

   **Needs a home** *(not filed, no clear 2_Areas folder):*
   - <learning, verbatim>
   ```

   Group action items under project subheadings; flat if all are unattributed; if only one project appears, skip the subheading and add `*(-> [[Project Name]])*` to each item.

   Then `move_note` it to `4_Archive/Daily Notes/YYYY-MM/YYYY-MM-DD.md` (leave `update_links` off: the name doesn't change). If the destination already exists or the move is refused, leave the note in the inbox and say so in the summary. Keep its action items for Phase 2.

## Phase 2: Fill in today's note

Today's note is `0_Inbox/<today>.md`.

- If it exists and does **not** contain `<!-- prev-date -->`, it is already filled in. Skip to the summary.
- If it exists and contains the placeholders, replace them in place with `edit_note`, so anything I already wrote stays.
- If it does not exist, read `3_Resources/Obsidian Templates/Daily Note Template.md`, replace the placeholders, and create the note. Use the template as it is in the vault; it may differ from what this prompt expects. Replace only the placeholders it actually holds.

| Placeholder | Value |
|---|---|
| `<!-- quote -->` | [Personal only] One `- ` line from Quotes.md without the leading `- `. Pick it as line number (day of the year mod number of quotes), counting from 0, so a rerun picks the same one |
| `<!-- inspiration -->` | [Personal only] `[[Note name]], <teaser>` for one inspiration note, picked the same way from the path-sorted list. The teaser is its `summary:`, or else its first prose line |
| `<!-- weekly-focus -->` | The sentence under `## Weekly Focus` in the weekly note, then `, [[YYYY-WW]]`. Empty if no weekly note |
| `<!-- weather -->` | The weather value, or empty |
| `<!-- air -->` | [Personal only] Empty unless the air quality value is non-empty; then a space and that text exactly |
| `<!-- priorities -->` | See Priorities |
| `<!-- context -->` | See Context |
| `<!-- meetings -->` | `**Meetings:** 9:30 AM Title, 1:00 PM Title`. Empty if no events |
| `<!-- prev-date -->` / `<!-- next-date -->` | Yesterday's and tomorrow's dates, `YYYY-MM-DD` |

### Priorities

A checkbox list, at most 6 items, in this order:

1. **Rolled-over todos:** the action items from Phase 1. If Phase 1 processed nothing, the unchecked action items in the `## Distillation` of the newest note under `4_Archive/Daily Notes/` (look in the newest `YYYY-MM` folder). Escalation: also read the two archived Distillations before that one; a todo unchecked in all three goes onto the Radar with today as `first noted` and off this list. Skip that check with fewer than two earlier Distillations.
2. **Radar items:** each open `- [ ]` item, oldest first, by days since `first noted`: under 3 days leave out; 3-6 `- [ ] Item`; 7-13 `- [ ] Item *(N days)*`; 14-20 `- [ ] Item *(N days, still waiting)*`; 21+ `- [ ] Item *(N days, decide or drop it)*`. Leave out a Radar item a rolled-over todo already covers, or that the weekly note's `## Work Produced` shows done (then add `Resolved?: <item>, <deliverable> shipped` to Context). When in doubt, leave it out.
3. **Stale project:** if any project's `last-touched` is 30+ days ago, one line for the least stale of them: `- [ ] [[Project name]]: no activity in N days, worth a push?` Skip it if a rolled-over todo names that project.

Over 6 items: drop youngest Radar items first, then the stale project line. Never drop rolled-over todos.

### Context

- Line 1 [Personal only]: one sentence from `## Current Context` in Life Domains, the most time-sensitive or seasonal point.
- Only if a Radar item is 14+ days old: `Overdue: <item> (N days), <item> (N days).`
- Only if Phase 1 left learnings unfiled: `Needs a home: <short learning> (from [[YYYY-MM-DD]]).` one per learning.

## Summary

End with a short plain-text report for me:
- First line: "<Vault> daily note ready" (or "already filled in", or what went wrong).
- If Phase 1 processed notes: one line per note with its date and counts of todos, avoidance items, idea stubs, learnings filed, learnings needing a home, and whether it was archived.
- One line each, only when true: "Weather unavailable", "Air quality unavailable" (Personal), any note left in the inbox and why.
Do not paste the daily note into the summary.
