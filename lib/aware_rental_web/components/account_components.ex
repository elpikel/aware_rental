defmodule AwareRentalWeb.AccountComponents do
  @moduledoc false
  use Phoenix.Component

  attr :id, :string, required: true
  attr :title, :string, required: true
  slot :subtitle
  slot :inner_block, required: true

  def account_card(assigns) do
    ~H"""
    <div class="flex flex-1 items-start justify-center bg-ground px-4 py-10 sm:items-center sm:py-16">
      <section
        id={@id}
        aria-labelledby={"#{@id}-title"}
        class="w-full max-w-md rounded-xl bg-white p-6 shadow-sm ring-1 ring-line sm:p-8"
      >
        <h1 id={"#{@id}-title"} class="text-2xl font-extrabold leading-tight text-ink">
          {@title}
        </h1>
        <p
          :if={@subtitle != []}
          id={"#{@id}-subtitle"}
          class="mt-2 text-sm leading-relaxed text-muted"
        >
          {render_slot(@subtitle)}
        </p>
        <div class="mt-6">
          {render_slot(@inner_block)}
        </div>
      </section>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :href, :string, required: true
  slot :inner_block, required: true

  def account_link(assigns) do
    ~H"""
    <.link
      id={@id}
      navigate={@href}
      class={[
        "inline-flex min-h-11 items-center text-sm font-semibold text-brand-strong underline-offset-4",
        "transition-colors duration-150 hover:underline",
        "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
      ]}
    >
      {render_slot(@inner_block)}
    </.link>
    """
  end
end
