require "rails_helper"

RSpec.describe Communities::Post, type: :model do
  it "auto-upvotes for its author and increments the community post count" do
    community = create(:community)
    post = community.posts.create!(author_id: create(:user).id, title: "Hello there", body: "hi")

    expect(post.score).to eq(1)
    expect(community.reload.posts_count).to eq(1)
  end

  it "infers kind from the presence of a url" do
    expect(create(:community_post, url: nil).kind).to eq("text")
    expect(create(:community_post, url: "https://example.com").kind).to eq("link")
  end

  it "toggles and switches votes, keeping score in sync" do
    post = create(:community_post)
    voter = create(:user)

    post.cast_vote(voter.id, 1)
    expect(post.reload.score).to eq(2) # author auto-upvote + voter

    post.cast_vote(voter.id, 1) # same value toggles off
    expect(post.reload.score).to eq(1)

    post.cast_vote(voter.id, -1)
    expect(post.reload.score).to eq(0)
  end

  it "batch-reads one resident's votes across a page of posts" do
    upvoted = create(:community_post)
    downvoted = create(:community_post, community: upvoted.community)
    unvoted = create(:community_post, community: upvoted.community)
    voter = create(:user)
    upvoted.cast_vote(voter.id, 1)
    downvoted.cast_vote(voter.id, -1)
    comment = Communities::Comment.create!(post: upvoted, author_id: voter.id, body: "Same id space, other type")

    votes = described_class.vote_values_for([upvoted, downvoted, unvoted], voter.id)

    expect(votes).to eq(upvoted.id => 1, downvoted.id => -1)
    expect(votes.fetch(unvoted.id, 0)).to eq(unvoted.vote_value_for(voter.id))
    expect(Communities::Comment.vote_values_for([comment], voter.id)).to eq(comment.id => 1)
    expect(described_class.vote_values_for([upvoted], nil)).to eq({})
  end

  it "publishes communities.post_created" do
    events = []
    PlatformCore::EventBus.subscribe("communities.post_created", ->(_name, payload) { events << payload })

    post = create(:community_post)

    expect(events.last).to include(post_id: post.id, community_id: post.community_id, author_id: post.author_id)
  end
end
