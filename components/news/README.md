# news

The Austin newspaper: a front page at `/news` built from public sources.

- **City Hall:** City of Austin Council Items Update Report (open data,
  `data.austintexas.gov` dataset `sich-49ay`): what the city has done about
  each Council directive, newest status first.
- **Council meetings:** the City Clerk's meeting pages. Each regular meeting
  gets a story once its agenda is posted, listing public hearings, zoning
  cases, policy changes and items naming $10 million or more. The front page
  points to the next one.
- **Around Town:** the City of Austin news release RSS feed.
- **Transit:** Capital Metro's GTFS-Realtime service alerts, published as open
  data on `data.austintexas.gov` (dataset `9zu9-jwr2`). CMTA's developer
  terms describe the data as "available for everyone to use, explore, and
  share". Alerts show in Around Town and on the Transportation page.

Housing, Transportation, Parks and Public Safety each have their own page at
`/news/topics/<slug>`, drawing on every source (see `News::TopicSection`).

`bin/rails news:sync` fetches them all and upserts stories. It is safe to run as
often as you like; unchanged stories are left alone. Set `SOCRATA_APP_TOKEN`
(free, optional) to avoid shared rate limits on the open data API.
