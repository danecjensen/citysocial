module Feed
  # A conversation about something another module published, such as a news
  # story. It is stored as an ordinary system feed post, created only when the
  # first resident comments or reacts, so a sync of dozens of stories never
  # floods the home feed and what does appear there is what people talk about.
  class Conversation
    VERIFIER = :feed_conversation

    # The browser carries the subject between the page and our endpoints. It is
    # signed so nobody can make up a story and publish it as CitySocial.
    def self.from_token(token)
      attributes = verifier.verified(token.to_s)
      new(PlatformCore::Conversations::Subject.new(**attributes.symbolize_keys)) if attributes
    end

    def self.verifier
      Rails.application.message_verifier(VERIFIER)
    end

    attr_reader :subject

    def initialize(subject)
      @subject = subject
    end

    def token
      self.class.verifier.generate(subject.to_h)
    end

    # The feed post behind this conversation, or nil while nobody has responded.
    def post
      @post ||= Feed::Post.find_by(source: source, external_id: subject.key)
    end

    # Returns a Feed::CreateComment::Result. A bad comment opens nothing.
    def comment(author_id:, body:)
      draft = Feed::Comment.new(author_id: author_id, body: body.to_s.strip)
      draft.validate
      errors = draft.errors.full_messages_for(:body)
      return Feed::CreateComment::Result.new(status: :invalid, comment: draft, errors: errors) if errors.any?

      Feed::CreateComment.call(post: open!, author_id: author_id, body: body)
    end

    # Returns the Feed::ReactToPost state. An unknown reaction opens nothing.
    def react(user_id:, kind:)
      return :invalid unless kind.to_s.in?(Feed::Reaction::KINDS)

      Feed::ReactToPost.call(post: open!, user_id: user_id, kind: kind)
    end

    private

    def source
      "module:#{subject.module_key}"
    end

    # PublishPost returns the existing post if two residents respond at once.
    def open!
      @post = post || begin
        result = Feed::PublishPost.call(
          source: source, author_id: nil, external_id: subject.key, title: subject.title,
          kind: "activity", target_path: subject.path, enrich_link: false
        )
        raise ActiveRecord::RecordInvalid, result.post unless result.success?

        result.post
      end
    end
  end
end
