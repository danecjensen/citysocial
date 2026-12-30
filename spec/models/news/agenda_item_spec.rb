require "rails_helper"

RSpec.describe News::AgendaItem do
  def item(posting) = described_class.new(number: "7", posting: posting)

  it "sorts items residents can act on into kinds and leaves routine ones out" do
    expect(item("Conduct a public hearing and consider an ordinance annexing land.").kind).to eq("hearing")
    expect(item("C814-2025-0111 - 1404 East Riverside PUD - Approve second reading.").kind).to eq("zoning")
    expect(item("NPA-2026-0021.01 - Rowen Vale - Conduct a public hearing.").kind).to eq("zoning")
    expect(item("Approve a resolution directing the City Manager to prepare reports.").kind).to eq("policy")
    expect(item("Approve adoption of the Rain to River Strategic Plan.").kind).to eq("policy")
    expect(item("Approve the minutes of the regular meeting of November 19, 2026.").kind).to be_nil
    expect(item("Approve an ordinance waiving or reimbursing certain fees and amending City Code.").kind).to be_nil
  end

  it "flags big dollar amounts in the action but not in the funding note" do
    big = item("Authorize a contract in the amount of $10,000,000.")

    expect(big).to have_attributes(kind: "money", largest_amount: 10_000_000)
    expect(item("Authorize bonds of $1.35 billion for the project.").kind).to eq("money")
    expect(item("Authorize a contract for $9,999,999. Funding: $80,000,000 is available.").kind).to be_nil
  end

  it "shortens the city's wording to the action" do
    title = item("Approve an ordinance to amend City Code § 2-1-146. Funding: None. Council Sponsors: Example.").title

    expect(title).to eq("Amend City Code § 2-1-146.")
    expect(item("Approve a resolution directing #{'the City Manager to act ' * 40}").title.length).to be <= 220
  end

  it "names a zoning case by its project and address, including addresses with periods" do
    zoning = "Conduct a public hearing and approve an ordinance by rezoning property locally known as"

    expect(item("C14-2026-0005 - Corner Store - #{zoning} 4503 East Martin Luther King Jr. Boulevard (Creek).").title)
      .to eq("Corner Store: 4503 East Martin Luther King Jr. Boulevard")
    expect(item("C14-2026-0057 - 3601 Davis Lane - #{zoning} 3601 Davis Lane (Creek Watershed).").title)
      .to eq("3601 Davis Lane")
    expect(item("C14-2026-0099 - Rowen Vale - Conduct a public hearing.").title).to eq("Rowen Vale")
  end

  it "does not list items the city removed" do
    expect(item("This item has been removed. Line intentionally left blank.")).not_to be_listed
    expect(item("")).not_to be_listed
  end
end
