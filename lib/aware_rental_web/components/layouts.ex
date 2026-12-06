defmodule AwareRentalWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use AwareRentalWeb, :html

  alias AwareRentalWeb.SEO

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash} current_scope={@current_scope}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://phoenix.hexdocs.pm/scopes.html)"

  attr :current, :atom,
    default: nil,
    values: [:search, :for_owners, :space_request, nil],
    doc: "the menu entry of the current page"

  slot :inner_block, required: true

  def app(assigns) do
    assigns = assign(assigns, :nav_entries, nav_entries())

    ~H"""
    <div class="flex min-h-dvh flex-col lg:h-dvh">
      <.site_header nav_label="Menu główne">
        <.nav_links id="main-menu-links" entries={@nav_entries} current={@current} />
        <ul id="account-links" class={account_links_classes()}>
          <%= if @current_scope do %>
            <li class="flex">
              <a id="panel-link" href={~p"/panel"} class={account_link_classes(:muted)}>Panel</a>
            </li>
            <li class="flex"><.logout_link /></li>
          <% else %>
            <li class="flex">
              <a id="owner-login-link" href={~p"/logowanie"} class={owner_login_link_classes()}>
                Logowanie właściciela
              </a>
            </li>
          <% end %>
        </ul>
      </.site_header>

      <main class="flex min-h-0 w-full flex-1 flex-col">
        {render_slot(@inner_block)}
      </main>
    </div>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Renders the Owner panel layout: the header with the Owner menu.

  ## Examples

      <Layouts.panel flash={@flash} current_scope={@current_scope} current={:overview}>
        <h1>Content</h1>
      </Layouts.panel>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :current_scope, :map, required: true, doc: "the signed-in Owner's scope"

  attr :current, :atom,
    required: true,
    values: [:overview, :inquiries, :demand, :rents, :add_property, :data_sources],
    doc: "the Owner menu entry of the current page"

  slot :inner_block, required: true

  def panel(assigns) do
    assigns = assign(assigns, :nav_entries, panel_nav_entries())

    ~H"""
    <div class="flex min-h-dvh flex-col">
      <.site_header nav_label="Menu właściciela">
        <.nav_links id="panel-menu-links" entries={@nav_entries} current={@current} />
        <ul id="panel-account-links" class={account_links_classes()}>
          <li class="flex">
            <a id="tenant-view-link" href={~p"/"} class={account_link_classes(:bright)}>
              Widok najemcy
            </a>
          </li>
          <li class="flex"><.logout_link /></li>
        </ul>
      </.site_header>

      <main class="flex w-full flex-1 flex-col">
        {render_slot(@inner_block)}
      </main>
    </div>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Shows the flash notices.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div
      id={@id}
      aria-live="polite"
      class="pointer-events-none fixed top-4 right-4 z-50 flex w-[calc(100%-2rem)] max-w-sm flex-col gap-2"
    >
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />
    </div>
    """
  end

  @doc """
  Renders a page's search and social tags in the root layout's head.

  ## Examples

      <.seo_tags seo={assigns[:seo]} />
  """
  attr :seo, SEO, default: nil, doc: "the page's metadata; a missing one gives the site default"

  def seo_tags(assigns) do
    assigns = assign(assigns, :seo, assigns.seo || SEO.default())

    ~H"""
    <meta :if={@seo.description} name="description" content={@seo.description} />
    <meta :if={@seo.robots == :noindex} name="robots" content="noindex, nofollow" />
    <link
      :if={@seo.canonical_path}
      rel="canonical"
      href={SEO.absolute_url(@seo.canonical_path)}
    />
    <%= if @seo.title do %>
      <meta property="og:title" content={@seo.title} />
      <meta :if={@seo.description} property="og:description" content={@seo.description} />
      <meta
        :if={@seo.canonical_path}
        property="og:url"
        content={SEO.absolute_url(@seo.canonical_path)}
      />
      <meta property="og:site_name" content={SEO.site_name()} />
      <meta property="og:type" content={@seo.og_type} />
      <meta property="og:locale" content="pl_PL" />
      <meta :if={@seo.image_url} property="og:image" content={@seo.image_url} />
      <meta
        name="twitter:card"
        content={if(@seo.image_url, do: "summary_large_image", else: "summary")}
      />
    <% end %>
    <script :if={@seo.json_ld} type="application/ld+json">
      <%= raw(Jason.encode!(@seo.json_ld, escape: :html_safe)) %>
    </script>
    """
  end

  @doc """
  Opens the connection to the map tile server early, on pages that show a map.

  ## Examples

      <.map_preconnect map_style_url={assigns[:map_style_url]} />
  """
  attr :map_style_url, :string, default: nil, doc: "the map style of a page with a map"

  def map_preconnect(assigns) do
    ~H"""
    <link :if={@map_style_url} rel="preconnect" href={origin(@map_style_url)} crossorigin />
    """
  end

  attr :nav_label, :string, required: true
  slot :inner_block, required: true

  defp site_header(assigns) do
    ~H"""
    <header class="relative flex min-h-16 shrink-0 items-stretch justify-between gap-4 bg-ink px-4 text-white xl:gap-9 xl:px-8">
      <a
        id="logo-link"
        href={~p"/"}
        class="flex items-center gap-2.5 text-[19px] leading-none transition-opacity hover:opacity-90"
      >
        <svg viewBox="0 0 32 32" class="size-7" aria-hidden="true">
          <rect x="2" y="2" width="13" height="13" rx="3" fill="white" />
          <rect x="17" y="2" width="13" height="13" rx="3" fill="white" />
          <rect x="2" y="17" width="13" height="13" rx="3" fill="white" />
          <rect x="17" y="17" width="13" height="13" rx="3" class="fill-brand" />
        </svg>
        <span><span class="font-extrabold">Aware</span><span class="font-medium">Rental</span></span>
      </a>

      <button
        type="button"
        id="nav-toggle"
        aria-controls="main-nav"
        aria-expanded="false"
        aria-label="Menu"
        phx-click={toggle_main_nav()}
        class={[
          "-mr-2 inline-flex size-11 items-center justify-center self-center rounded-lg text-white xl:hidden",
          "transition-colors duration-150 hover:bg-white/10",
          "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
        ]}
      >
        <.icon name="hero-bars-3" class="size-6" />
      </button>

      <nav
        id="main-nav"
        aria-label={@nav_label}
        class={[
          "absolute inset-x-0 top-full z-40 hidden border-t border-white/10 bg-ink shadow-lg",
          "xl:static xl:z-auto xl:flex xl:flex-1 xl:items-stretch xl:justify-end xl:gap-7",
          "xl:border-0 xl:bg-transparent xl:shadow-none"
        ]}
      >
        {render_slot(@inner_block)}
      </nav>
    </header>
    """
  end

  attr :id, :string, required: true
  attr :entries, :list, required: true
  attr :current, :atom, required: true

  defp nav_links(assigns) do
    ~H"""
    <ul id={@id} class="flex flex-col px-4 py-2 xl:flex-row xl:items-stretch xl:gap-6 xl:p-0">
      <li :for={entry <- @entries} class="flex">
        <a
          id={entry.id}
          href={entry.href}
          aria-current={current_entry?(entry, @current) && "page"}
          class={if(entry[:call_to_action], do: call_to_action_classes(), else: nav_link_classes())}
        >
          <span
            :if={entry[:call_to_action]}
            class={[
              "rounded-full border border-brand px-4 py-1.5 font-semibold text-brand",
              "transition-colors duration-150 group-hover:bg-brand group-hover:text-ink",
              "group-aria-[current=page]:bg-brand group-aria-[current=page]:text-ink"
            ]}
          >
            {entry.label}
          </span>
          <span :if={!entry[:call_to_action]}>{entry.label}</span>
        </a>
      </li>
    </ul>
    """
  end

  defp logout_link(assigns) do
    ~H"""
    <.link
      id="logout-link"
      href={~p"/wyloguj"}
      method="delete"
      class={account_link_classes(:muted)}
    >
      Wyloguj
    </.link>
    """
  end

  defp current_entry?(%{current: current}, current) when not is_nil(current), do: true
  defp current_entry?(_entry, _current), do: false

  defp panel_nav_entries do
    [
      %{
        id: "panel-nav-overview",
        href: ~p"/panel",
        current: :overview,
        label: "Powierzchnia i najemcy"
      },
      %{
        id: "panel-nav-inquiries",
        href: ~p"/panel/zapytania",
        current: :inquiries,
        label: "Zapytania"
      },
      %{
        id: "panel-nav-demand",
        href: ~p"/panel/popyt",
        current: :demand,
        label: "Popyt"
      },
      %{
        id: "panel-nav-offers",
        href: ~p"/panel#oferty",
        label: "Wszystkie oferty"
      },
      %{
        id: "panel-nav-data-sources",
        href: ~p"/panel/zrodla-danych",
        current: :data_sources,
        label: "Źródła danych"
      },
      %{
        id: "panel-nav-add-property",
        href: ~p"/panel/nieruchomosci/nowa",
        current: :add_property,
        label: "Dodaj nieruchomość"
      }
    ]
  end

  defp nav_entries do
    [
      %{id: "nav-search", href: ~p"/", current: :search, label: "Szukaj powierzchni"},
      %{
        id: "nav-for-owners",
        href: ~p"/dla-wlascicieli",
        current: :for_owners,
        label: "Dla właścicieli"
      },
      %{
        id: "nav-space-request",
        href: ~p"/zapotrzebowanie",
        current: :space_request,
        label: "Zgłoś zapotrzebowanie",
        call_to_action: true
      }
    ]
  end

  defp toggle_main_nav do
    "hidden"
    |> JS.toggle_class(to: "#main-nav")
    |> JS.toggle_attribute({"aria-expanded", "true", "false"}, to: "#nav-toggle")
  end

  defp account_links_classes do
    [
      "flex flex-col border-t border-white/10 px-4 py-2",
      "xl:flex-row xl:items-center xl:gap-5 xl:border-0 xl:p-0"
    ]
  end

  defp owner_login_link_classes do
    [
      "flex min-h-11 w-full items-center px-3 text-sm font-bold whitespace-nowrap text-white transition-colors",
      "xl:min-h-10 xl:w-auto xl:rounded-lg xl:bg-white xl:px-4 xl:text-ink xl:hover:bg-ground",
      "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
    ]
  end

  defp account_link_classes(tone) do
    [
      "flex min-h-11 w-full items-center px-3 text-sm font-semibold whitespace-nowrap transition-colors hover:text-white",
      "xl:w-auto xl:px-1",
      "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand",
      if(tone == :bright, do: "text-white", else: "text-nav-muted")
    ]
  end

  defp nav_link_classes do
    [
      "flex min-h-11 w-full items-center px-3 text-[15px] whitespace-nowrap text-nav-muted transition-colors hover:text-white",
      "xl:w-auto xl:px-1",
      "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand",
      "aria-[current=page]:font-bold aria-[current=page]:text-white",
      "aria-[current=page]:shadow-[inset_3px_0_0_var(--color-brand)]",
      "xl:aria-[current=page]:shadow-[inset_0_-3px_0_var(--color-brand)]"
    ]
  end

  defp call_to_action_classes do
    [
      "group flex min-h-11 w-full items-center px-3 text-sm whitespace-nowrap xl:w-auto xl:px-0",
      "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
    ]
  end

  defp origin(url) do
    %URI{scheme: scheme, host: host, port: port} = URI.parse(url)
    URI.to_string(%URI{scheme: scheme, host: host, port: port})
  end
end
