namespace :news do
  desc "Fetch Austin council follow-ups and city news releases into the newspaper"
  task sync: :environment do
    result = News::Sync.call
    puts "news:sync #{result}"
    exit(1) unless result.ok?
  end
end
