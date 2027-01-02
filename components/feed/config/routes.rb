Feed::Engine.routes.draw do
  resources :posts, only: %i[index create show edit update destroy] do
    resources :comments, only: :create
    resource :reaction, only: :create
    resource :save, only: %i[create destroy]
    resources :poll_votes, only: :create, param: :option_id
  end
  # Responses to another module's page (a news story), identified by a signed subject.
  post "conversations/comments", to: "conversations#comment", as: :conversation_comments
  post "conversations/reaction", to: "conversations#react", as: :conversation_reaction
  root to: "posts#index"
end
