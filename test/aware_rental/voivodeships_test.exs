defmodule AwareRental.VoivodeshipsTest do
  use ExUnit.Case, async: true

  alias AwareRental.Voivodeships

  test "the 16 Voivodeships come in their fixed order" do
    assert Voivodeships.slugs() == [
             :dolnoslaskie,
             :kujawsko_pomorskie,
             :lubelskie,
             :lubuskie,
             :lodzkie,
             :malopolskie,
             :mazowieckie,
             :opolskie,
             :podkarpackie,
             :podlaskie,
             :pomorskie,
             :slaskie,
             :swietokrzyskie,
             :warminsko_mazurskie,
             :wielkopolskie,
             :zachodniopomorskie
           ]
  end

  test "each Voivodeship has its Polish name" do
    assert Enum.map(Voivodeships.slugs(), &Voivodeships.name/1) == [
             "dolnośląskie",
             "kujawsko-pomorskie",
             "lubelskie",
             "lubuskie",
             "łódzkie",
             "małopolskie",
             "mazowieckie",
             "opolskie",
             "podkarpackie",
             "podlaskie",
             "pomorskie",
             "śląskie",
             "świętokrzyskie",
             "warmińsko-mazurskie",
             "wielkopolskie",
             "zachodniopomorskie"
           ]
  end

  test "all Voivodeships come with their slug and Polish name in their fixed order" do
    assert Voivodeships.all() == [
             %{slug: :dolnoslaskie, name: "dolnośląskie"},
             %{slug: :kujawsko_pomorskie, name: "kujawsko-pomorskie"},
             %{slug: :lubelskie, name: "lubelskie"},
             %{slug: :lubuskie, name: "lubuskie"},
             %{slug: :lodzkie, name: "łódzkie"},
             %{slug: :malopolskie, name: "małopolskie"},
             %{slug: :mazowieckie, name: "mazowieckie"},
             %{slug: :opolskie, name: "opolskie"},
             %{slug: :podkarpackie, name: "podkarpackie"},
             %{slug: :podlaskie, name: "podlaskie"},
             %{slug: :pomorskie, name: "pomorskie"},
             %{slug: :slaskie, name: "śląskie"},
             %{slug: :swietokrzyskie, name: "świętokrzyskie"},
             %{slug: :warminsko_mazurskie, name: "warmińsko-mazurskie"},
             %{slug: :wielkopolskie, name: "wielkopolskie"},
             %{slug: :zachodniopomorskie, name: "zachodniopomorskie"}
           ]
  end

  test "a Voivodeship's address segment writes it with hyphens and reads back only that form" do
    assert Voivodeships.path_slug(:kujawsko_pomorskie) == "kujawsko-pomorskie"
    assert Voivodeships.path_slug(:warminsko_mazurskie) == "warminsko-mazurskie"
    assert Voivodeships.path_slug(:mazowieckie) == "mazowieckie"

    for slug <- Voivodeships.slugs() do
      assert slug |> Voivodeships.path_slug() |> Voivodeships.from_path_slug() == slug
    end

    for unknown <- ["kujawsko_pomorskie", "Mazowieckie", "mazowsze", "", "nationwide"] do
      assert Voivodeships.from_path_slug(unknown) == nil
    end
  end
end
