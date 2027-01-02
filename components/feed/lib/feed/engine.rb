module Feed
  class Engine < ::Rails::Engine
    isolate_namespace Feed

    config.after_initialize do
      Feed::Events.subscribe!
    end

    # Feed owns comments and reactions, so it draws the conversation under any
    # page a sibling module opens for discussion.
    config.to_prepare do
      PlatformCore::Conversations.register(module_key: "feed") do |subject, user|
        Feed::ConversationComponent.new(subject: subject, user: user)
      end
    end

    config.generators { |g| g.test_framework :rspec }

    initializer "feed.append_migrations" do |app|
      unless app.root.to_s.match?(root.to_s)
        config.paths["db/migrate"].expanded.each do |path|
          app.config.paths["db/migrate"] << path
        end
      end
    end
  end
end
