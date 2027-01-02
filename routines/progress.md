# Progress Log

Append-only. The routine writes here at the end of every run, including failed runs.
Do not reorganize or summarize this file — the raw sequence is the audit trail.

## Codebase Patterns

<!--
Read first on every run. Hard cap: 20 lines. When adding one, prune the least useful.
Only general, reusable knowledge belongs here — not story-specific detail.

Examples of the right kind of line:
- Service objects live in app/services and always return a Result struct
- Migrations are never written by the routine; they are flagged for a human
- Feature specs need the dev server on :3000
-->

- Tests must NOT require Redis: `config/environments/test.rb` sets `config.active_job.queue_adapter = :test` (app uses `:sidekiq` elsewhere, set in config/application.rb). Any job enqueued in a spec (e.g. Active Storage `AnalyzeJob` on photo attach) otherwise raises `RedisClient::CannotConnectError`. Redis IS installed here but the suite must stay self-contained.
- PG needs trust auth: set 127.0.0.1/::1/local to `trust` in /etc/postgresql/16/main/pg_hba.conf, then reload; config/database.yml uses user postgres, no password.
- Pushing: `git push` over Bash WORKS here now (probe with `git push --dry-run` first). Prefer it — hand-copying large files (backlog.json ~480 lines) into MCP `push_files` risks JSON-breaking transcription errors. Flow: create the branch via MCP `create_branch` (from master) or `git checkout -B`, commit locally, `git push -u origin <branch>` (retry with backoff on network errors), then MCP `create_pull_request` (draft). Fall back to MCP `push_files` only if a push is denied. Default branch is `master`.
- The fresh clone can boot on a DETACHED HEAD that is AHEAD of the local `master` ref (seen: b575592 vs stale 7423bdb — merged PRs missing from local master). `git checkout -B <branch> master` then silently bases on the stale ref and reverts files. ALWAYS `git fetch origin master` in Phase 0 and branch off `origin/master`, never the bare local `master`. Re-run `bin/verify` after re-basing to confirm you built on the true master.
- Shared UI: PlatformCore::Ui::* in components/platform_core/app/public/. FormFieldComponent supports type: :select. ButtonComponent takes variant/size/href/method/params/confirm/type/aria_label/pressed (no arbitrary classes); toggle buttons (vote, feedback Support) pass pressed: true/false to emit aria-pressed and pair it with an emphasized variant.
- Never hand-roll button/table/form/select/flash markup — compose the Ui components. Update /design (app/views/design/show.html.erb) when adding a component option.
- Env setup a fresh clone needs before `bin/verify` works: `bundle install`, then put
  gem exe wrappers on PATH — `export PATH="/opt/rbenv/versions/3.3.6/bin:$PATH"` (else
  `bundle exec rspec/rubocop/packwerk` = "command not found"); start Postgres with
  `pg_ctlcluster 16 main start` and set its pg_hba host lines (127.0.0.1/::1) to `trust`
  (app connects as `postgres` with empty password); run `bin/rails tailwindcss:build`
  (builds/tailwind.css is gitignored) or request specs 500 on the missing asset.
- Convention: every index/collection view guards with `<% if @coll.any? %>` and renders
  `PlatformCore::Ui::EmptyStateComponent` (optional `empty.with_action`) for the zero-case.
- Views compose only `PlatformCore::Ui::*` components + Tailwind tokens; write class
  strings as literals (never interpolate) or the standalone Tailwind build purges them.
- Modules cross boundaries only via `PlatformCore::EventBus` or a sibling's `app/public`
  API; a module references users by id through `PlatformCore::Graph`, never the User model.
- Check suite is `bin/verify`. Tool wrappers vary by container: `bundle exec rspec/rubocop/packwerk` works once `/opt/rbenv/versions/3.3.6/bin` is on PATH; `bin/rspec` binstubs may not exist (generate with `bundle binstubs`, but never commit them). In request specs use `Capybara.string(response.body)` + have_css to assert several attrs on one element.
- A fresh clone lags in-flight PR branches: in Phase 0, reconcile each `ready` item against the open PR list and never rebuild an item that already has an open PR (mark it `done`). Pick items in modules with zero file overlap with open PRs to avoid merge conflicts.
- N+1 in a collection view: a module resolves users only through `PlatformCore::Graph`, so batch with `PlatformCore::Graph.users(ids)` (id=>user hash, avatars preloaded) built once in the controller, never per-row `Graph.user`. Prove flatness by counting `platform_core_users` SQL (subscribe to `sql.active_record`) across a small vs large page in a request spec.
- Icon-only controls need `aria_label:` on `ButtonComponent`; wrap the decorative glyph in `<span aria-hidden="true">`.
- Personal-inbox modules (notifications, messaging) live in the nav SESSION AREA with an unread badge (`Modules.enabled?` guard + `<Module>::Inbox.unread_count` + BadgeComponent), NOT the browse-pill row: set `nav: false` in `PlatformCore::Modules::CATALOG`. Engine `root_path` helpers return a TRAILING slash (`/messaging/`) — assert that exact href in specs.
- Screenshots ARE possible here (past runs wrongly assumed DB denial blocked them): start PG, `RAILS_ENV=development bin/rails db:prepare` (photo-attach seed fails on Redis — seed minimal no-photo data via `bin/rails runner`), boot `bin/rails s`, drive Playwright from `/opt/node22/lib/node_modules` with chromium `/opt/pw-browsers/chromium-1194/chrome-linux/chrome --no-sandbox`.

---

## Runs

## 2026-08-08 17:40 — F-024
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/31
Changed: components/notifications/app/models/notifications/notification.rb, components/notifications/app/services/notifications/deliver_direct.rb, components/notifications/app/views/notifications/notifications/index.html.erb, components/notifications/lib/notifications/events.rb, docs/roadmap.md, spec/lib/notifications/events_spec.rb, spec/models/notifications/deliver_direct_spec.rb, spec/requests/notifications_spec.rb, routines/backlog.json, routines/progress.md, routines/research.md
Notes: The preferred Product lane had no safe unreserved candidate: pickup-sports MVP was already open as PR #30 and contextual Messaging as PR #27, while product follow-ups depend on those unmerged trees. Used the authorized evidence-backed fallback and consumed 10/10 brief R-007. Notifications now handles Feedback's existing status-change event through an asynchronous direct-recipient path, updates the author's one existing per-submission notification, resurfaces it only when the status changes, and links back through a primitive internal path without referencing Feedback classes. The full bin/verify attempt reached 0 examples and 39 load errors because the managed environment denied PostgreSQL TCP access; Packwerk and RuboCop passed within that run. Independently passed Zeitwerk, Ruby syntax, Rails-aware ERB compilation, Tailwind, runtime wiring smoke, sibling-constant scan, diff whitespace, and exact remote-tree equality. Draft PR #31 carries the required verification disclosure and codex/codex-automation labels.
Learnings:
- Direct-recipient notifications can safely reuse the existing recipient/event/source uniqueness row: update the message and clear read_at only when the primitive event state changes, so job retries do not re-alert already-read residents.

