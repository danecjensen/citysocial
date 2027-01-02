require "rails_helper"

RSpec.describe PlatformCore::Conversations do
  let(:subject_record) { described_class::Subject.new(key: "news.story:1", title: "Headline", path: "/news/s/1") }

  # The provider is process-global (feed registers at boot), so put it back.
  around do |example|
    saved = described_class.provider
    example.run
    described_class.instance_variable_set(:@provider, saved)
  end

  it "builds the registered component with the subject and the resident" do
    described_class.register(module_key: "spec") { |subject, user| [subject.key, subject.module_key, user] }

    expect(described_class.component(subject_record, :resident)).to eq(["news.story:1", "news", :resident])
  end

  it "returns nothing when no module offers conversations" do
    described_class.instance_variable_set(:@provider, nil)

    expect(described_class.component(subject_record, nil)).to be_nil
  end

  it "refuses a registration without a component block" do
    expect { described_class.register(module_key: "spec") }.to raise_error(ArgumentError)
  end
end
