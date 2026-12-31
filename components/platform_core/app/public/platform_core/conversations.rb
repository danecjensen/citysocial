module PlatformCore
  # The kernel's PUBLIC slot for "residents can talk about this page".
  #
  # A module with something worth discussing (a news story) describes it as a
  # Subject and renders whatever component comes back. The module that owns
  # comments and reactions registers how to draw one. Neither names the other,
  # the same inversion as HomePanels and ProfilePanels.
  #
  # The owner registers from its engine's `to_prepare` block:
  #
  #   PlatformCore::Conversations.register(module_key: "feed") do |subject, user|
  #     Feed::ConversationComponent.new(subject: subject, user: user)
  #   end
  #
  # A page renders it, and shows nothing when the owner is missing or switched off:
  #
  #   <% if (conversation = PlatformCore::Conversations.component(subject, current_user)) %>
  #     <%= render conversation %>
  #   <% end %>
  module Conversations
    # key:   stable identity, "<module>.<thing>:<id>", e.g. "news.story:12"
    # title: public headline shown wherever the conversation surfaces
    # path:  internal path of the page being discussed
    Subject = Data.define(:key, :title, :path) do
      def module_key = key.split(".").first
    end

    Provider = Struct.new(:module_key, :builder, keyword_init: true)

    class << self
      attr_reader :provider

      def register(module_key:, &builder)
        raise ArgumentError, "conversations need a component block" unless builder

        @provider = Provider.new(module_key: module_key.to_s, builder: builder)
      end

      # user is nil for a visitor who is not signed in.
      def component(subject, user)
        return unless provider && PlatformCore::Modules.enabled?(provider.module_key)

        provider.builder.call(subject, user)
      end
    end
  end
end
