News::Engine.routes.draw do
  # Mounted at /news. The front page is the module home; topic and section
  # filters are query params; each story has its own page at /news/s/:id.
  root to: "stories#index"
  get "s/:id", to: "stories#show", as: :story
end
