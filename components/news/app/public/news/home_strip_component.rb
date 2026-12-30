module News
  # "Today in Austin": the latest headlines, shown at the top of the home feed.
  # Registered with PlatformCore::HomePanels from the engine, so the feed never
  # names a News constant. Renders nothing until the first sync has run.
  class HomeStripComponent < ViewComponent::Base
    LIMIT = 3

    def render?
      headlines.any?
    end

    def headlines
      @headlines ||= News::FrontPage.latest(limit: LIMIT)
    end

    erb_template <<~ERB
      <section aria-labelledby="today-in-austin-heading">
        <%= render PlatformCore::Ui::CardComponent.new do |card| %>
          <% card.with_header do %>
            <div class="flex flex-wrap items-center justify-between gap-2">
              <h2 id="today-in-austin-heading" class="font-display text-lg font-black text-ink">Today in Austin</h2>
              <%= link_to "Read the Austin Paper", "/news", class: "text-sm font-semibold text-brand-700 hover:underline" %>
            </div>
          <% end %>
          <ul class="space-y-4">
            <% headlines.each do |story| %>
              <li>
                <div class="flex flex-wrap items-center gap-2 text-xs text-ink-muted">
                  <span class="font-semibold"><%= story.section %></span>
                  <time class="font-mono" datetime="<%= story.published_on.iso8601 %>"><%= story.published_on.strftime("%b %-d, %Y") %></time>
                </div>
                <%= link_to story.headline, story.path, class: "mt-1 line-clamp-2 font-display text-base font-bold leading-snug text-ink hover:text-brand-700" %>
              </li>
            <% end %>
          </ul>
        <% end %>
      </section>
    ERB
  end
end
