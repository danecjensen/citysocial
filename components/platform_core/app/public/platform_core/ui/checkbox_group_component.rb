module PlatformCore
  module Ui
    # A labelled group of checkboxes that submits an array, for "pick any of
    # these" questions. Options are [label, value] pairs, as in a select.
    #   <%= render PlatformCore::Ui::CheckboxGroupComponent.new(name: "topics", legend: "Topics",
    #         options: [["Housing", "housing"]], selected: ["housing"]) %>
    class CheckboxGroupComponent < ViewComponent::Base
      def initialize(name:, legend:, options:, selected: [], hint: nil)
        @name = name
        @legend = legend
        @options = options
        @selected = selected
        @hint = hint
      end

      erb_template <<~ERB
        <%= tag.fieldset class: "mb-6", "aria-describedby": (hint_id if @hint) do %>
          <legend class="text-sm font-bold text-ink"><%= @legend %></legend>
          <% if @hint %>
            <p id="<%= hint_id %>" class="mt-1 text-xs text-ink-faint"><%= @hint %></p>
          <% end %>
          <div class="mt-2 grid gap-2 sm:grid-cols-2">
            <% @options.each do |label, value| %>
              <label class="flex cursor-pointer items-center gap-3 rounded-md border border-line bg-surface px-3 py-2 text-sm text-ink hover:border-brand-400">
                <%= check_box_tag "\#{@name}[]", value, @selected.include?(value),
                                  id: "\#{id_base}_\#{value.to_s.parameterize}", class: "size-4 accent-brand-600" %>
                <span><%= label %></span>
              </label>
            <% end %>
          </div>
        <% end %>
      ERB

      private

      def id_base = @name.parameterize(separator: "_")

      def hint_id = "#{id_base}_hint"
    end
  end
end
