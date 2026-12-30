module News
  # One item from a posted Council agenda, sorted by plain rules into the kinds
  # residents are most likely to act on. The wording is the city's own, only
  # shortened. Routine items (contracts, minutes, fee waivers, appointments)
  # have no kind: a meeting story counts them and links to the full agenda.
  class AgendaItem
    KINDS = {
      "hearing" => "Public hearings",
      "zoning" => "Zoning cases",
      "policy" => "Policy and city code",
      "money" => "$10 million or more"
    }.freeze

    BIG_MONEY = 10_000_000
    TITLE_LIMIT = 220

    REMOVED = /\AThis item has been removed/i
    # City case numbers: C14-2026-0046, C814-2025-0111, C14H-..., NPA-2026-0021.01
    ZONING_CASE = /\A(?:C\d+\w*|NPA)-[\w.()-]+\s+-\s+/
    HEARING = /\AConduct a public hearing\b/i
    DECISION = /\A(?:Approve|Adopt)\b/i
    POLICY = /\b(?:amend(?:ing)?\b.{0,80}\bCity Code|directing the City Manager|adopt(?:ing|ion of)|initiating)\b/i
    FEE_WAIVER = /\bwaiving or reimbursing\b/i
    DOLLARS = /\$(\d[\d,]*)(?:\.\d+)?(\s+(?:million|billion))?/i

    # Notes the city appends after the action itself.
    TRAILING_NOTES = %r{\s+(?:Funding|Council Sponsors?|Applicant(?: Request)?|Owner/Applicant):?\s.*\z}m
    LEADING_ACTION = /\A(?:
      (?:Approve|Adopt)\s+an?\s+(?:ordinance|resolution)(?:\s+to)? |
      Conduct\s+a\s+public\s+hearing(?:\s+(?:and|to|on))?
    )\s+/ix
    ADDRESS = /\bproperty locally known(?: as)?\s+(.+?)\s*(?:\(|\z)/i

    attr_reader :number

    def initialize(number:, posting:)
      @number = number.to_i
      @posting = News::Text.plain(posting)
    end

    def listed? = @posting.present? && !@posting.match?(REMOVED)

    def kind
      return "zoning" if @posting.match?(ZONING_CASE)
      return "hearing" if @posting.match?(HEARING)
      return "policy" if @posting.match?(DECISION) && action.match?(POLICY) && !@posting.match?(FEE_WAIVER)

      "money" if largest_amount >= BIG_MONEY
    end

    def title
      text = kind == "zoning" ? zoning_title : action.sub(LEADING_ACTION, "")
      text.upcase_first.truncate(TITLE_LIMIT, separator: " ", omission: "…")
    end

    # The biggest dollar figure the action itself names. It may be a cost, a
    # bond issue or revenue. The funding note is left out: it repeats budgets.
    def largest_amount
      action.scan(DOLLARS).map do |digits, unit|
        scale = { "million" => 1_000_000, "billion" => 1_000_000_000 }.fetch(unit.to_s.strip.downcase, 1)
        digits.delete(",").to_i * scale
      end.max.to_i
    end

    private

    def action
      @action ||= @posting.sub(TRAILING_NOTES, "")
    end

    # "C14-2026-0046 - Howard Plaza - Conduct a public hearing and ..." becomes
    # "Howard Plaza: 3127 East Howard Lane".
    def zoning_title
      name = action.sub(ZONING_CASE, "").split(/\s+-\s+/, 2).first
      address = action[ADDRESS, 1]
      address.nil? || address.include?(name) ? address || name : "#{name}: #{address}"
    end
  end
end
