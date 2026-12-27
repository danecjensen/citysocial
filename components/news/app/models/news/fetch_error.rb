module News
  # Raised by a source when it cannot fetch or read its feed. News::Sync
  # rescues it per source so one broken site never stops the others.
  class FetchError < StandardError; end
end
