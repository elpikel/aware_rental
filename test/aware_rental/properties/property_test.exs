defmodule AwareRental.Properties.PropertyTest do
  use ExUnit.Case, async: true

  alias AwareRental.Properties.Property

  test "a slug is the id and the name in lowercase ASCII with Polish letters transliterated" do
    assert Property.slug(%Property{id: 12, name: "Zażółć Gęślą Jaźń ŁÓDŹ"}) ==
             "12-zazolc-gesla-jazn-lodz"
  end

  test "every other run of punctuation, spaces or emoji in the name becomes one hyphen, trimmed at both ends" do
    assert Property.slug(%Property{id: 7, name: "  Park -- Pruszków VI! (hala B) "}) ==
             "7-park-pruszkow-vi-hala-b"

    assert Property.slug(%Property{id: 7, name: "🚚 Hala 🚚 Café"}) == "7-hala-caf"
  end

  test "a slug is at most 80 characters and never ends with a hyphen" do
    slug = Property.slug(%Property{id: 123_456, name: String.duplicate("magazyn ", 20)})

    assert String.length(slug) <= 80

    assert slug ==
             "123456-" <>
               String.trim_trailing(String.slice(String.duplicate("magazyn-", 20), 0, 73), "-")

    refute String.ends_with?(slug, "-")
  end

  test "a name with nothing to write in an address gives a slug of just the id" do
    assert Property.slug(%Property{id: 5, name: "!!! 🚚 ???"}) == "5"
    assert Property.slug(%Property{id: 5, name: ""}) == "5"
    assert Property.slug(%Property{id: 5, name: nil}) == "5"
  end

  test "the id is read from the leading number of a slug" do
    assert Property.id_from_slug("12-park-pruszkow") == 12
    assert Property.id_from_slug("12") == 12
    assert Property.id_from_slug("12-") == 12
  end

  test "a slug without a leading id, or with one too long to be stored, has no id" do
    for slug <- ["park-12", "12park", "", "-12", "+12", "99999999999999999999-park"] do
      assert Property.id_from_slug(slug) == nil
    end
  end
end
