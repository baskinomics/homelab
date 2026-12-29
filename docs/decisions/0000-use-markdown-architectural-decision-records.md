---
status: "accepted"
date: 2026-12-29
decision-makers: repository maintainers
---

# Use Markdown Architectural Decision Records (MADR)

## Context and Problem Statement

This homelab repository collects host configuration files, system maintenance scripts, and tuning choices (for example, kernel sysctl parameters, sensor overrides, DNS wiring, and update tooling). Without recorded rationale, future maintainers cannot tell why a specific setting was chosen, what trade-offs were accepted, or which alternatives were rejected.

Which format and structure should we use to record architectural and operational decisions?

## Decision Drivers

* Records must be plain text, readable directly in Git diffs and on GitHub without special tooling
* The format should be concise enough to actually get used in a small homelab repository
* Alternatives and trade-offs should be captured explicitly, not just the final state
* Decisions should live alongside the repository configuration they govern

## Considered Options

* [MADR 4.0.0](https://adr.github.io/madr/)
* [Michael Nygard's ADR template](https://cognitect.com/blog/2011/11/15/documenting-architecture-decisions)
* [Y-Statements](https://ozimmer.ch/practices/2020/04/27/ArchitectureDecisionMaking.html)
* Unformatted notes / no ADRs

## Decision Outcome

Chosen option: "MADR 4.0.0", because it keeps decisions lean and version-controlled in Markdown while providing structured YAML front matter (`status`, `date`, `decision-makers`) and dedicated sections for decision drivers, considered options, and consequences.

### Consequences

* Good, because architectural and host-tuning decisions have a consistent, reviewable structure in `docs/decisions/`
* Good, because YAML front matter makes status transitions (e.g., `proposed` → `accepted` → `superseded by ADR-XXXX`) explicit
* Good, because zero external CLI tools or build steps are required
* Bad, because writing an ADR adds light process overhead when making major changes
* Bad, because the index in [README.md](README.md) must be updated manually when adding a new record

### Confirmation

Compliance is confirmed during repository review: new files under `docs/decisions/` follow `NNNN-short-kebab-title.md`, start from [adr-template.md](adr-template.md), and are listed in [README.md](README.md).

## Pros and Cons of the Options

### MADR 4.0.0

Standardized Markdown template stored in `docs/decisions/` with YAML front matter and optional sections for detailed trade-off analysis.

* Good, because it scales cleanly from minimal records to detailed trade-off write-ups
* Good, because it is widely recognized and integrates naturally with Markdown viewers and static site generators
* Neutral, because optional sections can be omitted for smaller decisions
* Bad, because it has slightly more boilerplate than a bare Nygard template

### Michael Nygard's ADR template

Minimal template with Title, Status, Context, Decision, and Consequences.

* Good, because it is very short and easy to adopt
* Bad, because it does not natively separate Decision Drivers or Considered Options, which often hides why alternatives lost

### Y-Statements

Single-sentence summary capturing context, facing concern, chosen option, neglected option, quality achieved, and downside accepted.

* Good, because it is extremely compact
* Bad, because complex system-tuning decisions (e.g., kernel/udev interactions and rollback plans) are awkward to fit in one sentence

### Unformatted notes / no ADRs

Keep rationale only in comments, commit messages, or external notes.

* Good, because there is no extra file or template to maintain
* Bad, because rationale is scattered, easy to lose, and hard to review when revisiting old decisions

## More Information

* Specification and templates: <https://adr.github.io/madr/>
* Template used in this repository: [adr-template.md](adr-template.md)
