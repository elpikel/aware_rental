defmodule AwareRentalWeb.CoreComponents do
  @moduledoc """
  The few building blocks every page uses: flash notices, Heroicons, the hide
  transition and the translation of form errors. Styled with Tailwind and the
  AwareRental tokens from `assets/css/tokens.css`.
  """
  use Phoenix.Component

  alias Phoenix.LiveView.JS

  @doc """
  Renders a flash notice from the flash map by `kind`.

  ## Examples

      <.flash kind={:info} flash={@flash} />
  """
  attr :id, :string, doc: "the optional id of flash container"
  attr :flash, :map, default: %{}, doc: "the map of flash messages to display"
  attr :kind, :atom, values: [:info, :error], doc: "used for styling and flash lookup"

  def flash(assigns) do
    assigns = assign_new(assigns, :id, fn -> "flash-#{assigns.kind}" end)

    ~H"""
    <div
      :if={message = Phoenix.Flash.get(@flash, @kind)}
      id={@id}
      phx-click={JS.push("lv:clear-flash", value: %{key: @kind}) |> hide("##{@id}")}
      role="alert"
      class={[
        "pointer-events-auto flex w-full items-start gap-3 rounded-xl p-4 text-sm shadow-lg ring-1",
        @kind == :info && "bg-brand-soft text-ink ring-brand/40",
        @kind == :error && "bg-danger-soft text-danger ring-danger/20"
      ]}
    >
      <.icon :if={@kind == :info} name="hero-information-circle" class="size-5 shrink-0" />
      <.icon :if={@kind == :error} name="hero-exclamation-circle" class="size-5 shrink-0" />
      <div class="min-w-0 flex-1 leading-snug">
        <p>{message}</p>
      </div>
      <button
        type="button"
        aria-label="Zamknij"
        class={[
          "-m-1.5 inline-flex size-8 shrink-0 items-center justify-center rounded-lg",
          "opacity-60 transition-opacity duration-150 hover:opacity-100",
          "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
        ]}
      >
        <.icon name="hero-x-mark" class="size-5" />
      </button>
    </div>
    """
  end

  @doc """
  Renders a [Heroicon](https://heroicons.com) by its `hero-` class name.

  ## Examples

      <.icon name="hero-x-mark" />
      <.icon name="hero-bars-3" class="size-6" />
  """
  attr :name, :string, required: true
  attr :class, :any, default: "size-4"

  def icon(%{name: "hero-" <> _} = assigns) do
    ~H"""
    <span class={[@name, @class]} />
    """
  end

  def hide(js \\ %JS{}, selector) do
    JS.hide(js,
      to: selector,
      time: 200,
      transition:
        {"transition-all ease-in duration-200", "opacity-100 translate-y-0 sm:scale-100",
         "opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95"}
    )
  end

  @doc """
  Translates an error message using gettext.
  """
  def translate_error({message, options}) do
    if count = options[:count] do
      Gettext.dngettext(AwareRentalWeb.Gettext, "errors", message, message, count, options)
    else
      Gettext.dgettext(AwareRentalWeb.Gettext, "errors", message, options)
    end
  end
end