## 2026-08-07 11:30 — F-021
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/26
Changed: app/views/layouts/application.html.erb, components/platform_core/app/public/platform_core/modules.rb, spec/requests/messaging_spec.rb, routines/backlog.json, routines/progress.md
Notes: Master green on arrival (195 examples). 1a: DanesIdeas Inbox empty. Phase 0 found
`backlog.json` was INVALID JSON (dangling `"pr":` at old line 227, duplicate `next_id`
keys, a malformed F-020 object with duplicate keys, and several IDs duplicated) — the same
corruption PR #25 flagged. Repaired it: rewrote as valid JSON via a Python reconstruction
(guaranteed-valid dump), deduplicated to 21 unique items sorted by score desc.
Nominal ready set was 5 (F-006/F-014/F-016/F-019/F-020), all below the 1.0 threshold, which
by the letter of the circuit breaker means stop — but F-016 is effort 4, which Phase 2 says
must be split or blocked, not left `ready`. Blocked F-016 (needs-human-scoping), dropping
ready to 4 and legitimately opening the 1b gate. In 1b, the strongest grounded candidate was
the unread-DM nav badge: the layout already renders a Notifications badge via
`Notifications::Inbox.unread_count_for`, `Messaging::Inbox.unread_count` already exists as a
public API, and messaging was mislabeled `nav: true` (a browse pill) unlike notifications
`nav: false`. Built it as F-021 (score 1.8): added a session-area Messages button+badge
mirroring Notifications and flipped messaging to `nav: false` so it's a personal inbox, not a
duplicated browse pill. Verified the design against a booted server (screenshot: left row no
longer duplicates Messages; session area shows `Messages [2]`). bin/verify green: 198
examples, 0 failures; packwerk + rubocop clean.
R-006 (grader 10/10) corroborates this feature but lives only on PR #25's unmerged branch, so
it was grounded in repo evidence, NOT consumed from research.md (its status line stays fresh).
Learnings:
- Promoted the personal-inbox-badge + engine-root_path-trailing-slash pattern to Codebase Patterns.
- backlog.json had drifted to INVALID JSON across concurrent merges; rebuilding it from a Python
  dict (not hand-editing) is the only safe way to guarantee a valid, de-duplicated result.
- Phase 2's effort<=3 ceiling is the release valve when the ready queue is full of unschedulable
  items: an effort-4 item sitting in `ready` should be blocked (needs-human-scoping), which can
  legitimately reopen the 1b gate rather than tripping the "nothing to do" circuit breaker on a
  false premise.
