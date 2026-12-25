require "rails_helper"

RSpec.describe Feed::ViewerState do
  let(:viewer) { create(:user) }
  let(:neighbor) { create(:user) }

  it "reports only the viewer's own reaction, save, and poll choice" do
    poll = Feed::PublishPost.call(
      source: "web", author_id: neighbor.id, kind: "poll", title: "Best park for a picnic?",
      poll_options: %w[Mueller Zilker]
    ).post
    update = Feed::PublishPost.call(source: "web", author_id: neighbor.id, body: "Lost cat near the creek").post
    first, second = poll.poll_options

    Feed::ReactToPost.call(post: poll, user_id: viewer.id, kind: "helpful")
    Feed::ReactToPost.call(post: update, user_id: neighbor.id, kind: "like")
    Feed::ToggleSave.call(post: update, user_id: viewer.id)
    Feed::ToggleSave.call(post: poll, user_id: neighbor.id)
    Feed::CastPollVote.call(post: poll, option: second, user_id: viewer.id)
    Feed::CastPollVote.call(post: poll, option: first, user_id: neighbor.id)

    state = described_class.for([poll, update], viewer.id)

    expect(state.reaction_kind(poll)).to eq("helpful")
    expect(state.reaction_kind(update)).to be_nil
    expect(state.saved?(update)).to be(true)
    expect(state.saved?(poll)).to be(false)
    expect(state.poll_option_id(poll)).to eq(second.id)
    expect(state.poll_option_id(update)).to be_nil
  end

  it "is empty, without querying, for a signed-out viewer or an empty page" do
    post_record = Feed::PublishPost.call(source: "web", author_id: neighbor.id, body: "Porch swap").post
    Feed::ToggleSave.call(post: post_record, user_id: neighbor.id)

    expect(described_class.for([post_record], nil).saved?(post_record)).to be(false)
    expect(described_class.for([], viewer.id).reaction_kind(post_record)).to be_nil
  end
end
