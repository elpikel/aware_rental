defmodule AwareRental.SpaceRequestsFixtures do
  @moduledoc """
  Test helpers for the attrs a Tenant sends with the Space Request form.
  """

  def valid_space_request_attrs(attrs \\ %{}) do
    Enum.into(attrs, %{
      "voivodeship" => "",
      "area_min_m2" => "5000",
      "area_max_m2" => "",
      "office_area_m2" => "",
      "move_in" => "now",
      "lease_length" => "undecided",
      "property_type" => "",
      "min_clear_height_m" => "",
      "cold_storage" => "false",
      "heating" => "false",
      "food_grade" => "false",
      "high_power" => "false",
      "loading_docks" => "false",
      "other_requirements" => "",
      "name" => "Anna Nowak",
      "company" => "Logistyka #{System.unique_integer([:positive])} Sp. z o.o.",
      "email" => "anna.nowak#{System.unique_integer([:positive])}@firma.pl",
      "phone" => "+48 600 100 200",
      "advisor_email" => "",
      "show_company" => "true"
    })
  end
end
