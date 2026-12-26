# The home timeline is `author_id IN (...) OR source LIKE 'module:%'
# ORDER BY created_at DESC LIMIT 50`. No index serves that OR, so without one
# on created_at every page view scans and sorts all posts; with it Postgres
# walks the newest posts backwards and stops after 50 matches. Built
# concurrently so the release-phase migrate never locks the feed.
class AddCreatedAtIndexToFeedPosts < ActiveRecord::Migration[7.2]
  disable_ddl_transaction!

  def change
    add_index :feed_posts, :created_at, algorithm: :concurrently, if_not_exists: true
  end
end
