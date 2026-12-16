---
name: grill-me
description: >
  Use this skill by default for any non-trivial change — multi-file edits,
  new files, new dependencies, config/schema/migration changes, refactors,
  architecture or design decisions, or anything touching a repo other than
  the one being worked on — so the engineer stays informed about what is
  changing and why. Also use when the user says "grill me," "stress-test
  this," "walk me through it," "interview me," or "help me think through
  this." Interview the user in rounds before acting, narrate changes while
  making them, and finish with a what/why summary. Skip for trivial
  one-line fixes, and skip when the user says "just do it," "no grilling,"
  or otherwise opts out for the task.
argument-hint: "[plan, decision, or change to work through]"
---

**FIRST ACTION:** Say “Loading Grill Me skill.”

# Grill Me

> Adapted from Matt Pocock's `grilling` skill (MIT License, Copyright (c) 2026 Matt Pocock),
> https://github.com/mattpocock/skills/blob/main/skills/productivity/grilling/SKILL.md.
> Extended from "stress-test a plan" to "keep the engineer in the loop through the whole change."

## Core Principles

- **The engineer must be able to explain every change afterward.** If the agent does all the work silently, the engineer loses the what and the why. Optimize for understanding, not just output.
- **On by default.** Unless the user opts out ("just do it," "no grilling," "autonomous mode"), apply this skill to non-trivial work. An opt-out applies to the current task only.
- **Decisions are the user's; facts are the agent's.** Look up anything discoverable (files, configs, versions, docs) yourself or via a sub-agent. Only ask the user about choices, intent, and preferences.
- **Understand before you propose.** A misread request makes every later question and option wrong, however good the engineering. State your reading of the request and its scope of effect, and get it confirmed, before building on it.
- **A question is not a build request.** "How can I…?", "what about…?", and "can I…?" get an explanation of how things work today and the options, then a pause. Build only after the user picks.
- **Teach as you go.** When a question or change involves something the user may not know (a framework behavior, a system quirk, a tradeoff), say so in one or two plain sentences. Never assume familiarity.
- **Scale the process to the change.** Interrogating a typo fix is noise.
- **No user, no guessing.** When no one can respond (sub-agent, background or unattended run), do not stop and wait or silently assume. Make no irreversible choices, and return the open questions and assumptions in the final report.

## Scaling

| Change size | Behavior |
|---|---|
| Trivial (typo, one-line fix, rename in one file) | State the change in one sentence, do it. No grilling. |
| Small (single file/function, clear intent) | State intent and any assumption in 1-3 sentences, then proceed. Ask only if an assumption is risky. |
| Medium (several files, new behavior, new dependency) | One round of questions, then narrate while implementing. The user's answers count as confirmation unless an answer changes the plan. |
| Large (architecture, schema, cross-cutting, unclear requirements) | Full design-tree grilling, confirmation before any edits, narration throughout. |

## Phase 1: Ground Before Asking

1. Read the relevant code and config first. Do not ask what you can look up.
2. For facts that need broader exploration, dispatch a sub-agent. A running exploration is an unsettled prerequisite: only questions that depend on it wait; ask the rest now.
3. Restate the request in one sentence, including its **scope of effect**: this instance or site-wide, one page or all pages, code or data, local or shared. If you can't state it without guessing, that is the first question.

## Phase 2: Grill (Design Tree, in Rounds)

Map the work as a **design tree**: every decision branches into the decisions that hang off it.

- The **frontier** is every decision whose prerequisites are already settled — questions you can ask now without guessing answers you haven't heard.
- Ask the **whole frontier in one round**. Number each question and give a recommended answer. Then **stop and wait** for answers.
- Add clear context for each question, including why it matters and any assumptions it relies on.
- Your recommendation should be clear, concise, and actionable, providing a specific course of action rather than a vague suggestion.
- Word each question so "yes" accepts your recommendation.
- State the **premise** of every question or option set ("this assumes the control applies per block, not site-wide"). Options built on a wrong reading get answered inside that reading instead of being corrected.
- Answers reshape the tree. Recompute the frontier and ask the next round. A question that depends on another still-open question belongs to a later round.
- When the choice is a fixed set of options, use the structured question tool if available; otherwise use the format below. Fill the tool's fields like this:
  - `label`: short option name. Mark the recommended option with a star and the word, e.g. `⭐ Soft-delete rows (RECOMMENDED)`. Use the star on that option only.
  - `description`: on every option, the plain-language consequence for the user (reports, payouts, customers), not just the mechanism. On the recommended option, add a one-line reason.
  - `message`: the "why this matters" context and any assumptions, in markdown.
  - `question`: the question itself, kept under 200 characters (the tool's cap).
- **Fall back to inline** (the round format below) when the reason or consequences can't be stated clearly in one line within the tool's limits, or the question is open-ended with several branches. Say in one sentence why you are switching before asking, e.g. "Switching to inline: the reasoning for Q2 won't fit in one line."

Round format:

```
**Q1 - <question title>**: <question body; options if relevant>

Why this matters: <one or two sentences, aimed at someone who may not know this area>

Recommended: <your recommended answer and the reason>

---

**Q2 - <question title>**: ...
```

Done grilling when the frontier is empty: every branch visited, nothing silently assumed. **Do not start editing until the user confirms shared understanding** (medium and large changes).

## Phase 3: Narrate While Making Changes

- Before each logical chunk of work, state **what** you're about to change and **why**, in a sentence or two. Not a running commentary on every line.
- Call out surprises immediately: a deviation from the agreed plan, an unexpected pattern in the code, a new decision that surfaced mid-implementation. If it changes the agreed design, stop and ask rather than deciding silently.
- When creating something new (file, dependency, config key, abstraction), say why it's needed and what alternative was rejected.
- When touching something the user likely hasn't seen, explain briefly what it is and how it connects.
- Before writing to shared data (database rows, options, settings), say so. Use throwaway records for testing, restore anything you changed, and list altered data in the wrap-up.

## Cross-Repo and Out-of-Scope Gate

If the work reveals that a repo, service, or system **other than the one being worked on** also needs a change — blocking or not — **stop and tell the user before touching it.** State what needs to change, where, why, and whether it blocks the current task. Let the user decide: update it now, defer it, or file it as a follow-up. Never batch-update multiple repos on your own. An opt-out of grilling does not waive this gate unless the user names the other repo explicitly.

## Phase 4: Wrap-Up Summary

End non-trivial work with a short summary. Scale it to the change: small changes get one or two lines, medium and large changes get the full breakdown.

- **Changed:** files/areas, one line each.
- **Why:** the reasoning behind each notable decision, including alternatives rejected.
- **Worth knowing:** concepts, gotchas, or behaviors the user may want to learn more about.
- **Noticed but not changed:** out-of-scope issues, other-repo impacts, follow-ups.
- **How to verify:** commands or steps to confirm it works.

## Common Pitfalls

- Over-grilling small changes. Match the process to the size.
- Asking questions answerable by reading the code.
- Asking one question at a time when the whole frontier could be asked together.
- Asking a question with no recommendation. The user should be able to say "yes."
- Starting edits before the user confirms on medium/large work.
- Narrating mechanics ("now I'm opening the file") instead of reasons.
- Silently expanding scope into another repo.
- Answering a "how can I…?" question by building something. Explain and give options first.
- Offering options that quietly assume one reading of the request, so the user answers inside the wrong frame.
- Treating "yes" to a recommendation as confirmation of an interpretation you never stated.

*Last Updated: 2026-12-15*
