# LOOP.md — the recurring job for this repo

This is the one file a scheduled agent run needs to read first. It says what
the job is, where the rules live, and what "better" means right now.

## The job, in one sentence

Each run makes **one meaningful, tested improvement that moves atxatx.com
toward a make-your-own Austin newspaper**, and opens it as a pull request.
One item per run. Never more.

## Where the rules live

1. `CLAUDE.md` — the module contract, design system, and verification rules.
   Read it before writing code.
2. `northstar.md` — the durable product direction. Read the *Current focus*
   section: it names the newspaper as the priority.
3. `.claude/routines/feature-loop.md` — the full run procedure (orient,
   circuit breakers, backlog, build, verify, record). Follow it exactly, with
   the newspaper priority below.
4. `routines/backlog.json` and `routines/progress.md` — the loop's memory.
5. `DanesIdeas.md` — Dane's idea inbox. A new idea there always outranks the
   newsroom backlog below.

## What "done" means for a run

- `bin/verify` exits 0 locally (RSpec, Packwerk and RuboCop). Run
  `bin/rails tailwindcss:build` once first: a fresh clone has no stylesheet and
  every request spec fails without it. CI runs the same script on the PR.
- The PR description says what a resident sees before and after, which
  backlog item it closes, and how it was tested.
- `routines/backlog.json` and `routines/progress.md` record the run.
- The PR is left for Dane to review. A run never merges to `master` itself
  unless Dane has said, in writing in this repo, that a class of change may
  merge on green CI.

## Newsroom priority

When the feature loop picks its next item (Phase 2), prefer the top unchecked
item in the newsroom backlog below over other `ready` items of similar score.
When a run starts one, copy it into `routines/backlog.json` with
`product_family: "news"` and `origin: "danes-ideas"`, then tick it here in the
same PR.

Dane's words for the goal (Dec 25, 2026): *"The big idea with it is it needs to
be like a local, make your own Austin newspaper about things that are
happening in Austin and like city council type stuff."*

### Newsroom backlog (prioritized)

Items marked *(needs news module)* depend on the `news` module landing first.

- [x] Ingest City of Austin council follow-ups and city news releases into a
      `news` module with a `/news` front page *(the first newsroom PR)*
- [ ] Schedule the news sync daily (Sidekiq-cron or Heroku Scheduler running
      `bin/rails news:sync`) and report counts in the run log *(needs news module)*
- [x] Put the latest three stories at the top of the home feed as a "Today in
      Austin" strip, via the news module's public API *(needs news module)*
- [x] Topic sections from council tags (Housing, Transportation, Parks,
      Public Safety) with their own pages *(needs news module)*
- [x] Council meeting pages: one story per upcoming regular meeting, built from
      the city's posted agenda, listing the items residents will care about
      *(needs news module)*
- [ ] Let residents follow a topic or a council member and get a notification
      when a new story matches *(needs news module)*
- [x] "Make your own paper": a resident picks topics and districts and gets a
      personal front page *(needs news module)* *(picks are topics and Council
      members, saved in the browser; districts and account-saved picks remain)*
- [ ] Comments and reactions on stories, by projecting stories into the feed
      the way other modules do *(needs news module)*
- [ ] A weekly "This week at City Hall" digest page generated from the
      week's stories *(needs news module)*
- [ ] Add more public sources one at a time (Austin Public Library events,
      CapMetro service alerts, permits and zoning cases), each with its own
      fetcher, fixture-based tests, and a note on the source's terms

## Hard rules for news sources

- Public data only, from official or openly licensed sources. Respect each
  source's terms and robots rules; identify the client honestly in the
  User-Agent without personal details.
- Store a headline, a short summary, the source name and the source link.
  Never copy whole articles. Link out for the full text.
- Every fetcher is tested against a saved fixture, never the live network.
- A source failing must never break the site or the rest of the sync.

## Current platform limits worth knowing

- `feature-loop.md` puts schema migrations and new modules out of scope for
  unattended runs. Most newsroom items above avoid migrations; any that needs
  one is marked `blocked: needs-human-approval` in `backlog.json` and Dane
  decides.
- Production is the Heroku app `citysocial-app`. The release phase runs
  `db:migrate` (see `Procfile`).
