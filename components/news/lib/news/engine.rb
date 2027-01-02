module News
  class Engine < ::Rails::Engine
    isolate_namespace News

    config.generators do |g|
      g.test_framework :rspec
    end

    # Put the latest headlines at the top of the home feed. The feed renders
    # whatever is registered here; it never names a News constant.
    config.to_prepare do
      PlatformCore::HomePanels.register(
        key: "news_strip", module_key: "news", position: 10
      ) { |_user| News::HomeStripComponent.new }
    end

    # Make this engine's migrations run as part of the host app's db:migrate.
    initializer "news.append_migrations" do |app|
      unless app.root.to_s.match?(root.to_s)
        config.paths["db/migrate"].expanded.each do |path|
          app.config.paths["db/migrate"] << path
        end
      end
    end
  end
end
