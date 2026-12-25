require "rails_helper"

RSpec.describe "Marketplace", type: :request do
  def login_as(user, password: "s3cret-password")
    post "/login", params: { email: user.email, password: password }
  end

  def select_count(&block)
    count = 0
    counter = lambda do |*args|
      payload = args.last
      next if payload[:cached] || payload[:name] == "SCHEMA"

      count += 1 if payload[:sql].start_with?("SELECT")
    end
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
    count
  end

  def create_listing_with_photo
    create(:listing).tap do |listing|
      listing.photos.attach(io: StringIO.new(TestImages.png_1x1), filename: "item.png", content_type: "image/png")
    end
  end

  it "browses listings publicly with search and category filters" do
    create(:listing, title: "Vintage Bicycle", category: "for_sale_other")
    create(:listing, title: "Studio Apartment", category: "housing_rent")

    get "/marketplace"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Vintage Bicycle").and include("Studio Apartment")

    get "/marketplace", params: { q: "vintage" }
    expect(response.body).to include("Vintage Bicycle")
    expect(response.body).not_to include("Studio Apartment")

    get "/marketplace", params: { category: "housing_rent" }
    expect(response.body).to include("Studio Apartment")
    expect(response.body).not_to include("Vintage Bicycle")
  end

  it "renders listing photos in a flat number of queries as the board grows" do
    create_listing_with_photo
    few = select_count { get "/marketplace" }

    4.times { create_listing_with_photo }
    many = select_count { get "/marketplace" }

    expect(Capybara.string(response.body)).to have_css("img[alt^='Great item number']", count: 5)
    expect(many).to eq(few)
  end

  it "serves listing photos through the host app's Active Storage routes" do
    listing = create_listing_with_photo

    get "/marketplace"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("/rails/active_storage/blobs/")

    get "/marketplace/#{listing.slug}"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("/rails/active_storage/blobs/")
  end

  it "requires login to post a listing" do
    get "/marketplace/new"
    expect(response).to redirect_to("/login")
  end

  it "creates a listing and increments views on show" do
    login_as(create(:user))

    expect do
      post "/marketplace", params: { listing: { title: "Comfy Sofa", category: "for_sale_furniture", price: "40" } }
    end.to change(Marketplace::Listing, :count).by(1)
    listing = Marketplace::Listing.last
    expect(response).to redirect_to("/marketplace/#{listing.slug}")

    # A non-owner (here, anonymous) viewer bumps the view count.
    delete "/logout"
    expect { get "/marketplace/#{listing.slug}" }.to change { listing.reload.views_count }.by(1)
  end

  it "re-renders the new-listing form with an inline error on the category select when it is blank" do
    login_as(create(:user))

    expect do
      post "/marketplace", params: { listing: { title: "A perfectly nice thing", category: "" } }
    end.not_to change(Marketplace::Listing, :count)

    expect(response).to have_http_status(:unprocessable_content)
    # The category dropdown now composes FormFieldComponent, so the validation
    # error renders inline and the select itself picks up the danger border.
    expect(response.body).to include("Category can&#39;t be blank")
    expect(response.body).to match(/<select\b(?=[^>]*name="listing\[category\]")(?=[^>]*border-danger)[^>]*>/)
  end

  it "lets only the owner mark a listing sold" do
    owner = create(:user)
    listing = create(:listing, author_id: owner.id)

    login_as(create(:user)) # not the owner
    post "/marketplace/#{listing.slug}/mark_sold"
    expect(listing.reload).to be_active

    login_as(owner)
    post "/marketplace/#{listing.slug}/mark_sold"
    expect(listing.reload).to be_sold
  end

  it "lets only the owner renew a stale listing, resurfacing it" do
    owner = create(:user)
    listing = create(:listing, author_id: owner.id, created_at: 3.days.ago, expires_at: 1.day.from_now)

    login_as(create(:user)) # not the owner
    post "/marketplace/#{listing.slug}/renew"
    expect(listing.reload.created_at).to be_within(1.minute).of(3.days.ago)

    login_as(owner)
    post "/marketplace/#{listing.slug}/renew"
    expect(response).to redirect_to("/marketplace/#{listing.slug}")
    listing.reload
    expect(listing.created_at).to be_within(1.minute).of(Time.current)
    expect(listing.expires_at).to be_within(1.minute).of(30.days.from_now)
  end

  it "shows the renew button only when the listing is eligible" do
    owner = create(:user)
    stale = create(:listing, author_id: owner.id, title: "Stale Lamp", created_at: 3.days.ago)
    fresh = create(:listing, author_id: owner.id, title: "Fresh Lamp", created_at: 1.hour.ago)

    login_as(owner)
    get "/marketplace/#{stale.slug}"
    expect(response.body).to include(">Renew<")

    get "/marketplace/#{fresh.slug}"
    expect(response.body).not_to include(">Renew<")
  end

  it "blocks the module when disabled, then restores it" do
    create(:listing, title: "Vintage Bicycle")
    PlatformCore::Modules.disable!("marketplace")
    get "/marketplace"
    expect(response).to redirect_to("/")

    PlatformCore::Modules.enable!("marketplace")
    get "/marketplace"
    expect(response).to have_http_status(:ok)
  end
end
