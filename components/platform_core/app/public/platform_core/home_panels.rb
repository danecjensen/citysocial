module PlatformCore
  # The kernel's PUBLIC registry of home feed panels.
  #
  # The home feed can host module-owned panels above its posts, for example the
  # newspaper's "Today in Austin" strip. The feed must not know which modules
  # exist, so the dependency is inverted exactly as in ProfilePanels: each module
  # registers a panel component from its engine and the home feed renders whatever
  # is in the registry.
  #
  # Register from the engine's `to_prepare` block (re-runs on reload, so the
  # registry survives code reloading):
  #
  #   config.to_prepare do
  #     PlatformCore::HomePanels.register(
  #       key: "news_strip", module_key: "news", position: 10
  #     ) { |_user| News::HomeStripComponent.new }
  #   end
  #
  # The block is called at render time with the signed-in resident. A panel with
  # nothing to say should define `render?`. A panel whose module is switched off
  # is hidden.
  module HomePanels
    Panel = Struct.new(:key, :module_key, :position, :builder, keyword_init: true) do
      def component(user)
        builder.call(user)
      end
    end

    module_function

    def register(key:, module_key: nil, position: 100, &builder)
      raise ArgumentError, "home panel #{key} needs a component block" unless builder

      registry[key.to_s] = Panel.new(
        key: key.to_s, module_key: module_key&.to_s, position: position, builder: builder
      )
    end

    # Panels belonging to a switched-off module are hidden, in stable display order.
    def all
      registry.values
              .select { |panel| panel.module_key.nil? || PlatformCore::Modules.enabled?(panel.module_key) }
              .sort_by { |panel| [panel.position, panel.key] }
    end

    def registry
      @registry ||= {}
    end
  end
end
