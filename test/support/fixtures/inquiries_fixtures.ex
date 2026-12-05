defmodule AwareRental.InquiriesFixtures do
  @moduledoc """
  Test helpers for Inquiries and the attrs a Tenant sends with an Inquiry form.
  """

  alias AwareRental.Inquiries
  alias AwareRental.Repo

  def inquiry_fixture(property, status \\ :new) do
    {:ok, inquiry} = Inquiries.create_inquiry(property, valid_inquiry_attrs(), panel_options())

    inquiry
    |> Ecto.Changeset.change(status: status)
    |> Repo.update!()
  end

  def panel_options, do: %{panel_url: "http://localhost:4002/panel/zapytania"}

  def valid_inquiry_attrs(attrs \\ %{}) do
    Enum.into(attrs, %{
      "kind" => "message",
      "name" => "Anna Nowak",
      "company" => "Logistyka #{System.unique_integer([:positive])} Sp. z o.o.",
      "email" => "anna.nowak#{System.unique_integer([:positive])}@firma.pl",
      "area_needed_m2" => "2380",
      "move_in" => "within_6_months",
      "advisor_email" => ""
    })
  end
end
