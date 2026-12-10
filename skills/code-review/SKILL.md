---
name: code-review
description: "Run a comprehensive code review on uncommitted work or specific commits. Use when asked to review code, check quality, security, maintainability, or functionality."
argument-hint: "Ticket number and small description of the work being reviewed (e.g., PROD-12345 - Mock Setup Feature Request [uncommitted | last N commits | startHash..endHash]). Add context as needed."
disable-model-invocation: true
---

# Code Review Guidelines

## Requesting a Code Review

Code reviews should be comprehensive assessments of code quality, security, maintainability, and functionality. The agent needs clear context about what code to review.

**CRITICAL: Always specify whether the code is uncommitted or spans specific commits.**
**CRITICAL: Always review actual git commits/diffs to verify what code changes are included. Do not assume or infer changes—only document what is actually in the commits.**
**CRITICAL: Always verify the correct branch is checked out before reviewing.**
- Run `git branch --show-current` to confirm the active branch
- If the branch does not match the ticket, inform the user:
  > "Please check out the branch for [TICKET-NUMBER] before proceeding. You can do this with: `git checkout <branch-name>`"
- Do not switch branches on behalf of the user.
- Uncommitted work should be reviewed in the context of the current branch.
- **CRITICAL: If the review scope is not specified (uncommitted, last N commits, or commit range), ask the user before proceeding:**
> "Should I review uncommitted changes, or specific commits? If commits, how many or what range?"

---

## Input Requirements

**CRITICAL: If the ticket number is unknown**
- check the branch name for a ticket number (e.g., `feature/PROD-12345-new-feature` or `bugfix/PROD-12345-fix-issue`)
- If no ticket number is found, ask the user for the ticket number:
> "Please provide the ticket number for this review (e.g., PROD-12345) before I begin."

If the user provides extra context about what they built, use it to inform the review.
If no extra context is given, infer scope from the diff/commits alone.

## How to Request a Code Review

### Option 1: Uncommitted Work (Most Common)

Use this when you have local changes that haven't been committed yet:

```
Review all uncommitted work for [TICKET-NUMBER] - [Ticket Name]
Focus on: best practices, security, maintainability, and functionality
```

**Example:**
```
Review all uncommitted work for PROD-12345 - Mock Setup Feature Request
Focus on: best practices, security, maintainability, and functionality
```

### Option 2: Specific Commits

Use this when the work spans multiple commits:

```
Review the last [X] commits for [TICKET-NUMBER] - [Ticket Name]
Focus on: best practices, security, maintainability, and functionality
```

**Example:**
```
Review the last 3 commits for PROD-12345 - Mock Setup Feature Request
Focus on: best practices, security, maintainability, and functionality
```

### Option 3: Commit Range

Use this when you know the exact commit range:

```
Review commits [START_HASH]..[END_HASH] for [TICKET-NUMBER] - [Ticket Name]
Focus on: best practices, security, maintainability, and functionality
```

**Example:**
```
Review commits abc123..def456 for PROD-12345 - Mock Setup Feature Request
Focus on: best practices, security, maintainability, and functionality
```

## Code Review Process (Agent Workflow)

When performing a code review, the agent should:

### 1. Identify the Scope

- Use `git status` to see uncommitted changes
- Use `git log --oneline -X` to see recent commits
- Use `git diff` to view uncommitted changes
- Use `git show --stat <commit>` to see files changed in specific commits
- Include untracked files in uncommitted reviews: `git ls-files --others --exclude-standard` (`git diff` does not show new files)
- For a whole branch, diff against the merge-base: `git diff --merge-base <base-ref>` and `git log <base-ref>..HEAD --oneline`
- **Validate before reviewing:** confirm any ref resolves (`git rev-parse <ref>`) and the diff is non-empty. If not, stop and tell the user instead of producing an empty review.

**Note:** If reviewing a teammate's branch, commits may include upstream merges from main that are unrelated to the ticket. The merge-base diff removes most of that noise. Otherwise, focus only on commits authored for this ticket by inspecting commit messages or using `git log --oneline --author`.

### 2. Review All Changed Files

