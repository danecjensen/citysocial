module News
  # Explains an Austin zoning code in plain words: "CS-MU-NP" is general
  # commercial. Only the base district is named; suffixes such as -NP or -CO
  # add conditions and stay in the code. Names follow the labels the city uses
  # in its own Zoning Cases dataset.
  module ZoningCode
    BASE_DISTRICTS = {
      "RR" => "rural residence",
      "I-RR" => "interim rural residence",
      "DR" => "development reserve",
      "LA" => "Lake Austin residence",
      "SF-1" => "single-family, large lot",
      "SF-2" => "single-family, standard lot",
      "SF-3" => "family residence",
      "SF-4A" => "single-family, small lot",
      "SF-5" => "urban family residence",
      "SF-6" => "townhouse and condominium",
      "MF-1" => "multifamily, limited density",
      "MF-2" => "multifamily, low density",
      "MF-3" => "multifamily, medium density",
      "MF-4" => "multifamily, moderate to high density",
      "MF-5" => "multifamily, high density",
      "MF-6" => "multifamily, highest density",
      "MH" => "mobile home",
      "NO" => "neighborhood office",
      "LO" => "limited office",
      "GO" => "general office",
      "LR" => "neighborhood commercial",
      "GR" => "community commercial",
      "CS" => "general commercial",
      "CS-1" => "commercial, liquor sales",
      "CBD" => "central business district",
      "DMU" => "downtown mixed use",
      "W/LO" => "warehouse and limited office",
      "IP" => "industrial park",
      "LI" => "limited industrial",
      "MI" => "major industry",
      "TOD" => "transit-oriented development",
      "PUD" => "planned unit development",
      "P" => "public"
    }.freeze

    # What the dataset holds when a code was never filled in.
    PLACEHOLDERS = %w[0 999 unk unknown n/a none].freeze

    SINGLE_CODE = %r{\A[A-Z0-9/-]+\z}i

    module_function

    # "GR-MU" => "GR-MU (community commercial)". A list of codes, or one that
    # already carries a description, is returned as the city wrote it. Blank
    # and placeholder values return nil.
    def describe(value)
      code = value.to_s.squish
      return if code.blank? || PLACEHOLDERS.include?(code.downcase)

      name = base_name(code)
      name ? "#{code} (#{name})" : code
    end

    def base_name(code)
      return unless code.match?(SINGLE_CODE)

      parts = code.upcase.split("-")
      BASE_DISTRICTS[parts.first(2).join("-")] || BASE_DISTRICTS[parts.first]
    end
  end
end
