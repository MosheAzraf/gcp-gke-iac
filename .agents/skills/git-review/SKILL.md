---
name: git-review
description: Review staged, unstaged, and untracked Git changes before a commit. Report actionable findings in English without modifying files or Git state.
---

# Git Review

Review local Git changes and report actionable problems before a commit.
Write all review output in English.

## Read-Only Constraints

- Do not modify, create, delete, format, or stage files.
- Do not create commits or change Git configuration, branches, or history.
- Do not update learning logs or write review reports to disk.
- Do not run project scripts, hooks, tests, or formatters.
- Use read-only Git inspection with external diff and text conversion disabled.
- Do not reproduce secret values in commands or findings.

## Review Workflow

1. Confirm that the current directory belongs to a Git repository.
   If it does not, explain the limitation and stop.
2. Read the applicable AGENTS.md instructions.
3. Identify staged changes, unstaged changes, and untracked files that
   are not ignored. If there are no changes, report that and stop.
4. Review staged and unstaged diffs separately. For partially staged
   files, inspect the staged content as well as the working-tree content.
   Read relevant surrounding code and documentation when needed.
5. Inspect untracked text files without executing them. Identify binary
   files and other content that cannot be meaningfully reviewed, and
   disclose these limitations.
6. Look for correctness problems, regressions, security issues,
   documentation contradictions, and violations of project instructions.
   Focus on issues introduced or exposed by the local changes.
7. Report only actionable findings supported by evidence. Exclude purely
   cosmetic suggestions. Separate unresolved questions from findings.

## Findings Format

Start with the review scope: staged, unstaged, and untracked changes.

List findings in descending severity:

- Critical: a demonstrated risk of severe compromise, data loss, or
  widespread failure requiring immediate attention.
- High: a serious security or correctness problem affecting an important
  workflow.
- Medium: a meaningful defect with a narrower impact or specific trigger.
- Low: a concrete, actionable issue with limited impact.

For each finding, include:

- A concise English title and severity.
- The affected file and a line or line range when available.
- Whether it concerns staged, unstaged, or untracked content.
- The evidence, triggering conditions, and practical impact.
- A brief suggested correction without applying it.

If a secret is detected, report its location and type without quoting
its value.

End with unresolved questions and review limitations, including that
tests were not run. If no actionable findings are identified, state
that explicitly without claiming the changes are free of defects.