- Read complete changed files (not just diffs when possible)
- Understand context and integration with existing code
- Check for patterns, consistency, and architecture decisions
- **Load the repo's documented standards first.** Look for `CODING_STANDARDS.md`, `AGENTS.md`, and the workspace `copilot-instructions.md`. When a change violates a documented rule, cite the file and the rule. A documented repo standard always wins over the generic checklists below.
- Skip anything tooling already enforces (ESLint, Prettier, phpcs) unless the tooling is failing or bypassed. Mention it only if the fresh verification run in step 3 reports it.
- For very large diffs, an optional approach is to review per area (e.g. one sub-agent per top-level directory) and aggregate. Default to a single pass so context stays shared.

### 3. Verify Requirements Coverage Against the Ticket

**CRITICAL: Don't just assess code quality in the abstract — verify the code actually does what the ticket asked for.**

- Find the spec in this order: the ticket (Jira description, linked doc), issue references in commit messages, a path the user passed, then a spec file under `docs/`, `specs/`, or `.scratch/` matching the branch or feature. If none is found, ask the user once; if there is no spec, state "no spec available" in the report and review standards and quality only. Never infer requirements.
- If the ticket has a written spec (e.g. an Acceptance Criteria/Implementation Notes/Verification list in a tickets.md, Jira description, or linked doc), read it and check the delivered code against **every** bullet, not just the ones the user highlighted.
- Flag anything in the spec that the diff doesn't actually address, even if unrelated to the four quality dimensions below.
- **Note incidental changes (loosely).** Fixing a nearby bug or cleaning up an area while already working in it is normal and welcome here. Report such changes as informational (ℹ️), not as scope-creep failures. Escalate only when the unrelated change is large, risky, untested, or hard to separate from the ticket in review.
- **Distrust existing checkboxes/status markers.** If the ticket doc itself already claims an item is done (e.g. `- [x] Manual sandbox test ...`), re-verify it against the actual diff/commit — don't take a pre-existing checkmark at face value. A checkbox marked done next to prose admitting it wasn't done (e.g. "not yet exercised in this session") is itself a finding to report, not something to silently trust.
- Re-run the project's own verification commands (`npm run check`, `npm test`, `npm run build`, etc.) against the actual commits/branch under review rather than trusting a stale "all pass" claim written at implementation time — formatting/lint state can drift after the fact (e.g. an editor auto-formatter reformatting a file post-verification, then getting committed) and only a fresh run catches it.
- Report gaps as their own "Requirements Coverage" section (see template below), separate from the four quality dimensions — a fully covered, well-implemented requirement is still a code quality problem if it's badly written, and a beautifully written implementation is still incomplete if it skips part of the spec.

### 4. Assessment Categories

Evaluate code across four dimensions:

#### Best Practices (Code Quality)

- Code organization and structure
- TypeScript/JavaScript patterns and idioms
- Error handling approach
- Documentation (JSDoc, comments)
- Modularity and reusability
- Naming conventions
- Code duplication

#### Security

**Trigger:** Apply this section when the diff touches a trust boundary: routes, AJAX or form handlers, auth or sessions, uploads, outbound HTTP, SQL with variables, output of user or ACF data, post/article/feed/search/api responses, caching, dependencies, CI workflows, or secrets. If none apply, report "Security: N/A, no trust boundary touched" and omit the rest of the template's Security section.

**Method:**
- Load the `security-best-practices` skill if it is installed and follow its Review Mode. Use its Red Flags and Verification as the checklist, plus the relevant reference file.
- If it is not installed, use the fallback checklist below.
- Read **removed** lines as closely as added ones. A deleted capability check, nonce, or validator, a weakened schema, a widened CORS list, or a permission callback changed to always-true is a regression.
- Trace input from source to sink across files and callers, not only within the diff.
- Check that denied paths (unauthorized, wrong owner, invalid input) have tests.
- Run `npm audit` or `composer audit` when dependencies changed. Do not judge dependency safety by eye.
- Grade each finding Critical, High, Medium, or Low. List anything you could not verify.

**Fallback checklist (only when the skill is unavailable):**
- Input validation at the boundary, and output escaping for the context
- Authentication, plus per-resource authorization (IDOR) and CSRF on state changes
- Mass assignment, and response fields shaped by an allowlist
- Secrets in the diff or untracked files, and sensitive data in logs or telemetry
- SSRF, open redirects, file uploads, XML and deserialization
- Rate limiting, CORS and CSP changes, session and token handling
- Gated (paywalled) content exposed through any route, and personalized responses in shared caches
- Dependency, lockfile, and CI workflow changes

#### Maintainability