## 2026-08-07 10:27 — research
Outcome: produced 3 briefs
Briefs: R-005, R-006, R-007
Cut: 5 sub-findings dropped as second-order extensions rather than this run's core
claim — Discourse watch/track granular notification levels and per-item notification
filtering (Canny), a stale-PM reminder/nudge mechanism (low confidence, single niche
admin thread), a UserVoice contributor-notification claim (403'd on fetch, never
verified), and notifying feedback *supporters* in addition to the author (bigger lift,
not covered by the existing event payload — narrowed to author-only). 0 findings failed
verification outright; all 3 survivors passed the grader (R-006 10/10, R-007 10/10,
R-005 8/10 — grader caught that R-005's original acceptance sketch promised a
target_path deep link Notifications can't build under its Packwerk boundary (may depend
only on platform_core); fixed by having Communities carry `community_slug` as primitive
data in the event payload, then recorded — no regrade needed since the fix only
tightened a passing brief's acceptance criteria, it didn't change the score-relevant
claim).
Notes: Circuit breakers were both open (0 fresh briefs in research.md — R-001..R-004 all
show `consumed`; last skipped run was queue-full, not a zero-brief research run). Skipped
Phase 4's optional redraft cycle — all 3 seeded questions produced a surviving finding, no
coverage hole to fill. All 3 questions targeted the "notification loops that retain"
Standing Question directly, on 3 different modules (communities, messaging, feedback), after
grepping the repo and confirming Notifications' DeliverActivity only fans events out to a
publisher's *followers* (via `PlatformCore::Graph.follower_ids`) — it has no delivery path for
a single direct recipient, which is exactly what a reply notification, a status-change
notification, or (implicitly) a DM alert all need. R-005 and R-007 both require building that
new direct-recipient delivery path in Notifications; flagged this shared dependency in both
briefs so a coding agent doesn't try to bolt onto the existing follower-fanout `ACTIVITY` hash.
Process note (not this routine's fix — flagged for feature-loop, which owns the file):
`routines/backlog.json` is malformed (duplicate `next_id` keys, duplicate keys inside the
F-020 object, and F-004/F-009/F-012/F-013+F-017 each appear twice) — the research-grader agent
caught this incidentally while verifying repo tie-ins and it's worth a human or feature-loop
repair pass, since any run that JSON-parses the file will silently drop keys.

## 2026-08-06 23:22 — F-011
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/23
Changed: components/events/app/models/events/event.rb, components/events/app/controllers/events/events_controller.rb, components/events/config/routes.rb, components/events/app/views/events/events/show.html.erb, spec/models/events/event_spec.rb, spec/requests/events_spec.rb
Notes: Master green (168 examples). 1a: DanesIdeas Inbox empty. 1b gated (8 ready ≥5).
Picked F-011 (event calendar actions, R-003, score 1.2) — the top unclaimed ready item;
the higher scorers F-017 (2.55) and F-009 (2.0) already have open draft PRs (#19, #20).
Added #google_calendar_url + #to_ics (pure-Ruby RFC-5545, CRLF + TEXT escaping) +
#calendar_ends_at (2h fallback when ends_at blank) to Events::Event, a read-only
#calendar controller action sending the .ics, and Google/ICS buttons on the show page
(ticket button untouched). Full bin/verify green: 175 examples, packwerk + rubocop clean.
Booted the dev server and captured a real screenshot + a live .ics fetch (both verified).
Reconciled 4 ready items that already have open draft PRs to done so they aren't rebuilt:
F-009 (#20), F-010 (#21), F-015 (#22), F-017 (#19). Ready queue now F-006/F-014/F-016, all
below the 1.0 threshold.
Learnings:
- `git push` over Bash works in this environment now (earlier runs recorded it as blocked);
  promoted the correction to Codebase Patterns.
- Screenshots ARE capturable here: Postgres runs locally (trust auth), and Playwright is a
  GLOBAL node module — require('/opt/node22/lib/node_modules/playwright') from a .cjs and
  launch chromium with executablePath '/opt/pw-browsers/chromium' (ESM import ignores NODE_PATH).
- Rails `Hash#to_query` sorts keys and encodes space as `+`, `/` as `%2F` — assert the
  Google Calendar URL with those exact encodings, not raw chars.

<!--
Format, appended newest-last:

## 2026-08-01 14:03 — F-041
Outcome: shipped | failed | blocked | skipped
PR: <url or none>
Changed: path/one.rb, path/two.tsx
Notes: one or two lines on what actually happened
Learnings:
- <only if genuinely reusable>
-->

## 2026-08-05 — F-003
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/3
Changed: components/platform_core/app/public/platform_core/ui/form_field_component.rb, components/marketplace/app/views/marketplace/listings/_form.html.erb, components/communities/app/views/communities/communities/new.html.erb, app/views/design/show.html.erb, spec/components/platform_core/ui/form_field_component_spec.rb, spec/requests/marketplace_spec.rb
Notes: Default branch was green (the initial bin/verify failure was only the missing tailwind build artifact in a fresh clone, not a master defect). Added type: :select to FormFieldComponent so dropdowns compose the shared component and get inline validation errors; adopted it in the marketplace listing + new-community forms. Ingested no Dane ideas (Inbox empty). 1b gate was open (0 ready items) — proposed F-003..F-006.
Learnings:
- F-004 (vote current-state highlight) and F-005 (external links new tab) both touch files an open PR (F-001, #2) is editing — kept their confidence low and left them ready to sequence after #2 merges, rather than open conflicting PRs.
- FormFieldComponent select: pass collection/include_blank/selected; selected: nil lets Rails preselect the model value so edit forms keep working. Rails renders <select class=... name=...> (class before name) — order-independent regex needed in request specs.
## 2026-08-04 — F-002
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/1
Changed: components/restaurants/app/views/restaurants/leaderboard/index.html.erb, spec/requests/restaurants_spec.rb
Notes: Default branch was healthy — the initial `bin/verify` failure was purely
container setup (gem exe wrappers off PATH, Postgres down, tailwind.css unbuilt), not
code; fixed the env, then shipped the leaderboard empty state (the one index view still
missing its zero-case). DanesIdeas inbox was empty; 1b gate was open (0 ready), so seeded
the backlog with F-001 (feed composer, next up at 1.70), F-003 (vote-button a11y), and
F-004 (feed timeline N+1, below threshold at 0.975).
Learnings:
- Env-setup steps promoted to Codebase Patterns above.
## 2026-08-04 — F-001
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/2
Changed: components/platform_core/app/public/platform_core/ui/button_component.rb, components/communities/app/views/communities/posts/_vote.html.erb, app/views/design/show.html.erb, spec/components/platform_core/ui/button_component_spec.rb, spec/requests/communities_spec.rb
Notes: Empty backlog + empty DanesIdeas inbox, so ran 1b (gate open) and proposed 5 grounded items from an Explore sweep. Picked the highest scorer (1.8): icon-only vote buttons had no accessible name. Added aria_label: to the shared ButtonComponent, applied it to the vote partial, documented it in /design. Full suite 89 examples green, packwerk + rubocop clean.
Learnings:
- Verified-away slop: the explorer flagged communities community/post forms as "missing error state," but both use FormFieldComponent for every validated attribute, so errors already render inline. Cut, not queued — do not re-propose. Same for login/comment forms (flash.now via layout).
- Backlog now holds F-002..F-005 (leaderboard/admin empty states, feed compose dead-end, author N+1) as grounded ready items for future runs.

## 2026-08-07 — F-018
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/24
Changed: components/platform_core/app/public/platform_core/graph.rb, components/notifications/app/controllers/notifications/notifications_controller.rb, components/notifications/app/views/notifications/notifications/index.html.erb, spec/public/platform_core/graph_spec.rb, spec/requests/notifications_spec.rb, routines/backlog.json, routines/progress.md
Notes: Master was green (168 examples). DanesIdeas Inbox empty (nothing ingested in 1a). Phase 0 reconciliation: five ready items were already covered by open draft PRs — F-009 (#20), F-010 (#21), F-011 (#23), F-015 (#22), F-017 (#19, whose branch/title reuse the codex F-013 id but whose content is exactly F-017's feedback aria-pressed acceptance) — marked all done so they aren't rebuilt. That dropped ready to 3 (<5), opening the 1b gate. Explore sweep of the newer modules confirmed the a11y/empty-state/alt/label veins are drained there; the live vein is N+1 queries. Proposed 3 grounded N+1 items (F-018 notifications actors, F-019 feedback authors, F-020 messaging inbox), all rooted in the fact that modules resolve users only via PlatformCore::Graph which had no batch lookup. Built the top scorer F-018 (1.35): added additive PlatformCore::Graph.users(ids) (id=>user hash, avatars preloaded, blank ids skipped) to the sanctioned public API and consumed it in the notifications inbox controller/view, taking actor resolution from up-to-100 per-row queries to one batch. bin/verify green: 170 examples, 0 failures, packwerk + rubocop clean.
Learnings:
- Promoted the Graph.users batch + platform_core_users query-count assertion pattern to Codebase Patterns.
- Graph.users must `.with_attached_avatar` — AvatarComponent reads user.avatar.attached?/blob, so batching only the user rows would leave an avatar-blob N+1 behind.
- RuboCop Rails/CompactBlank: use `Array(ids).compact_blank.uniq`, not `.reject(&:blank?)`.

## 2026-08-05 10:24 — research
Outcome: produced 4 briefs
Briefs: R-001, R-002, R-003, R-004
Cut: 0 findings dropped outright; 1 finding narrowed (restaurant leaderboard "area/neighborhood" filter angle dropped from R-002 — its only supporting mentions traced back to an unfetchable 403'd aggregator, so it didn't survive verification; cuisine-only survived on Beli App Store review + UX case study + press coverage). 1 finding narrowed (R-004's "needs a new bumped_at column" branch dropped — verifier confirmed `created_at` is never mass-assigned elsewhere, so it doubles as the cooldown clock with zero schema change).
Notes: First research run — research.md had no prior briefs and no prior research run to check against, so both circuit breakers were open. 4 questions drafted, one per module (communities, restaurants, events, marketplace), each grounded in a DB column or engagement-loop gap that already exists in the repo but isn't surfaced in the UI. All 4 scouts produced usable findings on the first pass — no reruns needed. All 4 findings verified (2 clean VERIFIED, 2 NARROWED to a smaller, better-supported claim). Grader (fresh context, Opus) passed all 4: R-001 10/10, R-004 10/10, R-002 8/10 (−2 read-only filter doesn't tighten a do→see→react loop), R-003 8/10 (−2 solo utility, no event-bus publish, no one else sees it). No redraft cycle needed — the 4 questions landed on 4 distinct modules with no overlap or hole to fill.
Learnings:
- Generic "reddit"/"nextdoor" search terms reliably produced unfetchable complaint-board noise this run; direct competitor product docs/help pages (Discourse meta, Craigslist help, Kijiji community docs) and App Store reviews cited cleanly and held up on re-fetch. Weighting keyword sets toward the latter first is worth it.
- A good vein for no-migration findings: grep the target module's model for columns that already exist but are only ever displayed, never filtered/sorted/acted on (communities_comments.score, restaurants_restaurants.cuisine, marketplace_listings.expires_at/created_at all fit this shape).
- The grader's engagement-loop deduction (−2) lands hardest on read-only/solo-utility features (filters, calendar export) versus features that make an existing vote/action visibly affect ordering (comment top-sort, listing renew) — bias future question drafts toward the latter shape when a choice exists.

## 2026-08-05 11:04 — research
Outcome: skipped (queue full: 4 fresh briefs on current remote master)
Briefs: none
Cut: 1 graded profile candidate discarded at the queue circuit breaker
Notes: Shell DNS failure prevented refreshing the stale local origin/master before
research. The connected GitHub app revealed R-001 through R-004 already fresh on
current remote master at the publish gate, so no new brief was recorded.

## 2026-08-05 — master-red fix (test env queue adapter)
Outcome: shipped (Phase 0 defect fix; skipped Phases 1-2 per routine)
PR: https://github.com/danecjensen/citysocial/pull/11
Changed: config/environments/test.rb, spec/config/active_job_adapter_spec.rb
Notes: Default branch bin/verify was genuinely RED — 6 restaurants specs failed with
RedisClient::CannotConnectError. Root cause: PR #6 added Active Storage photos, whose
AnalyzeJob enqueues via the globally-configured `:sidekiq` adapter
(config/application.rb:15); config/environments/test.rb never overrode it, so any
attachment in a spec tried to reach Redis. Fix: set the test env's
`config.active_job.queue_adapter = :test` (in-memory), the Rails-idiomatic choice — no
new dependency, no schema, no secrets. EventBus subscribers are inline by default
(async:true ones use ActiveJob), so this changes no passing behavior. Added a small
config guard spec so a revert fails loudly with a clear reason instead of a Redis error.
Full suite now 103 examples, 0 failures; packwerk + rubocop clean. Did NOT start Redis
locally (would only paper over the defect for one environment). Backlog untouched — this
was a Phase 0 fix, not a scheduled feature.
Learnings:
- Promoted to Codebase Patterns: tests must not depend on Redis; test env uses the
  ActiveJob `:test` adapter.
## 2026-08-06 — F-012
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/14
Changed: components/marketplace/app/models/marketplace/listing.rb, components/marketplace/app/controllers/marketplace/listings_controller.rb, components/marketplace/config/routes.rb, components/marketplace/app/views/marketplace/listings/show.html.erb, spec/models/marketplace/listing_spec.rb, spec/requests/marketplace_spec.rb, routines/backlog.json, routines/research.md, routines/progress.md
Notes: Master was fully green (rspec 131/0, packwerk + rubocop clean). No unprocessed
DanesIdeas (Inbox empty). Consumed research brief R-004 (grader 10/10) as F-012:
owner-only marketplace listing renewal. renew! resets created_at (doubles as the 48h
cooldown clock — no migration) and pushes expires_at 30 days out; Renew button shows only
when renewable?. Full suite 136 examples, 0 failures. Chose R-004 because it is the
top-graded fresh brief in a module with ZERO file overlap with the two open draft PRs
(#12 notifications, #13 vote-state), unlike the existing ready items F-005/F-006 which
both collide with #13's ButtonComponent / communities-view edits.
Learnings:
- Two automation tracks are diverging on master: a codex track opened PR #12 which BUILT
  the notifications module (F-008) and QUEUED F-009-F-012 (from R-001..R-004, status ready)
  but implemented none of the four and never touched research.md. To avoid ID collisions,
  reused codex's assigned id F-012 for R-004 and bumped next_id to 13. Expect a
  human-resolved backlog.json merge conflict if #12 lands.
- Reconciled F-004: an earlier session already opened draft PR #13 for it, but master's
  backlog still showed it ready. Marked it done so it isn't re-picked. Check open PRs
  against ready-item state every run — the fresh clone lags in-flight PR branches.

## 2026-08-05 12:11 — F-007
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/10
Changed: components/platform_core/app/models/platform_core/user.rb, components/platform_core/app/controllers/platform_core/profiles_controller.rb, components/platform_core/app/public/platform_core/graph.rb, components/platform_core/app/public/platform_core/ui/avatar_component.rb, components/platform_core/app/views/platform_core/profiles/, components/platform_core/db/migrate/20260805114500_add_public_profile_to_platform_core_users.rb, app/views/layouts/application.html.erb, components/feed/app/views/feed/posts/index.html.erb, components/communities/app/views/communities/, components/marketplace/app/views/marketplace/listings/show.html.erb, spec/, routines/backlog.json, docs/roadmap.md
Notes: Capability lane. Shipped the human-priority public resident profile MVP with safe optional fields, validated avatar, discoverable author links, a PII-safe Graph snapshot, and platform_core.profile_updated. Draft PR opened with verification incomplete: Packwerk, RuboCop, Zeitwerk, routes, Rails ERB compilation, Ruby syntax, Tailwind, and diff checks passed; PostgreSQL-backed migration/spec execution was blocked by managed TCP denial before examples loaded.
Learnings:
- Resolve Ruby through the repository's active rbenv shims and .ruby-version; the old hardcoded /opt/rbenv path can silently fall back to macOS Ruby.

## 2026-08-05 17:16 — F-008
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/12
Changed: components/notifications/, app/views/layouts/application.html.erb, components/platform_core/app/public/platform_core/modules.rb, config/routes.rb, db/schema.rb, spec/, routines/backlog.json, routines/research.md, docs/roadmap.md, docs/lessons.md
Notes: Capability lane. Generated the Notifications engine and shipped a durable follower activity inbox consuming feed.post_created and communities.post_created asynchronously through the event bus. Followers get idempotent, owner-only notifications with unread shell count, empty state, read-through, and mark-all-read; no sibling model references or PII are stored. Draft PR opened with verification incomplete: Packwerk, RuboCop, Zeitwerk, Rails boot/routes/event wiring, ERB compilation, Ruby syntax, Tailwind, factory load, JSON, and diff checks passed; PostgreSQL denial blocked migration execution, screenshots, and all RSpec examples before they ran. Consumed R-001 through R-004 as F-009 through F-012 for future module-feature runs.
Learnings:
- The app_module generator currently inserts a new path gem out of alphabetical order and emits a mutable VERSION constant; correct both before RuboCop.
## 2026-08-05 23:25 — F-004
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/13
Changed: components/platform_core/app/public/platform_core/ui/button_component.rb, components/communities/app/views/communities/posts/_vote.html.erb, components/communities/app/views/communities/communities/show.html.erb, components/communities/app/views/communities/posts/show.html.erb, app/views/design/show.html.erb, spec/components/platform_core/ui/button_component_spec.rb, spec/requests/communities_spec.rb
Notes: Master was green here (131 examples) — the initial container churn was only env setup. F-001 (PR #2) merged, so F-004's ButtonComponent-conflict hold lifted and it rescored to the top (1.7). Added an optional `pressed:` to ButtonComponent (emits aria-pressed; omitted = attribute absent) and drove the highlight from the `_vote` partial: up-active = :primary, down-active = :danger, else :ghost, wired through my_vote on all three surfaces (post list, show, comments). Full suite green: 137 examples, packwerk + rubocop clean.
1a: DanesIdeas Inbox empty — nothing ingested. 1b (gate open, 3 ready<5): the easy grounded veins are drained (no TODO/FIXME, every collection view guards its zero-case, all images have alt text, events pagination guarded). Proposed 2 genuinely-grounded items rather than pad to 3 with speculation: F-013 (feedback Support toggle needs aria-pressed, enabled by this PR — score 2.55, next-run top pick) and F-014 (the per-row vote_value_for N+1 this PR introduces — score 0.75, honest but below threshold). Did NOT re-consume research briefs R-001..R-004: open PR #12 (codex F-008 notifications) already consumed them into F-009..F-012 on its branch, so I reserved the F-008..F-012 id range (next_id jumped to 15) to avoid id collisions when #12 merges.
Learnings:
- ButtonComponent `pressed:` toggle state: pass true/false to emit aria-pressed; leave nil for non-toggle buttons so the attribute is omitted. Any button whose meaning toggles (vote, feedback Support) should set it.
- In request specs, `Capybara.string(response.body)` + have_css lets you assert several attributes on the SAME element (e.g. button[aria-label='Upvote'][aria-pressed='true'].bg-brand-600) — more robust than multiple `include` checks that don't prove co-location.
- Ruby -e JSON.parse chokes on the em-dashes in backlog.json under US-ASCII; read with encoding: "UTF-8" when validating.

## 2026-08-06 11:12 — F-009
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/20
Changed: components/communities/app/models/communities/comment.rb, components/communities/app/controllers/communities/posts_controller.rb, components/communities/app/views/communities/posts/show.html.erb, spec/models/communities/comment_spec.rb, spec/requests/communities_spec.rb, routines/backlog.json, routines/progress.md, docs/lessons.md
Notes: The preferred Capability lane had no safe unreserved candidate: profiles and
notifications are shipped, while messaging is already open in PR #15. Used the authorized
smaller-feature fallback and implemented F-009 from consumed research brief R-001. Residents
can keep the existing chronological conversation order or switch to Top, ordered by score
then recency; sorting is read-only and covered by model/request specs. Repaired the malformed
backlog JSON left by the concurrent F-008/F-012 merges, reconciled open F-005/F-013 work, and
reserved messaging follow-up IDs F-015/F-016. DanesIdeas Inbox was empty; research status was
already consumed and unchanged. Verification incomplete: Packwerk, RuboCop, Zeitwerk,
Rails-aware ERB compilation, Ruby syntax, Tailwind, backlog integrity, diff checks, and
remote-tree equality passed; PostgreSQL TCP denial blocked all RSpec examples and screenshots.
PR #20 raises the open queue from five to six, so the queue circuit breaker should stop the
next run until an open PR lands or closes.
## 2026-08-06 — F-013
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/19
Changed: components/feedback/app/views/feedback/submissions/_submission.html.erb, components/feedback/app/views/feedback/submissions/show.html.erb, spec/requests/feedback_spec.rb
Notes: Master green on arrival (137 examples) — the F-004/PR #13 merge landed ButtonComponent#pressed:, lifting F-013's hold, so it was the top ready item (2.55). Wired `pressed: supported` on the list partial and `pressed: @supported` on the show page; the existing variant/label swap and supports_count were left untouched. New request spec asserts aria-pressed='true' on a supported item (list + show) and 'false' on an unsupported one via Capybara.string + have_css. Full suite green: 138 examples, packwerk + rubocop clean. No /design change — `pressed:` was already documented by F-004.
1a: DanesIdeas Inbox empty — nothing ingested. 1b (gate open, 4 ready<5): added 0 items. The easy grounded veins stay drained (no TODO/FIXME anywhere; collection views guard their zero-case), and the only outward-looking source — research briefs R-001..R-004 — are still `fresh` on master but already in flight on open PRs #12/#14/#16 under the codex-track F-009..F-012 ids the prior run reserved (next_id=15). Re-proposing them would be duplicate churn, so I left the backlog as-is rather than pad.
Learnings:
- (none new — the ButtonComponent `pressed:` toggle pattern is already in Codebase Patterns; F-013 was its second, clean application. Feedback Support show-page button has no aria_label because its text content ("Support this"/"Remove support") is its accessible name — only icon-only toggles need both aria_label and pressed.)
## 2026-08-06 05:09 — F-005
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/16
Changed: components/platform_core/app/public/platform_core/ui/button_component.rb, components/events/app/views/events/events/show.html.erb, app/views/design/show.html.erb, spec/components/platform_core/ui/button_component_spec.rb, spec/requests/events_spec.rb, routines/backlog.json
Notes: Capability was the preferred lane, but profiles are shipped, notifications and messaging are already represented by open draft PRs, and research briefs R-001 through R-004 are reserved by F-009 through F-012. Used the authorized smaller-feature fallback and shipped the highest-scoring unclaimed item: event ticket links now preserve CitySocial in the original tab while opening with noopener/noreferrer. DanesIdeas Inbox was empty; research.md was unchanged. Verification incomplete only because the managed environment denied PostgreSQL before examples: Packwerk, RuboCop, Zeitwerk, Ruby/ERB checks, Tailwind, backlog integrity, and diff checks passed.
## 2026-08-05 23:33 — F-013
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/15
Changed: components/messaging/, components/platform_core/app/public/platform_core/graph.rb, components/platform_core/app/public/platform_core/modules.rb, components/platform_core/app/views/platform_core/profiles/show.html.erb, config/routes.rb, db/schema.rb, spec/, routines/backlog.json, docs/roadmap.md
Notes: Product fallback lane. The preferred late-night Capability lane had no unreserved evidence-backed candidate: the human-priority profile capability is shipped, notifications F-008 is already represented by open PR #12, and the remaining research queue contains module features. The third consecutive Codex implementation therefore satisfied the product-cadence requirement with the roadmap-backed Messaging MVP: generated engine, canonical one-to-one threads, private replies, unread/read state, profile entry point, owner scoping, a PII-safe handle lookup, and a content-free messaging.message_created event. Draft PR opened with verification incomplete: Packwerk, RuboCop, Zeitwerk, Rails/route smoke checks, ERB/Ruby syntax, Tailwind, backlog integrity, and diff checks passed; PostgreSQL denial blocked the full and focused specs before examples.

## 2026-08-06 17:30 — F-015
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/22
Changed: components/messaging/app/controllers/messaging/conversations_controller.rb, components/messaging/app/models/messaging/conversation.rb, components/messaging/app/models/messaging/message.rb, components/messaging/app/views/messaging/conversations/index.html.erb, components/messaging/config/routes.rb, components/messaging/db/migrate/20260806180700_add_archiving_to_messaging_conversations.rb, components/platform_core/app/public/platform_core/graph.rb, db/schema.rb, docs/roadmap.md, spec/models/messaging/conversation_spec.rb, spec/public/platform_core/graph_spec.rb, spec/requests/messaging_spec.rb, routines/backlog.json, routines/progress.md
Notes: Product lane. Shipped Messaging milestone 2: participant-specific archive/restore, active and archived inbox search through a PII-safe public-profile ID lookup, owner-scoped actions, direct access to archived history, and automatic reactivation for both participants when either replies. The explicit profile priority is already shipped; DanesIdeas Inbox and research state had nothing new to ingest. Verification incomplete only because PostgreSQL was denied before examples (37 load errors, 0 examples); Packwerk, RuboCop, Zeitwerk, route and Rails-aware ERB checks, Ruby syntax, Tailwind, backlog integrity, remote-tree equality, and diff checks passed.
## 2026-08-06 17:20 — F-010
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/21
Changed: components/restaurants/app/models/restaurants/restaurant.rb, components/restaurants/app/controllers/restaurants/leaderboard_controller.rb, components/restaurants/app/views/restaurants/leaderboard/index.html.erb, spec/models/restaurants/restaurant_spec.rb, spec/requests/restaurants_spec.rb, routines/backlog.json, routines/progress.md
Notes: Master was fully GREEN this run (bin/verify 168/0, packwerk + rubocop clean) — no Phase 0 fix. DanesIdeas Inbox empty (nothing ingested). Reconciled the fresh clone against open PRs: F-005 already done on master (merged #16); marked F-009 done (open codex #20) and F-017 done (open claude #19) so neither is rebuilt — that left exactly 5 ready, so the 1b gate stayed closed. Phase 2 tie at 1.2 between F-010 and F-011 (both effort 2); picked F-010 as the smaller/lower-risk change (query param + scope + one select, no new route/action). Consumed R-002 (already status consumed): added by_cuisine scope + cuisines class method, a presence_in-sanitized ?cuisine= filter, and a shared FormFieldComponent :select GET form above the leaderboard. Full suite 175/0; packwerk + rubocop clean. Captured before/after screenshots against a real booted server.
Learnings:
- Screenshots ARE achievable in this managed env (correcting several prior runs that claimed PostgreSQL denial made them impossible): pg_ctlcluster starts, RAILS_ENV=development bin/rails db:prepare loads the schema (only the photo-attaching seed fails on Redis — seed minimal no-photo data via `bin/rails runner`), boot `bin/rails s`, then drive Playwright from the global install at /opt/node22/lib/node_modules with chromium at /opt/pw-browsers/chromium-1194/chrome-linux/chrome and --no-sandbox.
- A GET filter form can reuse FormFieldComponent :select with `form_with url:, method: :get` (no model): f.object is nil, so the component's inline-error branch is a safe no-op. Sanitize the incoming value with `params[:x].presence_in(allowed_values)` so an unknown/hand-crafted param falls back to the unfiltered view instead of a misleading empty state.

## 2026-08-07 09:32 — research
Outcome: produced 2 briefs (1 module-product, 1 app-wide-capability)
Briefs: R-008, R-009
Cut: 1 capability finding — a public resident directory had contextual discovery
demand but no evidence supporting citywide enumeration without an explicit search
visibility control; that control requires an out-of-scope migration.
Notes: Researched pickup-sports coordination, public resident discovery, and reusable
sharing with independent scouts, verifiers, and grader. R-008 preserves the full
pickup-sports product thesis while limiting milestone 1 to its roster workflow and
notification-ready events; R-009 makes Events the first consumer of a platform-owned
share/copy primitive. Deep product comparison stayed with Meetup and Nextdoor. Open
research PR #25 already reserves R-005 through R-007, so this run started at R-008;
if both PRs land, the regular fresh queue reaches its cap of four while R-008 remains
separately `product-fresh`. Backlog JSON is still malformed and was not edited.

## 2026-08-07 09:23 — F-016
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/27
Changed: components/messaging/app/controllers/messaging/conversations_controller.rb, components/messaging/app/models/messaging/conversation.rb, components/messaging/app/models/messaging/conversation_start.rb, components/messaging/app/views/messaging/conversations/new.html.erb, components/messaging/app/views/messaging/conversations/show.html.erb, components/messaging/db/migrate/20260807091300_add_context_to_messaging_conversations.rb, components/marketplace/app/views/marketplace/listings/show.html.erb, components/communities/app/views/communities/posts/show.html.erb, db/schema.rb, spec/models/messaging/conversation_spec.rb, spec/requests/messaging_context_spec.rb, docs/roadmap.md, docs/lessons.md, routines/backlog.json, routines/progress.md
Notes: Product lane. Shipped Messaging milestone 3: a resident can open a private compose flow from a Marketplace listing or Community post, retain a short public context label, and return from the thread through a validated internal backlink. Messaging stores no sibling IDs and reads no sibling models. The two-open-PR queue was below the six-PR breaker; PR #26 reserved F-021, so next_id advanced to 22. Repaired the pre-existing malformed backlog merge (duplicate next_id keys/items and corrupt F-006/F-020 tails) while preserving the 20 unique items. Dane's Inbox was empty; default-branch research R-001–R-004 was already consumed, while research-only PR #25 remained reserved and untouched. Verification incomplete only because PostgreSQL TCP access was denied before examples (38 load errors, 0 examples); Packwerk, RuboCop, Zeitwerk, routes, Rails-aware ERB compilation, Ruby syntax, Tailwind, backlog integrity, sibling-constant scan, and diff checks passed.
Learnings:
- Internal-only stored links must reject backslashes and control characters as well as protocol-relative paths; browsers may normalize a backslash into a host-changing URL.

## 2026-08-07 11:59 — F-022
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/29
Changed: app/javascript/controllers/share_controller.js, components/platform_core/app/public/platform_core/ui/share_component.rb, components/platform_core/app/public/platform_core/ui/button_component.rb, components/events/app/views/events/events/show.html.erb, app/views/design/show.html.erb, spec/components/platform_core/ui/share_component_spec.rb, spec/components/platform_core/ui/button_component_spec.rb, spec/requests/events_spec.rb, docs/roadmap.md, routines/backlog.json, routines/progress.md
Notes: Capability lane. Shipped a reusable progressive-enhancement share primitive with a permanent canonical copy fallback, conditional browser-native sharing, accessible outcome status, and Events as the first public consumer. The engagement loop is discover an Austin event -> share its CitySocial page into an existing chat -> friends open it and coordinate. R-009 remains on research-only PR #28, so research.md was not edited; DanesIdeas Inbox was empty. Repaired the malformed default backlog using the canonical F-016 reconciliation and reserved F-021 from open PR #26. Verification incomplete: Packwerk, RuboCop, Zeitwerk, Rails rendering/ERB, JavaScript syntax and behavior smokes, Ruby syntax, Tailwind, JSON, boundary, and diff checks passed; managed PostgreSQL denial blocked all 39 RSpec files before examples, and screenshot tooling was unavailable because DNS/package and local-file browser policies both blocked capture.

## 2026-08-07 17:18 — F-023
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/30
Changed: components/pickup_sports/, components/platform_core/app/public/platform_core/modules.rb, config/routes.rb, Gemfile, Gemfile.lock, db/schema.rb, spec/factories/pickup_sports.rb, spec/models/pickup_sports/game_spec.rb, spec/public/pickup_sports/upcoming_games_spec.rb, spec/requests/pickup_sports_spec.rb, routines/backlog.json, routines/research.md, docs/roadmap.md
Notes: Product lane. Consumed product-fresh R-008 and generated the PickupSports engine for Austin residents who need a reliable spot before traveling to a casual game. Milestone 1 ships host-owned future games, sport/date/neighborhood discovery, public rosters, clear capacity and waitlist states, row-locked duplicate-safe joins, FIFO promotion on leave, cancellation clarity, primitive notification-ready events, and an UpcomingGames public API. Reconciled the malformed backlog from canonical reviewed state, reserved open F-021/PR #26, and recorded follow-up attendance, recurring-game, and Notifications milestones in the roadmap. Verification incomplete only because PostgreSQL TCP was denied before examples (full: 38 load errors/0 examples; focused: 3 load errors/0 examples). Packwerk, RuboCop, Zeitwerk, Ruby/ERB syntax, routes, migration-path wiring, Tailwind, backlog integrity, boundary scan, diff checks, and local/remote tree equality passed. A real screenshot could not be captured without the database; the Playwright CLI wrapper also could not resolve in the network-restricted host.

## 2026-08-11 11:38 — F-036
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/45
Changed: components/restaurants/app/models/restaurants/vote.rb, components/restaurants/app/controllers/restaurants/leaderboard_controller.rb, components/restaurants/app/views/restaurants/leaderboard/index.html.erb, spec/models/restaurants/vote_spec.rb, spec/requests/restaurants_spec.rb, routines/backlog.json, routines/progress.md
North Star: Strengthens the do -> others-see loop by making community restaurant picks visible as social proof that invites more head-to-head voting.
Notes: Master GREEN on arrival (220 examples). 1a: DanesIdeas Inbox empty. No fresh unconsumed research briefs (R-005 -> open PR #33, R-006/R-008 already shipped via merged PRs #26/#30, status lines stale on master). 1b gate open (4 ready < 5, all below 1.0). Chose the strongest grounded, isolated, engagement-loop candidate from an Explore sweep of the four modules with NO open PR (restaurants/events/messaging/feedback): restaurant votes were persisted and even published as restaurants.matchup_decided but rendered in no view. Added Vote.recent (created_at-indexed), a batched recent-picks resolver in LeaderboardController (one query for all names, orphaned decisions skipped), and a Recent picks section on the leaderboard composing CardComponent + EmptyState. bin/verify green: 225 examples, 0 failures; packwerk + rubocop clean. Captured a real screenshot (booted dev server, login -> leaderboard, seeded 5 restaurants + 4 votes) showing the feed newest-first below the table. Allocated F-036 (not F-025) because F-025..F-035 are reserved by the concurrent open-PR queue (codex + claude tracks); set next_id=37.
Learnings:
- CRITICAL git gotcha: this fresh clone booted on a DETACHED HEAD that was AHEAD of the local `master` ref (b575592 vs stale 7423bdb — several merged PRs, incl. F-010, missing from local master). `git checkout -B <branch> master` silently based the branch on the stale ref and reverted files. Always `git fetch origin master` and branch off `origin/master`, never the local `master` ref. Verified via reflog + `git merge-base --is-ancestor`.
- ActiveSupport::Notifications query-count helper must take an explicit `&block` and pass it to `.subscribed(callback, "sql.active_record", &block)` — the `{ yield }` form trips RuboCop Style/ExplicitBlockArgument.

## 2026-12-27 13:11 — F-040
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/61
Changed: components/platform_core/app/public/platform_core/home_panels.rb, components/news/app/public/news/home_strip_component.rb, components/news/lib/news/engine.rb, components/feed/app/views/feed/posts/index.html.erb, spec/public/platform_core/home_panels_spec.rb, spec/requests/news_home_strip_spec.rb, LOOP.md, docs/roadmap.md, components/{feed,news}/CLAUDE.md, routines/backlog.json
North Star: Puts what the city is deciding on the first screen residents see, the core of the newspaper focus.
Notes: Master green on arrival (401 examples), 409 after. DanesIdeas Inbox empty. 1b gate open: queued F-039, F-040, F-041 and F-042 from LOOP.md's newsroom backlog. F-039 (daily news:sync) is blocked needs-human-approval: it needs a new gem or Heroku Scheduler, and nothing in the repo runs the sync today. Marked F-014, F-019 and F-020 done (shipped in #59). F-025 to F-038 are reserved by earlier PRs, so ids started at F-039.
Learnings:
- To put a module's content on the home feed, register a component with PlatformCore::HomePanels from its engine; feed must not name it.
- `bin/rails news:sync` reaches the live city sources from this container, so real stories are available for screenshots.

## 2026-12-28 13:08 — F-041
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/62
Changed: components/news/app/models/news/{topic_section,story}.rb, components/news/app/controllers/news/topic_sections_controller.rb, components/news/app/views/news/{topic_sections,stories}, components/news/config/routes.rb, spec/requests/news_topic_sections_spec.rb, LOOP.md, docs/roadmap.md, components/news/{CLAUDE,README}.md, routines/backlog.json
North Star: Lets residents go straight to the city decisions they care about, a step toward make-your-own-paper.
Notes: Master green on arrival (401 examples), 407 after. DanesIdeas Inbox empty. F-039 to F-042 were queued in open PR #61, so this run took F-041 from there; F-039 (daily sync) is still blocked on Dane. 1b skipped: LOOP.md's newsroom backlog already supplied the next item.
Learnings:
- Postgres works without editing pg_hba.conf: set a password for the postgres role over the local socket and export DATABASE_PASSWORD, as CI does.
- The council data is thinly tagged (about 8 of the newest 50 items), so anything built on topics needs a good empty state.

## 2026-12-29 13:08 — F-043
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/63
Changed: components/news/app/models/news/{agenda_item,story}.rb, components/news/app/models/news/sources/council_meetings.rb, components/news/app/public/news/sync.rb, components/news/app/controllers/news/stories_controller.rb, components/news/app/views/news/stories, spec/{fixtures,models,requests}, LOOP.md, docs/roadmap.md, components/news/{CLAUDE,README}.md, routines/backlog.json
North Star: Shows residents what the city is deciding while they can still speak up, the core of the newspaper focus.
Notes: Master green on arrival (401 examples). DanesIdeas Inbox empty. F-039 (daily sync) is still blocked on Dane; F-040 and F-041 are in open PRs #61 and #62. Took the next unticked newsroom item. This makes 6 open claude/* PRs, so the next run stops at the circuit breaker until some are merged or closed.
Learnings:
- The City Clerk's /council/meetings page links each meeting as /council/YYYY/YYYYMMDD-<type> (reg, wrk, spec); every agenda item has a #NNN anchor and dated backup documents.
## 2026-12-27 13:11 — F-040
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/61
Changed: components/platform_core/app/public/platform_core/home_panels.rb, components/news/app/public/news/home_strip_component.rb, components/news/lib/news/engine.rb, components/feed/app/views/feed/posts/index.html.erb, spec/public/platform_core/home_panels_spec.rb, spec/requests/news_home_strip_spec.rb, LOOP.md, docs/roadmap.md, components/{feed,news}/CLAUDE.md, routines/backlog.json
North Star: Puts what the city is deciding on the first screen residents see, the core of the newspaper focus.
Notes: Master green on arrival (401 examples), 409 after. DanesIdeas Inbox empty. 1b gate open: queued F-039, F-040, F-041 and F-042 from LOOP.md's newsroom backlog. F-039 (daily news:sync) is blocked needs-human-approval: it needs a new gem or Heroku Scheduler, and nothing in the repo runs the sync today. Marked F-014, F-019 and F-020 done (shipped in #59). F-025 to F-038 are reserved by earlier PRs, so ids started at F-039.
Learnings:
- To put a module's content on the home feed, register a component with PlatformCore::HomePanels from its engine; feed must not name it.
- `bin/rails news:sync` reaches the live city sources from this container, so real stories are available for screenshots.

## 2026-12-28 13:08 — F-041
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/62
Changed: components/news/app/models/news/{topic_section,story}.rb, components/news/app/controllers/news/topic_sections_controller.rb, components/news/app/views/news/{topic_sections,stories}, components/news/config/routes.rb, spec/requests/news_topic_sections_spec.rb, LOOP.md, docs/roadmap.md, components/news/{CLAUDE,README}.md, routines/backlog.json
North Star: Lets residents go straight to the city decisions they care about, a step toward make-your-own-paper.
Notes: Master green on arrival (401 examples), 407 after. DanesIdeas Inbox empty. F-039 to F-042 were queued in open PR #61, so this run took F-041 from there; F-039 (daily sync) is still blocked on Dane. 1b skipped: LOOP.md's newsroom backlog already supplied the next item.
Learnings:
- Postgres works without editing pg_hba.conf: set a password for the postgres role over the local socket and export DATABASE_PASSWORD, as CI does.
- The council data is thinly tagged (about 8 of the newest 50 items), so anything built on topics needs a good empty state.

## 2026-12-30 13:09 — F-042
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/65
Changed: components/news/app/models/news/{week,story}.rb, components/news/app/controllers/news/weeks_controller.rb, components/news/app/views/news/{weeks,stories}, components/news/config/routes.rb, spec/requests/news_weeks_spec.rb, LOOP.md, docs/roadmap.md, components/news/{CLAUDE,README}.md, routines/backlog.json
North Star: Helps residents catch up on city decisions quickly without following the site daily.
Notes: Master green on arrival (421 examples), 430 after. DanesIdeas Inbox empty. Took F-042 from the queue in open PRs #61/#64; F-039 (daily sync) is still blocked on Dane, and follows and "make your own paper" need a migration. Open PR #64 lands six older PRs but its CI fails on 4 specs of its own; left alone.
Learnings:
- Council follow-ups nearly always name a lead department but rarely a topic tag, so group by department.

## 2026-12-31 13:08 — F-044
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/66
Changed: components/platform_core/app/public/platform_core/conversations.rb, components/feed/app/{components,controllers,services}/feed/conversation*, components/feed/{config/routes,lib/feed/engine,lib/feed/events}.rb, components/feed/app/services/feed/{create_comment,react_to_post}.rb, components/news/app/models/news/story.rb, components/news/app/views/news/stories/show.html.erb, specs, LOOP.md, docs/roadmap.md, components/{feed,news}/CLAUDE.md, routines/backlog.json
North Star: Turns the paper into a conversation between neighbors, the social half of a city newspaper.
Notes: Master green on arrival (458 examples), 472 after. DanesIdeas Inbox empty. F-042 is in open PR #65. 1b gate open: queued F-045 to F-048 from LOOP.md; F-047 (follows) and F-048 (make your own paper) are blocked needs-human-approval because each needs a migration, and F-039 (daily sync) is still blocked on Dane.
Learnings:
- To let residents respond to a module's page, render PlatformCore::Conversations.component(subject, current_user); feed supplies comments and reactions.
- Do not project synced content into the feed in bulk: the home feed shows 50 posts and a first sync creates about 60 stories.

## 2027-01-01 13:08 — F-049
Outcome: shipped
PR: https://github.com/danecjensen/citysocial/pull/68
Changed: components/news/app/models/news/{zoning_code,story}.rb, components/news/app/models/news/sources/zoning_cases.rb, components/news/app/public/news/{sync,front_page}.rb, components/news/app/controllers/news/{zoning_cases,stories}_controller.rb, components/news/app/views/news, components/news/config/routes.rb, specs, LOOP.md, docs/roadmap.md, components/news/{CLAUDE,README}.md, routines/backlog.json
North Star: Shows residents what may be built near them while the request is still open, core city-decision news they can narrow to their own district.
Notes: Master green on arrival (458 examples), 483 after. DanesIdeas Inbox empty. F-042, F-044 and CapMetro alerts are in open PRs #65, #66 and #67. Daily sync (F-039) needs Dane; topic follows and make-your-own-paper need migrations. Picked zoning cases over library events because the data is updated daily, licensed Public Domain, and on data.austintexas.gov, which production can reach; the library's listing on that portal dates from 2016.
Learnings:
- Open data sets can carry names and phone numbers next to the public facts. Ask for named columns with $select, and add a spec that the contact columns are never requested.
- data.austintexas.gov sometimes answers 503 "Service unavailable"; retry before concluding a dataset is broken.
