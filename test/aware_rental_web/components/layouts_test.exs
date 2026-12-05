defmodule AwareRentalWeb.LayoutsTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest

  alias AwareRental.Accounts.Scope
  alias AwareRental.Accounts.User
  alias AwareRental.Owners.Owner
  alias AwareRentalWeb.Layouts

  test "the logo links to the Search screen" do
    header = render_app_header(nil)

    logo_link = LazyHTML.query(header, "#logo-link")

    assert LazyHTML.attribute(logo_link, "href") == ["/"]
    assert LazyHTML.text(logo_link) =~ "AwareRental"
  end

  test "the menu shows Szukaj powierzchni linking to the Search screen" do
    header = render_app_header(nil)

    nav_search = LazyHTML.query(header, "nav[aria-label='Menu główne'] #nav-search")

    assert LazyHTML.attribute(nav_search, "href") == ["/"]
    assert LazyHTML.text(nav_search) =~ "Szukaj powierzchni"
  end

  test "the menu shows Zgłoś zapotrzebowanie linking to the Space Request form" do
    header = render_app_header(nil)

    nav_space_request =
      LazyHTML.query(header, "nav[aria-label='Menu główne'] #nav-space-request")

    assert LazyHTML.attribute(nav_space_request, "href") == ["/zapotrzebowanie"]
    assert LazyHTML.text(nav_space_request) =~ "Zgłoś zapotrzebowanie"
  end

  test "the menu shows Dla właścicieli linking to the page for owners" do
    header = render_app_header(nil)

    nav_for_owners = LazyHTML.query(header, "nav[aria-label='Menu główne'] #nav-for-owners")

    assert LazyHTML.attribute(nav_for_owners, "href") == ["/dla-wlascicieli"]
    assert squished_text(nav_for_owners) == "Dla właścicieli"
  end

  test "the menu has exactly the Search screen, the page for owners, and the Space Request form links, in that order" do
    header = render_app_header(nil)

    nav_links = LazyHTML.query(header, "nav[aria-label='Menu główne'] #main-menu-links a")

    assert LazyHTML.attribute(nav_links, "id") == [
             "nav-search",
             "nav-for-owners",
             "nav-space-request"
           ]

    assert LazyHTML.attribute(nav_links, "href") == [
             "/",
             "/dla-wlascicieli",
             "/zapotrzebowanie"
           ]
  end

  test "signed out, the header links nowhere but the menu pages and the Owner sign-in" do
    header = render_app_header(nil)

    hrefs = header |> LazyHTML.query("a") |> LazyHTML.attribute("href")

    assert Enum.uniq(hrefs) == [
             "/",
             "/dla-wlascicieli",
             "/zapotrzebowanie",
             "/logowanie"
           ]
  end

  test "signed out, the menu offers Logowanie właściciela and no panel or sign-out link" do
    header = render_app_header(nil)

    account_links = LazyHTML.query(header, "nav#main-nav #account-links a")

    assert LazyHTML.attribute(account_links, "id") == ["owner-login-link"]
    assert LazyHTML.attribute(account_links, "href") == ["/logowanie"]
    assert squished_text(account_links) == "Logowanie właściciela"
  end

  test "signed in, the menu offers Panel and Wyloguj instead of the Owner sign-in" do
    header = render_app_header(nil, signed_in_scope())

    panel_link = LazyHTML.query(header, "nav#main-nav #account-links #panel-link")
    logout_link = LazyHTML.query(header, "nav#main-nav #account-links #logout-link")

    assert LazyHTML.attribute(panel_link, "href") == ["/panel"]
    assert squished_text(panel_link) == "Panel"
    assert LazyHTML.attribute(logout_link, "href") == ["/wyloguj"]
    assert LazyHTML.attribute(logout_link, "data-method") == ["delete"]
    assert squished_text(logout_link) == "Wyloguj"
    assert header |> LazyHTML.query("#owner-login-link") |> Enum.count() == 0
  end

  test "signed in, the Panel link is never marked as the current page" do
    header = render_app_header(nil, signed_in_scope())

    assert header |> LazyHTML.query("a[aria-current='page']") |> Enum.count() == 0
  end

  test "the panel header has the Owner menu with the overview marked as the current page" do
    header = render_panel_header(:overview)

    nav = LazyHTML.query(header, "nav#main-nav[aria-label='Menu właściciela']")
    overview = LazyHTML.query(nav, "#panel-menu-links #panel-nav-overview")

    assert LazyHTML.attribute(overview, "href") == ["/panel"]
    assert LazyHTML.attribute(overview, "aria-current") == ["page"]
    assert squished_text(overview) == "Powierzchnia i najemcy"
  end

  test "the panel header offers the Tenant view and Wyloguj, and no public menu or sign-in" do
    header = render_panel_header(:overview)

    account_links = LazyHTML.query(header, "nav#main-nav #panel-account-links a")

    assert LazyHTML.attribute(account_links, "id") == ["tenant-view-link", "logout-link"]
    assert LazyHTML.attribute(account_links, "href") == ["/", "/wyloguj"]
    assert squished_text(account_links) == "Widok najemcy Wyloguj"

    assert header |> LazyHTML.query("#nav-search, #owner-login-link, #panel-link") |> Enum.count() ==
             0
  end

  test "the Owner menu lists the overview, Inquiries, Demand, all offers, data sources and Add a Property, in that order" do
    header = render_panel_header(:overview)

    menu_links = LazyHTML.query(header, "#panel-menu-links a")

    assert LazyHTML.attribute(menu_links, "id") == [
             "panel-nav-overview",
             "panel-nav-inquiries",
             "panel-nav-demand",
             "panel-nav-offers",
             "panel-nav-data-sources",
             "panel-nav-add-property"
           ]

    assert Enum.map(menu_links, &squished_text/1) == [
             "Powierzchnia i najemcy",
             "Zapytania",
             "Popyt",
             "Wszystkie oferty",
             "Źródła danych",
             "Dodaj nieruchomość"
           ]
  end

  test "in the panel header the account links come after the whole Owner menu" do
    header = render_panel_header(:overview)

    assert header |> LazyHTML.query("#main-nav > ul") |> LazyHTML.attribute("id") ==
             ["panel-menu-links", "panel-account-links"]

    assert header |> LazyHTML.query("#main-nav a") |> LazyHTML.attribute("id") |> Enum.take(-2) ==
             ["tenant-view-link", "logout-link"]
  end

  test "in the public header the account links come after the whole menu" do
    header = render_app_header(nil)

    assert header |> LazyHTML.query("#main-nav > ul") |> LazyHTML.attribute("id") ==
             ["main-menu-links", "account-links"]

    assert header |> LazyHTML.query("#main-nav a") |> LazyHTML.attribute("id") |> List.last() ==
             "owner-login-link"
  end

  test "the panel header has the same logo and collapsible Menu button as the public header" do
    header = render_panel_header(:overview)

    assert header |> LazyHTML.query("#logo-link") |> LazyHTML.attribute("href") == ["/"]

    toggle = LazyHTML.query(header, "button#nav-toggle")

    assert LazyHTML.attribute(toggle, "aria-controls") == ["main-nav"]
    assert LazyHTML.attribute(toggle, "aria-expanded") == ["false"]

    [nav_classes] = header |> LazyHTML.query("nav#main-nav") |> LazyHTML.attribute("class")
    assert ["hidden", "xl:flex"] -- String.split(nav_classes) == []

    for classes <- header |> LazyHTML.query("#main-nav a") |> LazyHTML.attribute("class") do
      assert "min-h-11" in String.split(classes)
    end
  end

  test "on the Search screen only Szukaj powierzchni is marked as the current page" do
    header = render_app_header(:search)

    assert current_page_link_ids(header) == ["nav-search"]
  end

  test "on the page for owners only Dla właścicieli is marked as the current page" do
    header = render_app_header(:for_owners)

    assert current_page_link_ids(header) == ["nav-for-owners"]
  end

  test "on the Space Request form only Zgłoś zapotrzebowanie is marked as the current page" do
    header = render_app_header(:space_request)

    assert current_page_link_ids(header) == ["nav-space-request"]
  end

  test "a page outside the menu marks no link as the current page" do
    header = render_app_header(nil)

    assert current_page_link_ids(header) == []
  end

  test "each menu link appears once in the header" do
    header = render_app_header(nil)

    for id <- ["nav-search", "nav-for-owners", "nav-space-request"] do
      assert header |> LazyHTML.query("##{id}") |> Enum.count() == 1
    end
  end

  test "a Menu button with a hamburger icon controls the main menu and starts collapsed" do
    header = render_app_header(nil)

    toggle = LazyHTML.query(header, "button#nav-toggle")

    assert LazyHTML.attribute(toggle, "type") == ["button"]
    assert LazyHTML.attribute(toggle, "aria-controls") == ["main-nav"]
    assert LazyHTML.attribute(toggle, "aria-expanded") == ["false"]
    assert LazyHTML.attribute(toggle, "aria-label") == ["Menu"]
    assert toggle |> LazyHTML.query(".hero-bars-3") |> Enum.count() == 1
  end

  test "the Menu button shows the main menu and flips its expanded state" do
    header = render_app_header(nil)

    [phx_click] = header |> LazyHTML.query("#nav-toggle") |> LazyHTML.attribute("phx-click")

    assert Jason.decode!(phx_click) == [
             ["toggle_class", %{"names" => ["hidden"], "to" => "#main-nav"}],
             [
               "toggle_attr",
               %{"to" => "#nav-toggle", "attr" => ["aria-expanded", "true", "false"]}
             ]
           ]
  end

  test "the Menu button is shown only below xl and the main menu is collapsed below xl and inline from xl up" do
    header = render_app_header(nil)

    [toggle_classes] = header |> LazyHTML.query("#nav-toggle") |> LazyHTML.attribute("class")
    [nav_classes] = header |> LazyHTML.query("nav#main-nav") |> LazyHTML.attribute("class")

    assert "xl:hidden" in String.split(toggle_classes)
    assert ["hidden", "xl:flex"] -- String.split(nav_classes) == []
  end

  test "menu links are touch targets at least 44 pixels high" do
    header = render_app_header(nil)

    for classes <- header |> LazyHTML.query("#main-nav a") |> LazyHTML.attribute("class") do
      assert "min-h-11" in String.split(classes)
    end
  end

  test "header links keep their label on one line" do
    for classes <-
          render_panel_header(:overview)
          |> LazyHTML.query("#main-nav a")
          |> LazyHTML.attribute("class") do
      assert "whitespace-nowrap" in String.split(classes)
    end
  end

  test "a lost connection shows no notice" do
    flash_group = render_flash_group()

    assert Enum.count(LazyHTML.query(flash_group, "#client-error")) == 0
    assert Enum.count(LazyHTML.query(flash_group, "#server-error")) == 0
  end

  test "flash notices sit in the top-right corner" do
    [classes] = render_flash_group() |> LazyHTML.attribute("class")

    assert ["fixed", "top-4", "right-4", "max-w-sm"] -- String.split(classes) == []
  end

  defp render_app_header(current, current_scope \\ nil) do
    assigns = %{current: current, current_scope: current_scope}

    ~H"""
    <Layouts.app flash={%{}} current_scope={@current_scope} current={@current}>
      <p>Content</p>
    </Layouts.app>
    """
    |> rendered_to_string()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("header")
  end

  defp render_panel_header(current) do
    assigns = %{current: current, current_scope: signed_in_scope()}

    ~H"""
    <Layouts.panel flash={%{}} current_scope={@current_scope} current={@current}>
      <p>Content</p>
    </Layouts.panel>
    """
    |> rendered_to_string()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("header")
  end

  defp render_flash_group do
    assigns = %{}

    ~H"""
    <Layouts.flash_group flash={%{}} />
    """
    |> rendered_to_string()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("#flash-group")
  end

  defp signed_in_scope do
    Scope.for_user(%User{owner: %Owner{name: "Panattoni"}})
  end

  defp squished_text(html) do
    html
    |> LazyHTML.text()
    |> String.split()
    |> Enum.join(" ")
  end

  defp current_page_link_ids(header) do
    header
    |> LazyHTML.query("nav[aria-label='Menu główne'] a[aria-current='page']")
    |> LazyHTML.attribute("id")
  end
end