- Code readability
- Documentation quality
- Test coverage
- Logging and monitoring
- Configuration management
- Upgrade path for dependencies
- Debugging capabilities

#### Functionality

- Feature completeness
- Edge case handling
- Error recovery
- Performance considerations
- Scalability approach
- Resource cleanup
- Integration with existing systems

#### Database Query Safety (Critical for Production Systems)

**CRITICAL:** Always verify that database queries are properly bounded to prevent performance issues in production environments with large datasets.

**Required Checks:**

1. **Query Result Limits**
   - ✅ All queries must specify a result limit (e.g., `posts_per_page`, `LIMIT`, max page caps)
   - ✅ Pagination must have maximum page boundaries
   - ❌ Never allow unbounded queries that could return millions of rows

2. **Date Range Constraints**
   - When querying time-series data, use date bounds (e.g., last 30 days, published after X)
   - Avoid open-ended date ranges on large tables

3. **Index-Friendly Queries**
   - Ensure queries use indexed columns (post_status, post_type, dates, term relationships)
   - Avoid queries that require full table scans

4. **Common Query Patterns to Verify**

   **WordPress WP_Query:**
   ```php
   // ✅ GOOD - Bounded query
   new \WP_Query([
     'posts_per_page' => 20,  // Always set a limit
     'paged' => $page,         // Bounded pagination
     'post_status' => 'publish',
     'date_query' => [         // Optional: date bounds
       'after' => '30 days ago'
     ],
   ]);

   // ❌ BAD - Unbounded query
   new \WP_Query([
     'posts_per_page' => -1,  // Returns ALL posts - dangerous!
     'post_status' => 'publish',
   ]);
   ```

   **Direct Database Queries:**
   ```php
   // ✅ GOOD - With LIMIT
   DB::table('posts')
     ->where('post_status', 'publish')
     ->limit(100)
     ->get();

   // ❌ BAD - No limit
   DB::table('posts')
     ->where('post_status', 'publish')
     ->get();  // Could return millions of rows
   ```

   **Elasticsearch Queries:**
   ```php
   // ✅ GOOD - Bounded size
   $args = [
     'size' => 20,
     'from' => $offset,
   ];

   // ❌ BAD - Unbounded or excessive size
   $args = [
     'size' => 10000,  // Too large
   ];
   ```

5. **Maximum Page Caps**
   - Implement maximum page boundaries for paginated endpoints
   - Example: Cap at page 50 or 100 to prevent deep pagination performance issues

6. **Batch Processing Safety**
   - When processing multiple IDs, validate input count and enforce limits
   - Example: `if (count($post_ids) > 100) { throw new Exception('Too many IDs'); }`

7. **Test with Production-Scale Data**
   - Consider query performance with millions of records
   - Verify indexes exist for query conditions
   - Use `EXPLAIN` to validate query plans

**Red Flags:**
- ⚠️ `posts_per_page => -1` (returns all posts)
- ⚠️ Queries without `LIMIT` clauses
- ⚠️ Unbounded pagination (no max page check)
- ⚠️ Queries spanning entire table without date constraints
- ⚠️ Missing `post_status` filters on post queries
- ⚠️ Batch operations without size limits

#### Design Smells (Judgement Calls)

A short baseline of design smells (after Fowler, _Refactoring_) to check in the diff when the repo documents nothing on the topic. Every item is a labelled judgement call ("possible Feature Envy"), never a hard violation. A documented repo standard overrides this list, and anything tooling enforces is skipped. Quote the hunk and suggest the fix.

- **Mysterious Name**: a function, variable, or type whose name doesn't reveal what it does or holds. → rename it.
- **Duplicated Code**: the same logic appears in more than one hunk or file. → extract and share it.
- **Feature Envy**: a method that uses another object's data more than its own. → move it to the data it uses.
- **Data Clumps / Primitive Obsession**: the same few fields travel together, or a primitive stands in for a domain concept. → bundle them into a type.
- **Repeated Switches**: the same `switch`/`if` cascade on one type recurs. → use a shared map or polymorphism.
- **Shotgun Surgery / Divergent Change**: one change forces scattered edits, or one file changes for unrelated reasons. → regroup by reason to change.
- **Speculative Generality**: abstractions, parameters, or hooks added for needs the spec doesn't have. → remove them until a real need shows.

### 5. Provide Structured Feedback

Format feedback clearly with ratings and actionable recommendations:

