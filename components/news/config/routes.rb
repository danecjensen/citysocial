News::Engine.routes.draw do
  # Mounted at /news. The front page is the module home; topic and section
  # filters are query params; each story has its own page at /news/s/:id and
  # each named topic section (Housing, Parks, ...) at /news/topics/:slug.
  root to: "stories#index"
  get "s/:id", to: "stories#show", as: :story
  get "topics/:slug", to: "topic_sections#show", as: :topic_section
end
