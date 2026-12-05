defmodule AwareRentalWeb.FormComponents do
  @moduledoc false
  use Phoenix.Component

  import AwareRentalWeb.CoreComponents, only: [icon: 1, translate_error: 1]

  attr :field, Phoenix.HTML.FormField, required: true
  attr :label, :string, required: true
  attr :type, :string, default: "text", values: ~w(text email tel number password date month)
  attr :class, :string, default: nil
  attr :rest, :global, include: ~w(autocomplete inputmode min maxlength step)

  def text_field(assigns) do
    assigns = assign(assigns, :errors, visible_errors(assigns.field))

    ~H"""
    <div class={["block", @class]}>
      <.field_label for={@field.id}>{@label}</.field_label>
      <input
        type={@type}
        id={@field.id}
        name={@field.name}
        value={input_value(@type, @field.value)}
        aria-invalid={to_string(@errors != [])}
        aria-describedby={@errors != [] && error_id(@field)}
        class={[
          "h-11 w-full rounded-lg border px-3 text-sm text-ink",
          "transition-colors duration-150 focus:ring-2 focus:outline-none",
          field_state_classes(@errors)
        ]}
        {@rest}
      />
      <.field_errors field={@field} errors={@errors} />
    </div>
    """
  end

  attr :field, Phoenix.HTML.FormField, required: true
  attr :label, :string, required: true
  attr :options, :list, required: true, doc: "maps with :value and :label"
  attr :class, :string, default: nil
  attr :label_hidden, :boolean, default: false, doc: "keeps the label for screen readers only"

  def select_field(assigns) do
    assigns = assign(assigns, :errors, visible_errors(assigns.field))

    ~H"""
    <div class={["block", @class]}>
      <.field_label for={@field.id} hidden={@label_hidden}>{@label}</.field_label>
      <span class="relative block">
        <select
          id={@field.id}
          name={@field.name}
          aria-invalid={to_string(@errors != [])}
          aria-describedby={@errors != [] && error_id(@field)}
          class={[
            "h-11 w-full cursor-pointer appearance-none truncate rounded-lg border pr-9 pl-3 text-sm text-ink",
            "transition-colors duration-150 focus:ring-2 focus:outline-none",
            field_state_classes(@errors)
          ]}
        >
          <option
            :for={option <- @options}
            value={to_string(option.value)}
            selected={to_string(option.value) == selected_value(@field.value)}
          >
            {option.label}
          </option>
        </select>
        <.icon
          name="hero-chevron-down"
          class="pointer-events-none absolute top-1/2 right-3 size-4 -translate-y-1/2 text-muted"
        />
      </span>
      <.field_errors field={@field} errors={@errors} />
    </div>
    """
  end

  attr :field, Phoenix.HTML.FormField, required: true
  attr :label, :string, required: true

  def checkbox_field(assigns) do
    ~H"""
    <label for={@field.id} class="flex min-h-11 cursor-pointer items-center gap-2.5 text-sm text-ink">
      <input type="hidden" name={@field.name} value="false" />
      <input
        type="checkbox"
        id={@field.id}
        name={@field.name}
        value="true"
        checked={checked?(@field.value)}
        class={[
          "size-[18px] cursor-pointer rounded border-border accent-[var(--color-brand-strong)]",
          "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
        ]}
      />
      {@label}
    </label>
    """
  end

  attr :field, Phoenix.HTML.FormField, required: true
  attr :label, :string, required: true
  attr :class, :string, default: nil
  attr :rest, :global, include: ~w(maxlength rows)

  def textarea_field(assigns) do
    assigns = assign(assigns, :errors, visible_errors(assigns.field))

    ~H"""
    <div class={["block", @class]}>
      <.field_label for={@field.id}>{@label}</.field_label>
      <textarea
        id={@field.id}
        name={@field.name}
        aria-invalid={to_string(@errors != [])}
        aria-describedby={@errors != [] && error_id(@field)}
        class={[
          "min-h-28 w-full rounded-lg border px-3 py-2.5 text-sm text-ink",
          "transition-colors duration-150 focus:ring-2 focus:outline-none",
          field_state_classes(@errors)
        ]}
        {@rest}
      >{input_value("textarea", @field.value)}</textarea>
      <.field_errors field={@field} errors={@errors} />
    </div>
    """
  end

  attr :field, Phoenix.HTML.FormField, required: true
  attr :legend, :string, required: true
  attr :options, :list, required: true, doc: "maps with :value and :label"
  attr :class, :string, default: nil

  def radio_group_field(assigns) do
    assigns = assign(assigns, :errors, visible_errors(assigns.field))

    ~H"""
    <fieldset
      id={@field.id}
      aria-describedby={@errors != [] && error_id(@field)}
      class={["block", @class]}
    >
      <legend class="mb-1.5 block text-[13px] font-semibold text-ink">{@legend}</legend>
      <div class="flex flex-col gap-1">
        <label
          :for={option <- @options}
          for={"#{@field.id}_#{option.value}"}
          class="flex min-h-11 cursor-pointer items-center gap-2.5 text-sm text-ink"
        >
          <input
            type="radio"
            id={"#{@field.id}_#{option.value}"}
            name={@field.name}
            value={to_string(option.value)}
            checked={to_string(option.value) == selected_value(@field.value)}
            class={[
              "size-[18px] cursor-pointer border-border accent-[var(--color-brand-strong)]",
              "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
            ]}
          />
          {option.label}
        </label>
      </div>
      <.field_errors field={@field} errors={@errors} />
    </fieldset>
    """
  end

  @button_variants [:primary, :secondary, :dark, :inverse]
  @link_variants [:ghost | @button_variants]
  @button_sizes [:large, :small]

  attr :id, :string, required: true
  attr :variant, :atom, default: :primary, values: @button_variants
  attr :size, :atom, default: :large, values: @button_sizes
  attr :class, :any, default: nil
  attr :rest, :global, include: ~w(name value form disabled phx-disable-with)
  slot :inner_block, required: true

  def submit_button(assigns) do
    ~H"""
    <button type="submit" id={@id} class={[button_classes(@variant, @size), @class]} {@rest}>
      {render_slot(@inner_block)}
    </button>
    """
  end

  attr :id, :string, required: true
  attr :variant, :atom, default: :primary, values: @button_variants
  attr :size, :atom, default: :large, values: @button_sizes
  attr :class, :any, default: nil
  attr :rest, :global, include: ~w(disabled)
  slot :inner_block, required: true

  def action_button(assigns) do
    ~H"""
    <button type="button" id={@id} class={[button_classes(@variant, @size), @class]} {@rest}>
      {render_slot(@inner_block)}
    </button>
    """
  end

  attr :id, :string, required: true
  attr :variant, :atom, default: :primary, values: @link_variants
  attr :size, :atom, default: :large, values: @button_sizes
  attr :class, :any, default: nil
  attr :rest, :global, include: ~w(href navigate patch method)
  slot :inner_block, required: true

  def button_link(assigns) do
    ~H"""
    <.link id={@id} class={[button_classes(@variant, @size), @class]} {@rest}>
      {render_slot(@inner_block)}
    </.link>
    """
  end

  attr :for, :string, required: true
  attr :hidden, :boolean, default: false
  slot :inner_block, required: true

  defp field_label(assigns) do
    ~H"""
    <label
      for={@for}
      class={["mb-1.5 block text-[13px] font-semibold text-ink", @hidden && "sr-only"]}
    >
      {render_slot(@inner_block)}
    </label>
    """
  end

  attr :field, Phoenix.HTML.FormField, required: true
  attr :errors, :list, required: true

  defp field_errors(assigns) do
    ~H"""
    <p
      :if={@errors != []}
      id={error_id(@field)}
      data-role="field-error"
      class="mt-1.5 flex items-start gap-1.5 text-[13px] font-medium text-danger"
    >
      <.icon name="hero-exclamation-circle" class="mt-px size-4 shrink-0" />
      <span>{Enum.join(@errors, " ")}</span>
    </p>
    """
  end

  defp button_classes(variant, size) do
    [
      "inline-flex items-center justify-center gap-2 rounded-lg transition duration-150",
      "focus-visible:outline-2 focus-visible:outline-offset-2",
      "disabled:cursor-default disabled:opacity-60 disabled:shadow-none disabled:hover:translate-y-0",
      button_size_classes(size),
      button_variant_classes(variant)
    ]
  end

  defp button_size_classes(:large), do: "min-h-12 px-5 font-bold"
  defp button_size_classes(:small), do: "min-h-11 px-4 text-sm font-bold"

  defp button_variant_classes(:primary) do
    [
      "bg-brand text-brand-ink shadow-[0_6px_16px_color-mix(in_srgb,var(--color-brand)_35%,transparent)]",
      "hover:-translate-y-px hover:shadow-[0_8px_20px_color-mix(in_srgb,var(--color-brand)_45%,transparent)]",
      "focus-visible:outline-brand-strong"
    ]
  end

  defp button_variant_classes(:secondary) do
    "bg-white text-ink ring-1 ring-border hover:bg-ground focus-visible:outline-brand"
  end

  defp button_variant_classes(:dark) do
    "bg-ink text-white hover:bg-brand-strong focus-visible:outline-brand"
  end

  defp button_variant_classes(:ghost) do
    "text-muted hover:bg-white hover:text-ink focus-visible:outline-brand"
  end

  defp button_variant_classes(:inverse) do
    "text-white ring-1 ring-white/30 hover:bg-white/10 hover:ring-white focus-visible:outline-brand"
  end

  defp visible_errors(%Phoenix.HTML.FormField{} = field) do
    if Phoenix.Component.used_input?(field),
      do: Enum.map(field.errors, &translate_error/1),
      else: []
  end

  defp checked?(value), do: value in [true, "true"]

  defp input_value("password", _value), do: nil
  defp input_value("month", %Date{} = date), do: Calendar.strftime(date, "%Y-%m")
  defp input_value(_type, %Date{} = date), do: Date.to_iso8601(date)
  defp input_value(_type, %Decimal{} = decimal), do: Decimal.to_string(decimal, :normal)
  defp input_value(_type, value) when is_map(value) or is_list(value), do: nil
  defp input_value(type, value), do: Phoenix.HTML.Form.normalize_value(type, value)

  defp selected_value(value) when is_binary(value) or is_atom(value) or is_number(value),
    do: to_string(value)

  defp selected_value(_value), do: nil

  defp error_id(%Phoenix.HTML.FormField{id: id}), do: "#{id}-error"

  defp field_state_classes([]) do
    "border-border bg-white hover:border-muted focus:border-brand focus:ring-brand/30"
  end

  defp field_state_classes(_errors) do
    "border-danger bg-danger-soft focus:border-danger focus:ring-danger/30"
  end
end
