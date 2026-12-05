defmodule AwareRental.ValidationsTest do
  use ExUnit.Case, async: true

  import AwareRental.DataCase, only: [errors_on: 1]
  import Ecto.Changeset

  alias AwareRental.Validations

  @types %{name: :string, notes: :string, email: :string, phone: :string, area: :integer}

  test "plain text within the limit is accepted" do
    changeset =
      %{name: "Anna Nowak-Kowalska, Sp. z o.o. ąęłńóśźż"}
      |> form_changeset()
      |> Validations.validate_text([:name], max: 160)

    assert changeset.valid?
  end

  test "text with a line break, tab or zero-width character is rejected" do
    for text <- ["Anna\r\nBcc: x@y.z", "Anna\nNowak", "Anna\tNowak", "Anna​Nowak"] do
      changeset =
        %{name: text}
        |> form_changeset()
        |> Validations.validate_text([:name], max: 160)

      assert errors_on(changeset) == %{name: ["Usuń niedozwolone znaki"]}
    end
  end

  test "a phone of digits, spaces, plus, dashes and brackets is accepted" do
    changeset =
      %{phone: "+48 (22) 600-100-200"}
      |> form_changeset()
      |> Validations.validate_phone(:phone)

    assert changeset.valid?
  end

  test "a phone with letters, fewer than 7 or more than 20 characters is rejected" do
    for phone <- ["600 abc 200", "600 10", String.duplicate("1", 21)] do
      changeset =
        %{phone: phone}
        |> form_changeset()
        |> Validations.validate_phone(:phone)

      assert errors_on(changeset) == %{phone: ["Podaj numer telefonu, np. +48 600 100 200"]}
    end
  end

  test "a phone with fewer than 7 digits is rejected even when long enough" do
    for phone <- ["-------", "+48 (60) 01", "( ) - + ( )"] do
      changeset =
        %{phone: phone}
        |> form_changeset()
        |> Validations.validate_phone(:phone)

      assert errors_on(changeset) == %{phone: ["Podaj numer telefonu, np. +48 600 100 200"]}
    end
  end

  test "a phone with exactly 7 digits is accepted" do
    changeset =
      %{phone: "600-10-20"}
      |> form_changeset()
      |> Validations.validate_phone(:phone)

    assert changeset.valid?
  end

  test "text longer than the limit is rejected" do
    changeset =
      %{name: String.duplicate("a", 11)}
      |> form_changeset()
      |> Validations.validate_text([:name], max: 10)

    assert errors_on(changeset) == %{name: ["Najwyżej 10 znaków"]}
  end

  test "multiline text accepts line breaks" do
    changeset =
      %{notes: "Rampa\r\nDoki\nBiuro"}
      |> form_changeset()
      |> Validations.validate_multiline_text(:notes, max: 2000)

    assert changeset.valid?
  end

  test "multiline text rejects tabs and zero-width characters" do
    for text <- ["Rampa\tDoki", "Rampa​Doki", "Rampa\u0000"] do
      changeset =
        %{notes: text}
        |> form_changeset()
        |> Validations.validate_multiline_text(:notes, max: 2000)

      assert errors_on(changeset) == %{notes: ["Usuń niedozwolone znaki"]}
    end
  end

  test "multiline text longer than the limit is rejected" do
    changeset =
      %{notes: String.duplicate("a", 2001)}
      |> form_changeset()
      |> Validations.validate_multiline_text(:notes, max: 2000)

    assert errors_on(changeset) == %{notes: ["Najwyżej 2000 znaków"]}
  end

  test "an email address is accepted, including plus tags and subdomains" do
    for email <- ["anna.nowak@firma.pl", "anna+najem@firma.pl", "anna@biuro.waw.firma.com.pl"] do
      changeset =
        %{email: email}
        |> form_changeset()
        |> Validations.validate_email(:email)

      assert changeset.valid?
    end
  end

  test "an email without an at sign or domain, or with whitespace or control characters, is rejected" do
    for email <- [
          "anna-firma.pl",
          "anna@firma",
          "anna @firma.pl",
          "anna@firma.pl\r\nBcc: x@y.z",
          "anna​@firma.pl"
        ] do
      changeset =
        %{email: email}
        |> form_changeset()
        |> Validations.validate_email(:email)

      assert errors_on(changeset) == %{email: ["Podaj adres e-mail, np. jan@firma.pl"]}
    end
  end

  test "an email with a display name, a list separator, quotes, brackets or a space is rejected" do
    for email <- [
          "x<victim@a.b>",
          "a,b@c.d",
          "a;b@c.d",
          "\"a\"@b.pl",
          "anna(x)@firma.pl",
          "anna@fir ma.pl",
          "anna@firma.pl>",
          "anna@firma,pl.com"
        ] do
      changeset =
        %{email: email}
        |> form_changeset()
        |> Validations.validate_email(:email)

      assert errors_on(changeset) == %{email: ["Podaj adres e-mail, np. jan@firma.pl"]}
    end
  end

  test "an email whose domain has an empty label is rejected" do
    for email <- ["a@.b.c", "a@b..c", "a@b.c.", "anna@.firma.pl", "anna@firma.pl."] do
      changeset =
        %{email: email}
        |> form_changeset()
        |> Validations.validate_email(:email)

      assert errors_on(changeset) == %{email: ["Podaj adres e-mail, np. jan@firma.pl"]}
    end
  end

  test "an email with digits, hyphens, underscores, percent signs, plus tags and subdomains is accepted" do
    for email <- [
          "anna_nowak%dzial+najem-2@biuro-1.firma24.com.pl",
          "a.b@c-d.e.pl",
          "123@456.pl"
        ] do
      changeset =
        %{email: email}
        |> form_changeset()
        |> Validations.validate_email(:email)

      assert changeset.valid?
    end
  end

  test "an email starting with a hyphen is accepted" do
    changeset =
      %{email: "-x@a.pl"}
      |> form_changeset()
      |> Validations.validate_email(:email)

    assert changeset.valid?
  end

  test "an email with a shell metacharacter is rejected" do
    for email <- [
          "a`id`@firma.pl",
          "a$(id)@firma.pl",
          "a$HOME@firma.pl",
          "a&&id@firma.pl",
          "a|id@firma.pl",
          "a'b@firma.pl",
          "a!b@firma.pl",
          "a*b@firma.pl",
          "a?b@firma.pl",
          "a~b@firma.pl",
          "a#b@firma.pl",
          "a=b@firma.pl",
          "a/b@firma.pl",
          "a\\b@firma.pl",
          "a{b}@firma.pl",
          "anna@firma.pl&&id",
          "anna@fir$ma.pl"
        ] do
      changeset =
        %{email: email}
        |> form_changeset()
        |> Validations.validate_email(:email)

      assert errors_on(changeset) == %{email: ["Podaj adres e-mail, np. jan@firma.pl"]}
    end
  end

  test "an email with non-ASCII letters or a top-level domain shorter than two letters is rejected" do
    for email <- ["żaneta@firma.pl", "anna@firmą.pl", "anna@firma.p", "anna@firma.p1"] do
      changeset =
        %{email: email}
        |> form_changeset()
        |> Validations.validate_email(:email)

      assert errors_on(changeset) == %{email: ["Podaj adres e-mail, np. jan@firma.pl"]}
    end
  end

  test "an email longer than 160 characters is rejected" do
    changeset =
      %{email: String.duplicate("a", 152) <> "@firma.pl"}
      |> form_changeset()
      |> Validations.validate_email(:email)

    assert errors_on(changeset) == %{email: ["Najwyżej 160 znaków"]}
  end

  test "text is trimmed" do
    changeset =
      %{name: "  Anna Nowak "}
      |> form_changeset()
      |> Validations.trim_text([:name])

    assert get_change(changeset, :name) == "Anna Nowak"
  end

  test "a missing required field has the Polish message" do
    changeset =
      %{}
      |> form_changeset()
      |> Validations.validate_required_fields([:name])

    assert errors_on(changeset) == %{name: ["Uzupełnij to pole"]}
  end

  test "an area must be above zero and at most ten million square metres" do
    assert errors_on(area_changeset(0)) == %{area: ["Podaj powierzchnię większą od zera"]}
    assert errors_on(area_changeset(10_000_001)) == %{area: ["Ta powierzchnia jest zbyt duża"]}
    assert area_changeset(10_000_000).valid?
    assert area_changeset(1).valid?
  end

  test "an area allowed to be zero must be at least zero and at most ten million square metres" do
    assert errors_on(area_changeset(-1, allow_zero: true)) == %{
             area: ["Podaj powierzchnię nie mniejszą od zera"]
           }

    assert errors_on(area_changeset(10_000_001, allow_zero: true)) == %{
             area: ["Ta powierzchnia jest zbyt duża"]
           }

    assert area_changeset(0, allow_zero: true).valid?
  end

  test "control characters are stripped from text" do
    assert Validations.strip_control_characters("Park\r\nBcc: x@y.z\u200B Logistyczny") ==
             "ParkBcc: x@y.z Logistyczny"
  end

  test "a value that cannot be cast has the Polish message" do
    changeset =
      cast({%{}, @types}, %{area: "dużo"}, [:area], message: &Validations.invalid_value_message/2)

    assert errors_on(changeset) == %{area: ["Nieprawidłowa wartość"]}
  end

  defp form_changeset(attrs), do: cast({%{}, @types}, attrs, Map.keys(@types))

  defp area_changeset(area, options \\ []) do
    %{area: area}
    |> form_changeset()
    |> Validations.validate_area(:area, options)
  end
end
