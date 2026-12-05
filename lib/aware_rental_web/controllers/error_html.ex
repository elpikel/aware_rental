defmodule AwareRentalWeb.ErrorHTML do
  @moduledoc """
  The error pages for browser requests, in Polish and in the site's style.
  They render without the app layout, so each carries its own head. Other
  statuses fall back to the plain status text.
  """
  use AwareRentalWeb, :html

  import AwareRentalWeb.FormComponents, only: [button_link: 1]

  embed_templates "error_html/*"

  def render(template, _assigns) do
    Phoenix.Controller.status_message_from_template(template)
  end

  attr :title, :string, required: true
  slot :inner_block, required: true

  def error_page(assigns) do
    ~H"""
    <!DOCTYPE html>
    <html lang="pl">
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <meta name="robots" content="noindex" />
        <title>{@title} · AwareRental</title>
        <link rel="icon" href={~p"/images/favicon.svg"} type="image/svg+xml" />
        <link rel="stylesheet" href={~p"/assets/css/app.css"} />
      </head>
      <body class="bg-ground font-sans text-ink antialiased">
        <main class="mx-auto flex min-h-dvh max-w-xl flex-col items-start justify-center gap-4 px-4 py-12 sm:px-8">
          <a href={~p"/"} id="error-logo-link" class="text-lg font-extrabold">AwareRental</a>
          <h1 class="text-3xl font-extrabold leading-tight sm:text-4xl">{@title}</h1>
          {render_slot(@inner_block)}
        </main>
      </body>
    </html>
    """
  end
end
