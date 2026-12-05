defmodule AwareRental.Voivodeships do
  @moduledoc false

  @voivodeships [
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

  @slugs Enum.map(@voivodeships, & &1.slug)
  @names_by_slug Map.new(@voivodeships, &{&1.slug, &1.name})
  @path_slugs_by_slug Map.new(@slugs, &{&1, &1 |> Atom.to_string() |> String.replace("_", "-")})
  @slugs_by_path_slug Map.new(@path_slugs_by_slug, fn {slug, path_slug} -> {path_slug, slug} end)

  def all, do: @voivodeships

  def slugs, do: @slugs

  def name(slug) when is_atom(slug), do: Map.fetch!(@names_by_slug, slug)

  def path_slug(slug) when is_atom(slug), do: Map.fetch!(@path_slugs_by_slug, slug)

  def from_path_slug(path_slug) when is_binary(path_slug),
    do: Map.get(@slugs_by_path_slug, path_slug)
end
