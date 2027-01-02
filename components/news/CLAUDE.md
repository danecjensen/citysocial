# News module

Nested memory for this module. Read alongside the root CLAUDE.md.

## Boundaries
- Depends ONLY on `platform_core`. Never reference another module's classes.
- Cross-module communication goes through `PlatformCore::EventBus`. Published events are listed in `lib/news/events.rb`.
- Anything other modules need from here goes in `app/public/news/`.

## Conventions
- Controllers inherit from `PlatformCore::BaseController`.
- Models inherit from `News::ApplicationRecord` and use the table prefix `news_`.
- Every new event must be documented in `lib/news/events.rb`.

## How stories get in
- `News::Sync` (app/public) is the only writer. It runs each source in
  `app/models/news/sources/`, upserts by (source, external_id) and isolates a
  failing source (`News::FetchError`) so the rest still update.
- A source is a class with `key` and `fetch_stories` returning story attribute
  hashes, plus a class-level `parse(body)` that is tested against a saved
  fixture in `spec/fixtures/news/`. Never hit the network in specs.
- Store a headline, a short plain-text summary (`News::Text.clip`), the source
  link and public facts in `details`. Never copy whole articles.
- Public data only. Respect each source's terms; fetch over https with
  `News::HttpFetch` (honest User-Agent, timeouts, size cap).
- `News::TopicSection` lists the named sections at `/news/topics/:slug` and the
  council tags and city departments each one covers. When a source starts using
  a new tag, add it there; no migration or re-sync is needed.
- `News::Sources::CouncilMeetings` makes one story per regular Council meeting
  and keeps its notable items in `details["agenda"]`. `News::AgendaItem` holds
  the rules that sort items into kinds; routine items are only counted. Test a
  rule change against several real agendas before trusting it.
- `News::TopicSection` lists the named sections at `/news/topics/:slug` and the
  council tags and city departments each one covers. When a source starts using
  a new tag, add it there; no migration or re-sync is needed.
- `News::Paper` is a resident's own front page at `/news/mine`. Picks are slugs
  in the `news_paper` cookie, so there is no table and no login. Anything that
  can be picked needs `name`, `slug` and `stories`; unknown slugs are ignored.
- `News::CouncilMember` is read from the sponsor names on stories. Do not add a
  hand-kept roster or member-to-district map: it goes stale at every election.
- `News::FrontPage.latest` is the read-only API for other modules.
- `News::HomeStripComponent` is the home feed's "Today in Austin" strip,
  registered with `PlatformCore::HomePanels` in `lib/news/engine.rb`.

## UI (shared design system)
- Build views from `PlatformCore::Ui::*` components (Button, Card, Table,
  PageHeader, FormField, EmptyState, Badge, Flash) plus Tailwind token
  utilities (`bg-paper`, `text-ink`, `bg-brand-600`, `font-display`, ...).
  Browse the living catalog at `/design` before writing any view.
- Never hand-roll buttons, tables, forms, or flash markup, and never hardcode
  hex colors — tokens live in `app/assets/tailwind/application.css`.
- Write Tailwind classes as complete literal strings (no string interpolation
  to build class names) or the production build purges them.
- This module's views are scanned automatically via the `components/*` glob;
  no Tailwind config changes are needed when adding views here.
