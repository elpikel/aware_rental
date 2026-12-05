defmodule AwareRental.PropertiesFixtures do
  @moduledoc """
  Test helpers for creating Owners and Properties through the
  `AwareRental.Properties` context.
  """

  alias AwareRental.Accounts.Scope
  alias AwareRental.Owners.Owner
  alias AwareRental.Properties
  alias AwareRental.Repo

  def owner_fixture(attrs \\ %{}) do
    attrs = Enum.into(attrs, %{name: "Owner #{System.unique_integer([:positive])}"})

    %Owner{}
    |> Owner.changeset(attrs)
    |> Repo.insert!()
  end

  def property_fixture(attrs \\ %{}) do
    {owner, attrs} = attrs |> Map.new() |> Map.pop_lazy(:owner, fn -> owner_fixture() end)

    attrs =
      Enum.into(attrs, %{
        name: "Property #{System.unique_integer([:positive])}",
        town: "Warszawa",
        voivodeship: :mazowieckie,
        status: :available,
        total_area_m2: 12_000,
        available_area_m2: 3_000,
        latitude: 52.23,
        longitude: 21.01
      })

    {:ok, property} = Properties.create_published_property(owner, attrs)
    property
  end

  def draft_property_fixture(attrs \\ %{}) do
    {owner, attrs} = attrs |> Map.new() |> Map.pop_lazy(:owner, fn -> owner_fixture() end)
    attrs = Enum.into(attrs, %{name: "Draft #{System.unique_integer([:positive])}"})

    {:ok, property} = Properties.save_draft(%Scope{owner: owner}, attrs)
    property
  end

  def unit_fixture(attrs \\ %{}) do
    {property, attrs} =
      attrs |> Map.new() |> Map.pop_lazy(:property, fn -> property_fixture() end)

    attrs = Enum.into(attrs, %{area_m2: 1_000, status: :available})
    owner_scope = %Scope{owner: %Owner{id: property.owner_id}}

    {:ok, unit} = Properties.create_unit(owner_scope, property.id, attrs)
    unit
  end
end
