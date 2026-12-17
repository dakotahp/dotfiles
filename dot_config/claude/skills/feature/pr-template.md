# PR Template

Use this file for every PR the feature skill opens. It overrides any PR template in the repo.

## Title

```
[TICKET-ID] Imperative summary
```

- The ticket ID always comes first, in square brackets, in upper case: `[APP-1234]`.
- After the ID, write a short imperative summary: `[APP-1234] Add CSV export to reports`.
- With no ticket, leave out the brackets. Do not invent an ID.

## Body

Write for a reviewer who knows the repo but has no context on this project or ticket. Use these four headings, in this order.

```markdown
## Overview

## Technical Approach

## How to Verify

## Ticket
```

Do not list test results, test commands, or other proof that the work was done. CI already runs the tests.

### Overview

Say what the change does and why, in plain words.

- Start with one or two sentences. For a small change, stop there.
- Add one short paragraph only when the reviewer needs more to make sense of the change. Two common cases:
  - The code is not used yet. Say what later work will use it for.
  - The change makes sense only with some backstory. Give the least backstory that makes it clear.
- End with the At a glance list. Every PR gets it, small ones too.
- No code identifiers here, except the flag name in the list. Describe behavior, not names.

Small change:

> Adds the move-in date to the unit detail API response, so the app can show it without a second request.
>
> - **Live impact:** Live
> - **Feature flag:** None
> - **Risk:** Low — adds one field to a response
> - **QA:** Code review

Change that needs a second paragraph:

> Adds a calculator that estimates a renewal offer from a unit's rent history.
>
> Nothing calls it yet. A later ticket uses it to prefill the renewal form, so this PR only adds the calculator and its tests.
>
> - **Live impact:** Dark: unused
> - **Feature flag:** `iq_renewal_offers`
> - **Risk:** Low — new code with no callers
> - **QA:** Code review

#### At a glance

Four lines, in this order. They tell a reviewer in seconds what changes on deploy, how hard to look, and how much human testing the PR needs.

```markdown
- **Live impact:** <value>
- **Feature flag:** `<flag name>` or None
- **Risk:** <level> — <the change that set the level, in a few words>
- **QA:** <the QA for that level, from the risk table>
```

When the ticket gives a Live impact and a Risk, start from those values. Change them only when the diff shows they are wrong.

**Live impact.** Use one of these values. When more than one fits, use the first that fits. One exception: when parts of the PR have different values, give the main change's value first, then the live part. For example: `Dark: behind flag; live: preference resolver refactor`, or `Dark: unused; live: faster report query`.

- **Live**: users or systems see a change after deploy.
- **Live, no behavior change**: the code runs after deploy, but nothing should behave differently. For example, a refactor, a speed fix, or a dependency update.
- **Dark: behind flag**: the new behavior runs only when the flag is on. A new flag, or one not yet launched, counts as off.
- **Dark: unused**: nothing calls the new code yet.
- **None**: nothing changes at runtime. For example, tests, docs, CI, or dev tooling.

**Feature flag.** Name the flag for the whole project, even when this PR does not check it. Look in this order: the diff, the ticket, the TRD's rollout section, then the project's main note in the Work vault. Write None only when no source names a flag. Never invent a flag name. Any switch that turns behavior on per account or per user counts as a flag, such as a ProductFeature.

**Risk.** Judge two things: blast radius, which is how much breaks if the change fails, and whether a revert undoes it. Use the highest level that any part of the PR matches. When you are unsure between two levels, use the higher one. Good tests never lower the level, because every PR needs them. The reason names the change that set the level.

| Level | Examples | QA it calls for |
|---|---|---|
| N/A | Nothing changes at runtime: tests, docs, comments, CI config, dev tooling. | None |
| Low | Dark code. Copy or style changes. Logging. A new table or a new nullable column. A refactor of code with few callers. New code with few callers. A revert undoes all of it. | Code review |
| Medium | Behavior users see changes. Shared code with many callers changes. New or changed queries on busy pages. Background job changes. A backfill that a script can undo. A new call to an outside service. A change to an API response that clients read. A minor dependency upgrade. A flag turned on. | Manual check of the How to Verify steps on staging |
| High | Login, sessions, permissions, or access rules. A data migration that a revert cannot undo: deleted rows, dropped columns, overwritten values. Billing or payments. Personal data or secrets. A schema change that locks a large table. A major framework or language upgrade. Deploy or infrastructure config. Actions that a revert cannot take back, such as emails to customers or writes to outside systems. | QA on staging before merge, and a rollback plan in Technical Approach |

A flag that is off lowers Medium to Low. It never lowers High: a flag check can fail open, and migrations run whatever the flag says.

### Technical Approach

Explain how the change works, at the level of the design first.

- Open with one or two sentences that give the shape of the solution in plain words. A reviewer should understand the approach from these alone.
- Then, if it helps, a short list of the main parts: which piece does what, and how they connect. Name a class, file, or endpoint only where the name helps the reviewer find it.
- Do not open with a list of identifiers, types, and value ranges. The reviewer loses the overall idea in the detail.
- Assume the reviewer does not know this area of the code well. Pick the details that help them follow the approach, and leave out the rest.
- When the hotspot check left a file at Rule 1 or 2, or flagged a Rule 3 file, end with one line per file: the file, its grade before and after, and what was done or proposed.

Weak opening:

> Adds `move_in_on` to `UnitSerializer#as_json` as an ISO 8601 `date`, nullable, read from `leases.start_date`.

Better opening:

> The unit detail response now includes the move-in date from the current lease. Units with no current lease return no date.

### How to Verify

Give the manual steps a reviewer can follow to see the change work: where to go, what to do, and what they should see.

- Write numbered steps, with the expected result at the end.
- Include any setup the steps need, such as a seed, a feature flag, or a test account.
- At Medium or High risk, include a step that checks the change that set the risk level, even when it is not the main feature.
- When nothing can be checked by hand, for example code that nothing calls yet, write one line that says so.
- Run each step that you can run from the worktree, for example with curl against a local server or in a console. End each step you did not run with _(not run)_, so the reviewer knows to check it with care.

> 1. Open any unit with a current lease in the app.
> 2. Open the unit detail panel.
> 3. The move-in date shows under the lease term. A unit with no current lease shows no date.

### Ticket

A link to the ticket, for example `[APP-1234](<ticket URL>)`. With no ticket, write "No ticket." Do not link a spec, TRD, or other doc instead. In stacked mode, also link the PR this one builds on.
