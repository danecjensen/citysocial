module Feed
  # Comments and reactions sent from another module's page, such as a news
  # story. Residents go back to the page they were reading.
  class ConversationsController < PlatformCore::BaseController
    before_action :require_login
    before_action :set_conversation

    def comment
      result = @conversation.comment(author_id: current_user.id, body: params.dig(:comment, :body))
      if result.success?
        redirect_to return_path, notice: "Comment added."
      else
        redirect_to return_path, alert: result.errors.to_sentence
      end
    end

    def react
      state = @conversation.react(user_id: current_user.id, kind: params[:kind])
      redirect_to return_path, alert: ("Unknown reaction." if state == :invalid)
    end

    private

    def set_conversation
      @conversation = Feed::Conversation.from_token(params[:subject])
      redirect_to posts_path, alert: "We couldn't find that conversation." unless @conversation
    end

    # Safe to redirect to: the path comes from the signed subject.
    def return_path
      "#{@conversation.subject.path}#conversation"
    end
  end
end
