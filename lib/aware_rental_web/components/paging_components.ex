defmodule AwareRentalWeb.PagingComponents do
  @moduledoc false
  use Phoenix.Component

  import AwareRentalWeb.CoreComponents, only: [icon: 1]

  alias AwareRental.Measures

  attr :id, :string, required: true, doc: "the button's id; the count line is \"<id>-count\""
  attr :event, :string, required: true
  attr :loaded, :integer, required: true
  attr :total, :integer, required: true
  attr :page_size, :integer, required: true
  attr :more, :boolean, required: true, doc: "whether rows remain after the loaded ones"
  attr :variant, :atom, default: :button, values: [:button, :link]
  attr :class, :any, default: nil

  def load_more(assigns) do
    ~H"""
    <div
      :if={@more}
      class={["flex flex-wrap items-center gap-x-4 gap-y-2", @class]}
    >
      <button
        type="button"
        id={@id}
        phx-click={@event}
        class={[
          "inline-flex min-h-11 items-center gap-1.5 rounded-lg",
          "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand",
          "phx-click-loading:opacity-60",
          variant_classes(@variant)
        ]}
      >
        Pokaż kolejne {Measures.whole_number(min(@page_size, max(@total - @loaded, 1)))}
        <.icon name="hero-chevron-down" class="size-4" />
      </button>
      <p id={"#{@id}-count"} aria-live="polite" class="text-sm text-muted">
        Pokazano {Measures.whole_number(min(@loaded, @total))} z {Measures.whole_number(@total)}
      </p>
    </div>
    """
  end

  defp variant_classes(:button) do
    [
      "bg-white px-4 text-sm font-semibold text-ink ring-1 ring-border",
      "transition-colors duration-150 hover:bg-ground"
    ]
  end

  defp variant_classes(:link) do
    "text-[15px] font-semibold text-brand-strong underline-offset-4 hover:underline"
  end
end
