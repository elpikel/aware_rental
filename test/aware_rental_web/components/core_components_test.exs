defmodule AwareRentalWeb.CoreComponentsTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest

  alias AwareRentalWeb.CoreComponents

  test "an info flash shows its message on the brand colours with a Polish close button" do
    flash = render_flash(:info, %{"info" => "Hasło ustawione. Zaloguj się."})

    assert LazyHTML.attribute(flash, "id") == ["flash-info"]
    assert LazyHTML.attribute(flash, "role") == ["alert"]
    assert squished_text(flash) == "Hasło ustawione. Zaloguj się."
    assert ["bg-brand-soft", "text-ink"] -- classes(flash) == []
    assert flash |> LazyHTML.query("button") |> LazyHTML.attribute("aria-label") == ["Zamknij"]
  end

  test "an error flash shows its message on the danger colours with a Polish close button" do
    flash = render_flash(:error, %{"error" => "Nieprawidłowy e-mail lub hasło."})

    assert LazyHTML.attribute(flash, "id") == ["flash-error"]
    assert LazyHTML.attribute(flash, "role") == ["alert"]
    assert squished_text(flash) == "Nieprawidłowy e-mail lub hasło."
    assert ["bg-danger-soft", "text-danger"] -- classes(flash) == []
    assert flash |> LazyHTML.query("button") |> LazyHTML.attribute("aria-label") == ["Zamknij"]
  end

  test "a flash of another kind than the one shown renders nothing" do
    flash = render_flash(:info, %{"error" => "Nieprawidłowy e-mail lub hasło."})

    assert Enum.count(flash) == 0
  end

  defp render_flash(kind, flash) do
    assigns = %{kind: kind, flash: flash}

    ~H"""
    <CoreComponents.flash kind={@kind} flash={@flash} />
    """
    |> rendered_to_string()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("[role='alert']")
  end

  defp classes(flash) do
    flash
    |> LazyHTML.attribute("class")
    |> Enum.flat_map(&String.split/1)
  end

  defp squished_text(html) do
    html
    |> LazyHTML.text()
    |> String.split()
    |> Enum.join(" ")
  end
end
