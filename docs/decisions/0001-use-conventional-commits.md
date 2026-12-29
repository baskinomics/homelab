---
status: "accepted"
date: 2026-12-29
decision-makers: repository maintainers
---

# Use Conventional Commits v1.0.0

## Context and Problem Statement

This repository contains shell scripts and host configuration files updated incrementally over time. Free-form commit messages make it difficult to scan history, distinguish bug fixes from behavioral changes, or identify which subsystem a commit affects (for example, `update`, `sysctl`, `sensors`, or `network`).

Which commit message convention and enforcement mechanism should we adopt?

## Decision Drivers

* Commit history should be human-readable and machine-parseable
* Enforcement should work offline and require zero external package managers or runtimes (no Node.js/npm/Python dependency in this repo)
* Hooks and templates must be tracked in Git so any clone can opt in with a single command
* Standard Git-generated messages (merges, reverts, fixups) must pass without friction

## Considered Options

* Conventional Commits v1.0.0 with a tracked Bash `.githooks/commit-msg` hook and `.gitmessage` template
* Conventional Commits v1.0.0 enforced via `commitlint` + Husky (Node.js)
* Free-form commit messages with no enforcement

## Decision Outcome

Chosen option: "Conventional Commits v1.0.0 with a tracked Bash `.githooks/commit-msg` hook and `.gitmessage` template", because it enforces the [Conventional Commits v1.0.0](https://www.conventionalcommits.org/en/v1.0.0/) specification locally using only Bash and standard Git configuration, matching the lightweight shell-first nature of this repository.

### Consequences

* Good, because commit history becomes consistent and searchable by type and scope
* Good, because breaking changes (`!` or `BREAKING CHANGE:`) are explicitly flagged
* Good, because zero third-party packages or lockfiles are added to the repository
* Bad, because Git does not automatically activate `.githooks/` on fresh clones; each contributor must run the one-time `git config --local` commands
* Bad, because the Bash hook validates structure and rules locally rather than running full semantic checks or CI status gates

### Confirmation

Confirmed by checking:

1. `git config --local core.hooksPath` returns `.githooks` and `git config --local commit.template` returns `.gitmessage`.
2. `.githooks/commit-msg` passes valid Conventional Commits messages (including merges, reverts, fixups, scopes, breaking changes, and bodies separated by a blank line) and rejects malformed headers or missing blank lines before bodies.

## Pros and Cons of the Options

### Conventional Commits v1.0.0 with Bash `.githooks/commit-msg` and `.gitmessage`

A versioned Bash hook validates the commit header and body separation against v1.0.0 rules, paired with a commented commit template.

* Good, because it runs instantaneously with no extra tooling beyond Git and Bash
* Good, because `.githooks/commit-msg` is simple to audit and maintain
* Neutral, because contributors must activate `core.hooksPath` once per clone
* Bad, because it does not enforce server-side rules unless duplicated in CI

### Conventional Commits v1.0.0 via `commitlint` + Husky

JavaScript-based linting and hook management.

* Good, because it offers rich, ecosystem-standard rule configuration
* Bad, because introducing `package.json`, `node_modules`, and a Node.js toolchain is disproportionate for a small shell/config homelab repository

### Free-form commit messages

No convention or automated validation.

* Good, because there is zero setup or commit-time friction
* Bad, because commit intent, affected subsystem, and breaking changes are inconsistent across history

## More Information

* Specification: <https://www.conventionalcommits.org/en/v1.0.0/>
* Hook implementation: [`.githooks/commit-msg`](../../.githooks/commit-msg)
* Commit template: [`.gitmessage`](../../.gitmessage)
* Contributor instructions: [`CONTRIBUTING.md`](../../CONTRIBUTING.md)
