# news

The Austin newspaper: a front page at `/news` built from public sources.

- **City Hall:** City of Austin Council Items Update Report (open data,
  `data.austintexas.gov` dataset `sich-49ay`): what the city has done about
  each Council directive, newest status first.
- **Council meetings:** the City Clerk's meeting pages. Each regular meeting
  gets a story once its agenda is posted, listing public hearings, zoning
  cases, policy changes and items naming $10 million or more. The front page
  points to the next one.
- **This week at City Hall:** `/news/week` gathers one week's Council meetings
  and follow-ups, grouped by lead department. Past weeks are at
  `/news/week/<monday>`.
- **Around Town:** the City of Austin news release RSS feed.
- **Zoning cases:** requests to rezone property, from the city's Zoning Cases
  open data (`data.austintexas.gov` dataset `edir-dcnf`, licensed Public
  Domain). Listed at `/news/zoning`, with a filter by Council district.

Housing, Transportation, Parks and Public Safety each have their own page at
`/news/topics/<slug>`, drawing on every source (see `News::TopicSection`).

Each story page ends with a conversation: signed-in residents can react and
comment there. The first response puts the story on the home feed.

`bin/rails news:sync` fetches them all and upserts stories. It is safe to run as
often as you like; unchanged stories are left alone. Set `SOCRATA_APP_TOKEN`
(free, optional) to avoid shared rate limits on the open data API.
