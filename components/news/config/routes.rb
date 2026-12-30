News::Engine.routes.draw do
  # Mounted at /news. The front page is the module home; topic and section
  # filters are query params; each story has its own page at /news/s/:id.
  root to: "stories#index"
  # The City Hall digest: this week, or the week of any date.
  get "week", to: "weeks#show", as: :current_week
  get "week/:date", to: "weeks#show", as: :week
  get "s/:id", to: "stories#show", as: :story
end
