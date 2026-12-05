defmodule AwareRentalWeb.Router do
  use AwareRentalWeb, :router

  import AwareRentalWeb.UserAuth

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {AwareRentalWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug :fetch_current_scope_for_user
  end

  pipeline :noindex do
    plug AwareRentalWeb.Plugs.NoIndex
  end

  pipeline :canonical_property_path do
    plug AwareRentalWeb.Plugs.CanonicalPropertyPath
  end

  pipeline :api do
    plug :accepts, ["json"]
    plug AwareRentalWeb.Plugs.NoIndex
    plug AwareRentalWeb.Plugs.RequireJsonBody
  end

  pipeline :api_key do
    plug AwareRentalWeb.ApiAuth
  end

  scope "/", AwareRentalWeb do
    get "/sitemap.xml", SitemapController, :show
    get "/robots.txt", RobotsController, :show
  end

  scope "/", AwareRentalWeb do
    pipe_through :noindex

    get "/mapa/punkty.json", MapPointsController, :index
  end

  scope "/", AwareRentalWeb do
    pipe_through :browser

    live_session :public, on_mount: [{AwareRentalWeb.UserAuth, :mount_current_scope}] do
      live "/", SearchLive, :index
      live "/magazyny/:voivodeship", SearchLive, :voivodeship

      scope "/" do
        pipe_through :canonical_property_path

        live "/nieruchomosci/:slug", PropertyLive
      end

      live "/zapotrzebowanie", SpaceRequestLive
      live "/dla-wlascicieli", ForOwnersLive
      live "/logowanie", UserLive.Login
      live "/haslo/nowe", UserLive.ForgotPassword
      live "/haslo/:token", UserLive.SetPassword
    end

    post "/logowanie", UserSessionController, :create
    delete "/wyloguj", UserSessionController, :delete
  end

  scope "/panel", AwareRentalWeb.Panel do
    pipe_through [:browser, :require_authenticated_user, :noindex]

    live_session :owner_panel,
      on_mount: [
        {AwareRentalWeb.UserAuth, :require_authenticated},
        {AwareRentalWeb.SEO, :noindex}
      ] do
      live "/", OverviewLive
      live "/zapytania", InquiriesLive
      live "/popyt", DemandLive
      live "/stawki", RentsLive
      live "/nieruchomosci/nowa", PropertyFormLive, :new
      live "/nieruchomosci/:id/edytuj", PropertyFormLive, :edit
      live "/zrodla-danych", DataSourcesLive
    end

    get "/oferty.csv", OffersExportController, :show
    get "/zapytania.csv", InquiriesExportController, :show
    get "/zrodla-danych/szablon.csv", ImportTemplateController, :show
  end

  scope "/api/v1", AwareRentalWeb.Api.V1 do
    pipe_through [:api, :api_key]

    post "/units", UnitController, :create
  end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:aware_rental, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: AwareRentalWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
