require "rails_helper"

RSpec.describe IndefiniteArticle do
  describe ".for" do
    it "uses 'an' before words that start with a vowel letter" do
      expect(described_class.for("Exceptional")).to eq("an")
      expect(described_class.for("Ability")).to eq("an")
      expect(described_class.for("Assignment")).to eq("an")
      expect(described_class.for("agree")).to eq("an")
    end

    it "uses 'a' before words that start with a consonant letter" do
      expect(described_class.for("Strong")).to eq("a")
      expect(described_class.for("Mis-aligned")).to eq("a")
      expect(described_class.for("Concerning")).to eq("a")
      expect(described_class.for("Product Manager")).to eq("a")
      expect(described_class.for("N/A")).to eq("a")
    end

    it "handles common exceptions where the sound differs from the spelling" do
      expect(described_class.for("hour")).to eq("an")
      expect(described_class.for("Honorable conduct")).to eq("an")
      expect(described_class.for("user")).to eq("a")
      expect(described_class.for("unicorn")).to eq("a")
      expect(described_class.for("one-time task")).to eq("a")
    end

    it "capitalizes the article when asked, for sentence starts" do
      expect(described_class.for("Exceptional", capitalize: true)).to eq("An")
      expect(described_class.for("Strong", capitalize: true)).to eq("A")
    end

    it "ignores leading punctuation and whitespace" do
      expect(described_class.for("  \"Exceptional\"")).to eq("an")
      expect(described_class.for("(Strong)")).to eq("a")
    end

    it "defaults to 'a' for blank input" do
      expect(described_class.for(nil)).to eq("a")
      expect(described_class.for("")).to eq("a")
    end
  end
end