```markdown
## Code Review: [TICKET-NUMBER] - [Ticket Name]

### 📋 Requirements Coverage
- ✅ [Ticket requirement fully met] — [where/how]
- ⚠️ [Ticket requirement partially met or gap found] — [what's missing, and whether it's an acceptable documented deferral or an actual miss]
- ❌ [Ticket claims done but isn't] — [e.g. a checkbox marked `[x]` contradicted by the diff, prose, or a fresh verification-command run]
- ℹ️ [Incidental change not in the ticket] — [what was fixed in passing; note only if it needs separate attention]
- _No spec available_ — [use when no spec was found; requirements coverage skipped]

### 📐 Standards & Design Smells
- [Violations of documented repo standards, citing file and rule]
- [Judgement-call smells, labelled as such, with the quoted hunk]

### ✅ Best Practices - [RATING]
- [Assessment summary]
- [Key strengths]
- [Areas for improvement if any]

### ✅ Security - [RATING or N/A]
_If no trust boundary was touched, write "N/A, no trust boundary touched" and omit the rest of this section._

**Findings (by severity):**
- 🔴 Critical / 🟠 High / 🟡 Medium / 🔵 Low: [file:line] [issue], [impact], [fix with code example]
- 🛑 Needs developer sign-off: [auth/session, CORS/CSP, upload, public route, scope or role change, etc.]

**Verified in this diff:**
- ✅ [Protection actually present in the changed code]

**Not verified:**
- [Callers, config, or behavior outside the diff that could not be checked]

### ✅ Maintainability - [RATING]
- [Assessment summary]

**💡 Enhancement Suggestions:**
1. [Optional improvement 1]
2. [Optional improvement 2]

### ✅ Functionality - [RATING]
- [Feature assessment]
- [Completeness check]

### 📋 Dependencies Added/Updated
- [List of new or updated dependencies]

### 🎯 Overall Assessment
- [Production readiness]
- [Key strengths]
- [Critical issues if any]
- **Rating: X/10** - [Overall verdict]
```

#### Rating Scale

- **EXCELLENT** - Exceeds standards, exemplary code
- **STRONG/GOOD** - Meets all standards, minor improvements optional
- **FAIR** - Meets basic standards, some improvements recommended
- **NEEDS WORK** - Below standards, improvements required

#### Overall Rating

- **9-10/10** - Production-ready, excellent quality
- **7-8/10** - Production-ready with minor improvements
- **5-6/10** - Needs improvements before production
- **Below 5/10** - Significant issues, major rework needed

### 6. Document Findings

- Create clear, actionable recommendations
- Include code examples for suggested improvements
- Reference specific files and line numbers using markdown links
- Highlight critical issues that block production deployment
- Note best practices that were exemplary

## Request Format Best Practices
Ticket numbers are always in the format `PROD-12345` (case-insensitive on input, always rendered as `PROD-12345` in output).

### Examples of valid inputs:
- PROD-12345
- Prod-12345
- prod-12345

✅ **Good requests include:**
- Specific scope (uncommitted, last N commits, or commit range)
- Ticket number and descriptive name
- Focus areas (or default to all four dimensions)

❌ **Avoid vague requests:**
- "Can you review my code?" - No scope specified
- "Review this" - No context provided
- Asking to review without git information

## Common Review Scenarios

### Scenario 1: Pre-Commit Review

- Developer has uncommitted work
- Wants to verify quality before committing
- Agent reviews using `git diff` and `git status`

### Scenario 2: Pre-Pull Request Review

- Developer has multiple commits on feature branch
- Wants comprehensive review before creating PR
- Agent reviews using `git log` and `git show` for each commit

### Scenario 3: Security-Focused Review

- Developer implemented authentication or authorization
- Needs security-specific assessment
- Agent reviews with emphasis on security dimension, loading `security-best-practices` and its relevant references

### Scenario 4: Post-Implementation Validation

- Feature is complete and tested locally
- Final quality check before PR
- Agent performs comprehensive four-dimension review

## After the Review

Once the review is complete:

1. **Address Critical Issues**: Ask if we should fix any blocking security or functionality problems
2. **Consider Recommendations**: Evaluate optional improvements for effort vs. benefit
3. **Document Decisions**: If declining recommendations, document why in commit message or PR
4. **Request Re-review**: If significant changes made, request another review
5. **Proceed with Confidence**: Once approved, commit and create PR

---

*Last Updated: 2026-12-10*
