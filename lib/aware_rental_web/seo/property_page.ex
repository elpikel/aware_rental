defmodule AwareRentalWeb.SEO.PropertyPage do
  @moduledoc """
  The metadata of a Property page: its title and description from the
  Property's figures, its slugged canonical address, its main photo for social
  previews and its schema.org listing as structured data.
  """

  alias AwareRental.Measures
  alias AwareRental.Owners.Owner
  alias AwareRental.Properties.Property
  alias AwareRental.Storage
  alias AwareRental.Voivodeships
  alias AwareRentalWeb.PropertyComponents
  alias AwareRentalWeb.SEO

  def seo(%Property{owner: %Owner{}} = property) do
    canonical_path = PropertyComponents.property_path(property)

    SEO.page(%{
      title: "#{property.name} – #{property.town}",
      description: description(property),
      canonical_path: canonical_path,
      image_url: main_photo_url(property),
      json_ld: listing(property, SEO.absolute_url(canonical_path))
    })
  end

  defp description(%Property{} = property) do
    Enum.join(
      [
        PropertyComponents.status_label(property.status) <> ".",
        "#{plain_square_metres(property.total_area_m2)} w #{property.town}, woj. #{Voivodeships.name(property.voivodeship)}.",
        availability(property.available_area_m2),
        "Napisz bezpośrednio do właściciela."
      ],
      " "
    )
  end

  defp availability(nil), do: "Dostępność na zapytanie."
  defp availability(square_metres), do: "Dostępne: #{plain_square_metres(square_metres)}."

  defp plain_square_metres(square_metres) do
    square_metres
    |> Measures.square_metres()
    |> String.replace(" ", " ")
  end

  defp main_photo_url(property) do
    case PropertyComponents.main_photo(property) do
      nil -> nil
      photo -> photo_url(photo)
    end
  end

  defp photo_url(photo), do: SEO.absolute_url(Storage.url(photo.storage_key))

  defp listing(%Property{} = property, url) do
    compact(%{
      "@context" => "https://schema.org",
      "@type" => "RealEstateListing",
      "name" => property.name,
      "description" => property.summary || property.description,
      "url" => url,
      "datePosted" => date_posted(property.published_at),
      "image" => photo_urls(property.photos),
      "about" => place(property),
      "offers" => offer(property.base_rent_eur_m2),
      "provider" => %{"@type" => "Organization", "name" => property.owner.name}
    })
  end

  defp place(%Property{} = property) do
    compact(%{
      "@type" => "Place",
      "name" => property.name,
      "address" =>
        compact(%{
          "@type" => "PostalAddress",
          "streetAddress" => property.address,
          "addressLocality" => property.town,
          "addressRegion" => Voivodeships.name(property.voivodeship),
          "addressCountry" => "PL"
        }),
      "geo" => geo(property.latitude, property.longitude),
      "floorSize" => floor_size(property.total_area_m2)
    })
  end

  defp geo(latitude, longitude) when is_number(latitude) and is_number(longitude),
    do: %{"@type" => "GeoCoordinates", "latitude" => latitude, "longitude" => longitude}

  defp geo(_latitude, _longitude), do: nil

  defp floor_size(nil), do: nil

  defp floor_size(square_metres),
    do: %{"@type" => "QuantitativeValue", "value" => square_metres, "unitCode" => "MTK"}

  defp offer(nil), do: nil

  defp offer(%Decimal{} = rent) do
    %{
      "@type" => "Offer",
      "priceSpecification" => %{
        "@type" => "UnitPriceSpecification",
        "price" => rent |> Decimal.normalize() |> Decimal.to_string(:normal),
        "priceCurrency" => "EUR",
        "unitCode" => "MTK",
        "billingDuration" => "P1M"
      }
    }
  end

  defp date_posted(nil), do: nil

  defp date_posted(%DateTime{} = published_at),
    do: published_at |> DateTime.to_date() |> Date.to_iso8601()

  defp photo_urls([]), do: nil
  defp photo_urls(photos), do: Enum.map(photos, &photo_url/1)

  defp compact(map), do: map |> Enum.reject(fn {_key, value} -> is_nil(value) end) |> Map.new()
end
