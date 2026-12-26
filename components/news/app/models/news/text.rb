module News
  # Turns source text (often HTML, often long) into short plain text for a
  # headline or summary. We store summaries and link out; never full articles.
  module Text
    module_function

    BARE_URL = %r{https?://\S+}

    def plain(value)
      return "" if value.blank?

      # Block-level tags end a sentence; keep a space so paragraphs don't fuse.
      html = value.to_s.gsub(%r{<\s*(?:br|/p|/div|/li|/h[1-6])[^>]*>}i, " ")
      text = Nokogiri::HTML.fragment(html).text
      text.gsub(BARE_URL, "").gsub(/[[:space:]]+/, " ").strip
    end

    def clip(value, limit)
      plain(value).truncate(limit, separator: " ", omission: "…")
    end
  end
end
