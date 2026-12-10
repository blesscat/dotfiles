---
name: openspec-apply-review
description: Implement an agreed change, including any spec edit it needs, then verify it with exactly two independent reviewers per round, for at most five rounds.
---

# OpenSpec Apply Review

Own implementation and independent review only. Do not commit, push, or create
a PR. A passing result hands control back to the caller.

## Apply and establish scope

Record initial worktree status and the existing diff before implementing.
Preserve pre-existing work. Determine review scope from the task's actual
changes, not a blanket exclusion of every initially dirty file. When changes
share a file, distinguish their hunks and necessary context; pause only if
ownership cannot be separated safely.

Complete the agreed plan and relevant checks before dispatching reviewers. When
the change alters product behaviour, an external contract or a data rule, or
makes an existing requirement in `openspec/specs/` untrue (whatever the PR type),
edit the affected requirement(s) in `openspec/specs/<capability>/spec.md` in
place (Requirement + Scenario, short). Run `openspec validate --specs` when a spec
changed. Repair recoverable failures within the approved intent. Do not waive
specified behavior or mark partial work complete to reach review.

## Review packet

Build the packet from:

- the agreed plan and acceptance criteria;
- the affected `openspec/specs/` files;
- baseline, current diff, included changes, and excluded pre-existing changes;
- validation commands and results;
- the code-readability-guardrails and testing-guardrails rules, loaded from
  the active installation.

For later rounds, refresh the current diff and validation results. Reuse context
already read only when it remains unchanged; reread changed or newly relevant
files. Give each fresh reviewer enough current context to judge the result
independently.

## Exactly two reviewers

Dispatch exactly two independent, read-only reviewers per round, in parallel
when supported. Both receive the same current packet and round number.
Do not substitute a self-review or a single reviewer.

- Reviewer A checks the agreed intent and the spec requirements. A behaviour,
  contract or data-rule change, or any change that makes an existing requirement
  in `openspec/specs/` untrue, without the matching spec edit is a finding, and
  so is any new change folder.
- Reviewer B checks implementation behavior, integration, regressions, and tests.

Both reviewers check changed code and tests against the
code-readability-guardrails and testing-guardrails rules included in the
packet. Violations of these codified rules are actionable in-scope findings,
not personal style preferences.

Both may inspect directly required dependencies to understand changed behavior.
Keep actionable findings within this change; exclude unrelated cleanup,
speculative improvements, and personal style preferences. Reviewers must not
edit, stage, commit, install, publish, or trigger external actions.

Use P0 (blocker), P1 (high), P2 (medium), or P3 (low) in both reports.
Require each report to include a verdict, P0–P3 findings with file:line evidence
and the affected requirement or contract, minimal remediation,
verification gaps, and residual risk. A passing report needs evidence of what
was inspected, not just a verdict label. Wait for both reports before triage.

## Triage and bounded fixes

The primary agent validates findings against evidence and the approved intent.
Dismiss duplicates, unsupported claims, and out-of-scope requests with a reason.
Severity follows concrete impact; do not promote minor findings to force a round.

Fix valid in-scope findings and rerun affected checks. Necessary tests, helpers,
or configuration files do not by themselves expand scope when they implement
already agreed behavior. Ask only when the fix changes intended behavior,
acceptance criteria, authority, or a material product/design decision.

The initial pair is round 1. After any accepted fix or material behavior change,
rerun affected checks, refresh the packet, and obtain another pair. Stop after
five rounds; round 5 must pass, and no round 6 may start.

The gate passes only when both current reports contain no valid in-scope P0 or
P1 findings. Report P2/P3 findings as residual risk.
Missing reviewer capability, incomplete reports, unresolved material ambiguity,
or a failing fifth round blocks handoff.

## Handoff

Report completed tasks, reviewed scope and exclusions, both final verdicts,
round count, accepted/dismissed findings, verification results, and residual risk.
On failure, report the unresolved condition without claiming readiness for
publication.
