require "rails_helper"

RSpec.describe "Conversations on news stories", type: :request do
  let(:resident) { create(:user) }
  let(:story) { create(:news_story, headline: "Council weighs a new library branch") }
  let(:conversation_post) { Feed::Post.find_by(source: "module:news", external_id: "news.story:#{story.id}") }

  def login_as(user)
    post "/login", params: { email: user.email, password: "s3cret-password" }
  end

  def story_page
    get "/news/s/#{story.id}"
    expect(response).to have_http_status(:ok)
    Capybara.string(response.body)
  end

  def token
    story_page.find("#conversation form input[name='subject']", visible: :all, match: :first).value
  end

  def comment(body, subject: token)
    post "/feed/conversations/comments", params: { subject: subject, comment: { body: body } }
  end

  def react(kind)
    post "/feed/conversations/reaction", params: { subject: token, kind: kind }
  end

  context "when signed in" do
    before { login_as(resident) }

    it "adds nothing to the feed until someone responds" do
      expect { story_page }.not_to change(Feed::Post, :count)
      expect(story_page).to have_field("Start the conversation")
    end

    it "shows a comment on the story and puts the story on other residents' home feed" do
      comment("This is great for Dove Springs.")

      expect(response).to redirect_to("/news/s/#{story.id}#conversation")
      expect(story_page.find("#conversation")).to have_text("This is great for Dove Springs.")
        .and have_text("@#{resident.handle}").and have_text("1 comment ")

      login_as(create(:user))
      get "/feed"
      feed = Capybara.string(response.body)
      expect(feed).to have_css("article h2", text: "Council weighs a new library branch", count: 1)
      expect(feed).to have_css("article a[href='/news/s/#{story.id}']", text: "View in News")
    end

    it "keeps every response to a story in one conversation" do
      comment("First")
      login_as(create(:user))
      comment("Second")
      react("helpful")

      expect(Feed::Post.where(source: "module:news").count).to eq(1)
      expect(conversation_post).to have_attributes(comments_count: 2, reactions_count: 1, author_id: nil)
    end

    it "adds, shows and removes a resident's reaction" do
      react("like")
      expect(response).to redirect_to("/news/s/#{story.id}#conversation")
      expect(story_page).to have_css("#conversation button[aria-label='React like'][aria-pressed='true']")
        .and have_css("#conversation button[aria-label='React helpful'][aria-pressed='false']")

      react("like")
      expect(conversation_post.reload.reactions_count).to eq(0)
    end

    it "shows the newest ten comments and links to the rest" do
      12.times { |n| comment("Comment number #{n + 1}.") }

      section = story_page.find("#conversation")
      expect(section).to have_no_text("Comment number 2.").and have_text("Comment number 3.")
      expect(section.text.index("Comment number 3.")).to be < section.text.index("Comment number 12.")
      expect(section).to have_link("See all 12 comments", href: "/feed/posts/#{conversation_post.id}#comments")
    end

    it "opens nothing for a blank or oversized comment or an unknown reaction" do
      expect do
        comment("   ")
        expect(flash[:alert]).to include("Body can't be blank")
        comment("a" * 5_001)
        expect(flash[:alert]).to include("Body is too long")
        react("angry")
        expect(flash[:alert]).to eq("Unknown reaction.")
      end.not_to change(Feed::Post, :count)
    end

    it "refuses a subject it did not sign" do
      forged = Rails.application.message_verifier(:something_else)
                    .generate({ key: "news.story:1", title: "Fake news", path: "/news/s/1" })

      expect do
        [forged, "junk", nil].each do |subject|
          comment("Hello", subject: subject)
          expect(response).to redirect_to("/feed/posts")
        end
      end.not_to change(Feed::Post, :count)
    end

    it "escapes what residents write" do
      comment("<script>alert(1)</script>")

      expect(story_page).to have_no_css("#conversation script")
    end

    it "publishes a content-free event that says the response was to a news story" do
      allow(PlatformCore::EventBus).to receive(:publish).and_call_original
      comment("Private thoughts")

      expect(PlatformCore::EventBus).to have_received(:publish).with(
        "feed.comment_created",
        comment_id: Feed::Comment.last.id, post_id: conversation_post.id,
        author_id: resident.id, post_author_id: nil, source: "module:news"
      )
    end

    it "disappears when an admin turns the feed off" do
      PlatformCore::Modules.disable!("feed")

      expect(story_page).to have_no_css("#conversation")
    ensure
      PlatformCore::Modules.enable!("feed")
    end
  end

  context "when signed out" do
    it "asks visitors to log in and does not show what residents wrote" do
      login_as(resident)
      comment("For neighbors only")
      subject = token
      delete "/logout"

      section = story_page.find("#conversation")
      expect(section).to have_link("Log in", href: "/login").and have_text("1 comment ")
      expect(section).to have_no_text("For neighbors only").and have_no_css("form")

      expect { comment("Drive-by", subject: subject) }.not_to change(Feed::Comment, :count)
      expect(response).to redirect_to("/login")
    end
  end
end
