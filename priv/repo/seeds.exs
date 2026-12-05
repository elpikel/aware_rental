# Seeds example Owners, Properties, their Units and one Owner sign-in for local development.
# Run it with:
#
#     mix run priv/repo/seeds.exs
#
# Running it again adds nothing: existing Owners, Properties, Units and users are skipped.

unless Application.get_env(:aware_rental, :seed_examples) == true do
  raise "Seeding example data is disabled here: set `config :aware_rental, :seed_examples, true` " <>
          "(only config/dev.exs and config/test.exs do). Never seed production."
end

import Ecto.Query

alias AwareRental.Accounts
alias AwareRental.Accounts.User
alias AwareRental.Owners.Owner
alias AwareRental.Properties
alias AwareRental.Properties.Property
alias AwareRental.Properties.Unit
alias AwareRental.Repo

{example_properties, _bindings} =
  __DIR__
  |> Path.join("seeds/properties.exs")
  |> Code.eval_file()

find_or_create_owner = fn owner_name ->
  case Repo.get_by(Owner, name: owner_name) do
    nil -> %Owner{} |> Owner.changeset(%{name: owner_name}) |> Repo.insert!()
    owner -> owner
  end
end

find_or_create_property = fn owner, property_attrs ->
  Property
  |> from(as: :property)
  |> where([property: property], property.owner_id == ^owner.id)
  |> where([property: property], property.name == ^property_attrs.name)
  |> Repo.one()
  |> case do
    nil ->
      {:ok, property} = Properties.create_published_property(owner, property_attrs)
      property

    property ->
      property
  end
end

add_units_once = fn property, units_attrs ->
  has_units? =
    Unit
    |> from(as: :unit)
    |> where([unit: unit], unit.property_id == ^property.id)
    |> Repo.exists?()

  if units_attrs != [] and not has_units? do
    {:ok, _units} = Properties.replace_property_units(property, units_attrs)
  end
end

example_properties
|> Enum.group_by(& &1.owner)
|> Enum.each(fn {owner_name, owner_properties} ->
  owner = find_or_create_owner.(owner_name)

  Enum.each(owner_properties, fn property_attrs ->
    {units_attrs, property_attrs} = Map.pop(property_attrs, :units, [])
    property = find_or_create_property.(owner, Map.delete(property_attrs, :owner))
    add_units_once.(property, units_attrs)
  end)
end)

# A demo sign-in to the Owner panel, for local development only. Never create it in production.
demo_email = "panel@awarerental.example"
demo_password = "panel-demo-haslo-1"

if is_nil(Accounts.get_user_by_email(demo_email)) do
  %User{
    owner_id: find_or_create_owner.("Panattoni").id,
    email: demo_email,
    name: "Konto demonstracyjne",
    phone: "+48 600 100 200"
  }
  |> User.password_changeset(%{password: demo_password, password_confirmation: demo_password})
  |> Ecto.Changeset.put_change(:approved_at, DateTime.utc_now(:second))
  |> Repo.insert!()
end
