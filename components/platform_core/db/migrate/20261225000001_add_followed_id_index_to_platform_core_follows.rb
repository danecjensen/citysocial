# Graph.follower_ids (notification fan-out on every new post, communities post
# and calendar event), profile follower counts, and User#incoming_follows all
# filter on followed_id, which the (follower_id, followed_id) index cannot
# serve. Built concurrently so the release-phase migrate never locks follows.
class AddFollowedIdIndexToPlatformCoreFollows < ActiveRecord::Migration[7.2]
  disable_ddl_transaction!

  def change
    add_index :platform_core_follows, :followed_id, algorithm: :concurrently, if_not_exists: true
  end
end
