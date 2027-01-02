module News
  # Events news PUBLISHES:
  #   - "news.paper_customized" { user_id:, topics_count:, members_count: }
  #     -> emitted by News::PapersController after a resident saves their picks.
  #     user_id is nil when signed out. Counts only, never which picks.
  #
  # News subscribes to nothing.
  module Events
  end
end
