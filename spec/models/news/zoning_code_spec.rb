require "rails_helper"

RSpec.describe News::ZoningCode do
  it "names the base district and keeps the city's code" do
    expect(described_class.describe("CS-MU-NP")).to eq("CS-MU-NP (general commercial)")
    expect(described_class.describe("SF-3-NP")).to eq("SF-3-NP (family residence)")
    expect(described_class.describe("W/LO")).to eq("W/LO (warehouse and limited office)")
  end

  it "does not confuse CS-1 with CS" do
    expect(described_class.describe("CS-1-NP")).to eq("CS-1-NP (commercial, liquor sales)")
  end

  it "leaves lists, described codes and unknown codes as the city wrote them" do
    ["CS-CO, I-RR", "SF-3-NP, family residence - neighborhood plan", "NBG-NP"].each do |value|
      expect(described_class.describe(value)).to eq(value)
    end
  end

  it "drops blanks and placeholders" do
    expect([nil, " ", "0", "999", "unk"].map { |value| described_class.describe(value) }).to all(be_nil)
  end
end
