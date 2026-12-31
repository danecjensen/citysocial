module Feed
  # Reactions, comments and a comment form for a page another module owns.
  # Registered with PlatformCore::Conversations, so that module never names feed.
  # Comments are for signed-in residents, as everywhere else in the feed.
  class ConversationComponent < ViewComponent::Base
    COMMENT_LIMIT = 10
    FIRST_RESPONSE_HINT = "The first comment or reaction also puts this on the home feed.".freeze
    REACTION_LABELS = { "like" => "♥ Like", "celebrate" => "✦ Celebrate", "helpful" => "✓ Helpful" }.freeze

    def initialize(subject:, user:)
      @conversation = Feed::Conversation.new(subject)
      @user = user
    end

    erb_template <<~ERB
      <section id="conversation" aria-labelledby="conversation-heading" class="mt-10 space-y-4">
        <div class="flex flex-wrap items-baseline justify-between gap-2">
          <h2 id="conversation-heading" class="font-display text-2xl font-black text-ink">Conversation</h2>
          <p class="font-mono text-xs text-ink-faint"><%= pluralize(comments_count, "comment") %> · <%= pluralize(reactions_count, "reaction") %></p>
        </div>

        <% if @user %>
          <div class="flex flex-wrap items-center gap-1">
            <% REACTION_LABELS.each do |kind, label| %>
              <%= render PlatformCore::Ui::ButtonComponent.new(
                    variant: reaction_kind == kind ? :primary : :ghost, size: :sm,
                    href: helpers.feed.conversation_reaction_path, method: :post,
                    params: { subject: token, kind: kind },
                    pressed: reaction_kind == kind, aria_label: "React \#{kind}"
                  ) do %><%= label %><% end %>
            <% end %>
          </div>

          <% if hidden_count.positive? %>
            <p class="text-sm">
              <%= link_to "See all \#{comments_count} comments", helpers.feed.post_path(post, anchor: "comments"), class: "font-semibold text-brand-700 hover:underline" %>
            </p>
          <% end %>

          <% comments.each do |comment| %>
            <%= render PlatformCore::Ui::CardComponent.new do %>
              <div class="mb-3 flex items-center gap-2">
                <% if (author = authors[comment.author_id]) %>
                  <%= render PlatformCore::Ui::AvatarComponent.new(user: author, size: :sm, alt: "") %>
                  <%= link_to "@\#{author.handle}", "/people/\#{author.handle}", class: "font-mono text-sm font-semibold text-brand-700 hover:underline" %>
                <% end %>
                <span class="font-mono text-xs text-ink-faint"><%= time_ago_in_words(comment.created_at) %> ago</span>
              </div>
              <div class="whitespace-pre-wrap break-words text-[15px] leading-relaxed text-ink"><%= comment.body %></div>
            <% end %>
          <% end %>

          <%= render PlatformCore::Ui::CardComponent.new do %>
            <%= form_with scope: :comment, url: helpers.feed.conversation_comments_path do |form| %>
              <%= hidden_field_tag :subject, token, id: nil %>
              <%= render PlatformCore::Ui::FormFieldComponent.new(
                    form: form, attribute: :body, type: :text_area,
                    label: comments_count.zero? ? "Start the conversation" : "Add a comment",
                    placeholder: "What does this mean for your part of town?",
                    hint: (FIRST_RESPONSE_HINT unless post),
                    rows: 3, maxlength: 5_000, required: true
                  ) %>
              <%= render PlatformCore::Ui::ButtonComponent.new(variant: :primary, type: :submit) do %>Comment<% end %>
            <% end %>
          <% end %>
        <% else %>
          <%= render PlatformCore::Ui::CardComponent.new do %>
            <div class="flex flex-wrap items-center justify-between gap-3">
              <p class="text-sm text-ink-muted">Log in to read and join the conversation with other residents.</p>
              <%= render PlatformCore::Ui::ButtonComponent.new(variant: :secondary, size: :sm, href: "/login") do %>Log in<% end %>
            </div>
          <% end %>
        <% end %>
      </section>
    ERB

    private

    delegate :post, :token, to: :@conversation

    def comments_count = post&.comments_count.to_i

    def reactions_count = post&.reactions_count.to_i

    # The newest few, oldest of them first so they read top to bottom.
    def comments
      @comments ||= post ? post.comments.order(created_at: :desc, id: :desc).limit(COMMENT_LIMIT).to_a.reverse : []
    end

    def hidden_count = comments_count - comments.size

    def authors
      @authors ||= PlatformCore::Graph.users(comments.map(&:author_id))
    end

    def reaction_kind
      return unless post

      @viewer ||= Feed::ViewerState.for([post], @user.id)
      @viewer.reaction_kind(post)
    end
  end
end
