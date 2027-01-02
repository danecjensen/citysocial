# News module

Nested memory for this module. Read alongside the root CLAUDE.md.

## Boundaries
- Depends ONLY on `platform_core`. Never reference another module's classes.
- Cross-module communication goes through `PlatformCore::EventBus`. This module publishes no events yet.
- Anything other modules need from here goes in `app/public/news/`.

## Conventions
- Controllers inherit from `PlatformCore::BaseController`.
- Models inherit from `News::ApplicationRecord` and use the table prefix `news_`.
- Every new event must be documented in `lib/news/events.rb` (create it with the first event).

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
- `News::Week` is one Monday-to-Sunday week in Austin time, built from stored
  stories at request time. A follow-up counts in the week of its latest update,
  so older weeks thin out as items change. It groups by lead department because
  council topic tags are missing from most items.
- `News::Sources::CouncilMeetings` makes one story per regular Council meeting
  and keeps its notable items in `details["agenda"]`. `News::AgendaItem` holds
  the rules that sort items into kinds; routine items are only counted. Test a
  rule change against several real agendas before trusting it.
- `News::TopicSection` lists the named sections at `/news/topics/:slug` and the
  council tags and city departments each one covers. When a source starts using
  a new tag, add it there; no migration or re-sync is needed.
- Residents comment on and react to a story through `PlatformCore::Conversations`;
  `News::Story#conversation_subject` names the story. News stores no responses and
  never names feed. The subject key contains the story id, so never recreate rows.
- `News::Sources::ZoningCases` makes one story per zoning case, dated by when it
  was filed. The dataset also holds applicants' and owners' names, addresses and
  phone numbers: request only the columns in `FIELDS`, never those.
- Zoning cases stay out of the lead, the columns and the home strip
  (`News::Story.headlines`); they appear in their own front page block and at
  `/news/zoning`.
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
