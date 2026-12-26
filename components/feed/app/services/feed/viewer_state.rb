module Feed
  # What one signed-in resident has done to a page of posts: their reaction,
  # whether they saved it, and their poll choice. Three indexed lookups
  # (post_id, user_id) for the whole page, instead of preloading every
  # resident's reactions, saves, and votes just to find the viewer's own row.
  # Totals come from the posts' counter caches, never from these rows.
  class ViewerState
    def self.for(posts, user_id)
      post_ids = posts.map(&:id)
      return new if user_id.nil? || post_ids.empty?

      new(
        reaction_kinds: Feed::Reaction.where(post_id: post_ids, user_id: user_id).pluck(:post_id, :kind).to_h,
        saved_post_ids: Feed::Save.where(post_id: post_ids, user_id: user_id).pluck(:post_id).to_set,
        poll_option_ids: Feed::PollVote.where(post_id: post_ids, user_id: user_id).pluck(:post_id, :poll_option_id).to_h
      )
    end

    def initialize(reaction_kinds: {}, saved_post_ids: Set.new, poll_option_ids: {})
      @reaction_kinds = reaction_kinds
      @saved_post_ids = saved_post_ids
      @poll_option_ids = poll_option_ids
    end

    def reaction_kind(post)
      @reaction_kinds[post.id]
    end

    def saved?(post)
      @saved_post_ids.include?(post.id)
    end

    def poll_option_id(post)
      @poll_option_ids[post.id]
    end
  end
end
