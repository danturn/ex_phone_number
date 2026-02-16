defmodule ExPhoneNumber.UtilitiesTest do
  use ExSpec, async: true

  import ExPhoneNumber.Utilities

  describe "matches_entirely?/2" do
    context "with compiled regex" do
      it "returns true for a full match" do
        assert matches_entirely?(~r/\d{3}/, "123")
      end

      it "returns false for a partial match" do
        refute matches_entirely?(~r/\d{3}/, "1234")
      end

      it "returns false for a prefix-only match" do
        refute matches_entirely?(~r/\d{3}/, "123abc")
      end

      it "returns false for a suffix-only match" do
        refute matches_entirely?(~r/\d{3}/, "abc123")
      end

      it "returns false for no match" do
        refute matches_entirely?(~r/\d{3}/, "abc")
      end

      it "returns false for empty string against non-empty pattern" do
        refute matches_entirely?(~r/\d+/, "")
      end

      it "returns true for empty pattern against empty string" do
        assert matches_entirely?(~r//, "")
      end

      it "handles alternation patterns" do
        regex = ~r/abc|def/
        assert matches_entirely?(regex, "abc")
        assert matches_entirely?(regex, "def")
        refute matches_entirely?(regex, "abcdef")
        refute matches_entirely?(regex, "ab")
      end

      it "handles complex phone number patterns" do
        regex = ~r/[1-357-9]\d{9}|[18]\d{8}|8\d{6}/
        assert matches_entirely?(regex, "2012345678")
        assert matches_entirely?(regex, "100000000")
        refute matches_entirely?(regex, "2012345678x")
        refute matches_entirely?(regex, "20")
      end
    end

    context "with nil pattern" do
      it "returns false" do
        refute matches_entirely?(nil, "123")
      end
    end

    context "with string pattern (backwards compatibility)" do
      it "compiles and matches" do
        assert matches_entirely?("\\d{3}", "123")
      end

      it "compiles and rejects partial match" do
        refute matches_entirely?("\\d{3}", "1234")
      end
    end
  end

  describe "is_number_matching_description?/2" do
    alias ExPhoneNumber.Metadata.PhoneNumberDescription
    alias ExPhoneNumber.Constants.Values

    context "with valid description" do
      it "matches a valid number" do
        description = %PhoneNumberDescription{
          national_number_pattern: "[2-9]\\d{9}",
          possible_lengths: [10]
        }

        assert is_number_matching_description?("2025551234", description)
      end

      it "rejects an invalid number" do
        description = %PhoneNumberDescription{
          national_number_pattern: "[2-9]\\d{9}",
          possible_lengths: [10]
        }

        refute is_number_matching_description?("1025551234", description)
      end
    end

    context "with default pattern" do
      it "returns false" do
        description = %PhoneNumberDescription{
          national_number_pattern: Values.description_default_pattern(),
          possible_lengths: [10]
        }

        refute is_number_matching_description?("2025551234", description)
      end
    end

    context "with default possible_lengths" do
      it "returns false" do
        description = %PhoneNumberDescription{
          national_number_pattern: "[2-9]\\d{9}",
          possible_lengths: Values.description_default_length()
        }

        refute is_number_matching_description?("2025551234", description)
      end
    end
  end

  describe "end-to-end performance" do
    it "parse + validate + format completes quickly without regex recompilation" do
      # Before the fix, matches_entirely? recompiled regexes on every call,
      # making each parse+validate+format cycle take ~19ms.
      # After the fix, compiled regexes are used directly.
      numbers = [
        {"+44 7911 123456", "GB"},
        {"+1 202 555 0123", "US"},
        {"+49 30 123456", "DE"},
        {"+33 1 23 45 67 89", "FR"},
        {"+61 2 1234 5678", "AU"}
      ]

      {time_us, _} =
        :timer.tc(fn ->
          for _ <- 1..200, {number, region} <- numbers do
            case ExPhoneNumber.parse(number, region) do
              {:ok, phone} ->
                ExPhoneNumber.is_valid_number?(phone)
                ExPhoneNumber.format(phone, :e164)

              _ ->
                :skip
            end
          end
        end)

      # 1000 full parse+validate+format cycles should complete in under 2 seconds
      assert time_us < 2_000_000,
             "1000 phone operations took #{div(time_us, 1000)}ms, expected < 2000ms"
    end
  end
end
