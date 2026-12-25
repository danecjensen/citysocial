require "rails_helper"

RSpec.describe Messaging::Message, type: :model do
  it "accepts only a conversation participant as sender" do
    conversation = create(:messaging_conversation)
    outsider = create(:user)

    message = build(:messaging_message, conversation: conversation, sender_id: outsider.id)

    expect(message).not_to be_valid
    expect(message.errors[:sender_id]).to include("must belong to the conversation")
  end

  it "rejects blank and oversized private content" do
    conversation = create(:messaging_conversation)

    blank_message = build(:messaging_message, conversation: conversation, body: "   ")
    oversized_message = build(:messaging_message, conversation: conversation, body: "x" * 2001)

    expect(blank_message).not_to be_valid
    expect(blank_message.errors).to include(:body)
    expect(oversized_message).not_to be_valid
    expect(oversized_message.errors).to include(:body)
  end

  it "updates conversation activity and publishes a content-free event" do
    first_user = create(:user)
    second_user = create(:user)
    conversation = create(
      :messaging_conversation,
      first_participant: first_user,
      second_participant: second_user
    )
    allow(PlatformCore::EventBus).to receive(:publish)

    message = create(
      :messaging_message,
      conversation: conversation,
      sender_id: first_user.id,
      body: "Private meetup details"
    )

    expect(conversation.reload.last_message_at).to be_within(1.second).of(message.created_at)
    expect(PlatformCore::EventBus).to have_received(:publish).with(
      "messaging.message_created",
      message_id: message.id,
      conversation_id: conversation.id,
      sender_id: first_user.id,
      recipient_id: second_user.id
    )
  end

  it "batch-loads each thread's newest message and the reader's unread count" do
    reader = create(:user)
    busy = create(:messaging_conversation, first_participant: reader)
    quiet = create(:messaging_conversation, first_participant: reader)
    empty = create(:messaging_conversation, first_participant: reader)
    neighbor_id = busy.other_participant_id(reader.id)
    create(:messaging_message, conversation: busy, sender_id: neighbor_id, body: "First", created_at: 3.minutes.ago)
    create(:messaging_message, conversation: busy, sender_id: neighbor_id, body: "Second", created_at: 2.minutes.ago)
    create(:messaging_message, conversation: busy, sender_id: reader.id, body: "Reader reply", created_at: 1.minute.ago)
    create(:messaging_message, conversation: quiet, sender_id: reader.id, body: "Anyone there?")
    ids = [busy.id, quiet.id, empty.id]

    latest = described_class.latest_by_conversation(ids)

    expect(latest.transform_values(&:body)).to eq(busy.id => "Reader reply", quiet.id => "Anyone there?")
    expect(latest[busy.id]).to eq(busy.messages.last)
    expect(described_class.unread_counts_by_conversation(ids, reader.id)).to eq(busy.id => 2)
    expect(described_class.latest_by_conversation([])).to eq({})
  end
end
