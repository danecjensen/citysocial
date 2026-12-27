class CreateNewsStories < ActiveRecord::Migration[7.2]
  def change
    create_table :news_stories do |t|
      # Which fetcher produced the row, and that source's stable id for it.
      t.string :source, null: false, limit: 100
      t.string :external_id, null: false, limit: 500
      t.string :section, null: false, limit: 50
      t.string :headline, null: false, limit: 300
      t.text :summary
      t.string :url, null: false, limit: 2_048
      t.datetime :published_at, null: false
      t.string :topics, array: true, null: false, default: []
      # Source-specific facts shown on the story page (sponsor, department,
      # council date). Public data only; never resident content.
      t.jsonb :details, null: false, default: {}
      t.timestamps
    end

    add_index :news_stories, %i[source external_id], unique: true
    add_index :news_stories, :published_at
    add_index :news_stories, :section
    add_index :news_stories, :topics, using: :gin
  end
end
