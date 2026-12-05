defmodule AwareRental.EmailLayout do
  @moduledoc """
  The HTML version of every AwareRental email, in the site's look; its colours mirror `assets/css/tokens.css`.
  """

  use Phoenix.Component

  @ink "#1F3A3D"
  @brand "#2FCF9F"
  @ground "#F4F7F6"
  @muted "#55696B"
  @line "#DFE7E6"
  @white "#FFFFFF"
  @font_stack "'Plus Jakarta Sans', Arial, Helvetica, sans-serif"
  @monospace_stack "Menlo, Consolas, 'Courier New', monospace"
  @site_description "AwareRental. Powierzchnie magazynowe i produkcyjne bezpośrednio od właścicieli."

  @optional_parts %{
    paragraphs: [],
    facts: [],
    quote: nil,
    command: nil,
    action: nil,
    closing_paragraphs: []
  }

  def render(%{heading: _heading, preheader: _preheader, footer_note: _footer_note} = content) do
    @optional_parts
    |> Map.merge(content)
    |> Map.put(:site_description, @site_description)
    |> document()
    |> Phoenix.HTML.Safe.to_iodata()
    |> IO.iodata_to_binary()
  end

  defp document(assigns) do
    ~H"""
    <!DOCTYPE html>
    <html lang="pl">
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <meta name="color-scheme" content="light" />
        <meta name="supported-color-schemes" content="light" />
        <title>{@heading}</title>
      </head>
      <body style={style(:body)} bgcolor={ground()}>
        <div style={style(:preheader)}>{@preheader}</div>
        <table
          role="presentation"
          width="100%"
          cellpadding="0"
          cellspacing="0"
          border="0"
          bgcolor={ground()}
          style={style(:ground)}
        >
          <tr>
            <td align="center" style="padding:24px 12px;">
              <table
                role="presentation"
                width="600"
                cellpadding="0"
                cellspacing="0"
                border="0"
                style={style(:container)}
              >
                <.header />
                <tr>
                  <td bgcolor={white()} style={style(:card)}>
                    <h1 style={style(:heading)}>{@heading}</h1>
                    <p :for={paragraph <- @paragraphs} style={style(:paragraph)}>{paragraph}</p>
                    <.facts_table :if={@facts != []} facts={@facts} />
                    <.quote_block :if={@quote} quote={@quote} />
                    <.command_block :if={@command} command={@command} />
                    <.action_button :if={@action} action={@action} />
                    <p :for={paragraph <- @closing_paragraphs} style={style(:paragraph)}>
                      {paragraph}
                    </p>
                  </td>
                </tr>
                <tr>
                  <td bgcolor={ground()} style={style(:footer)}>
                    <p style={style(:footer_text)}>{@site_description}</p>
                    <p style={style(:footer_text)}>{@footer_note}</p>
                  </td>
                </tr>
              </table>
            </td>
          </tr>
        </table>
      </body>
    </html>
    """
  end

  defp header(assigns) do
    ~H"""
    <tr>
      <td bgcolor={ink()} style={style(:header)}>
        <table role="presentation" cellpadding="0" cellspacing="0" border="0">
          <tr>
            <td style="padding:0 10px 0 0;vertical-align:middle;">
              <table role="presentation" cellpadding="0" cellspacing="2" border="0">
                <tr>
                  <td width="12" height="12" bgcolor={white()} style={style(:logo_white)}>&nbsp;</td>
                  <td width="12" height="12" bgcolor={white()} style={style(:logo_white)}>&nbsp;</td>
                </tr>
                <tr>
                  <td width="12" height="12" bgcolor={white()} style={style(:logo_white)}>&nbsp;</td>
                  <td width="12" height="12" bgcolor={brand()} style={style(:logo_brand)}>&nbsp;</td>
                </tr>
              </table>
            </td>
            <td style={style(:wordmark)}>
              <span style="font-weight:800;">Aware</span><span style="font-weight:500;">Rental</span>
            </td>
          </tr>
        </table>
      </td>
    </tr>
    """
  end

  defp facts_table(assigns) do
    ~H"""
    <table
      role="presentation"
      width="100%"
      cellpadding="0"
      cellspacing="0"
      border="0"
      style={style(:facts)}
    >
      <tr :for={fact <- @facts}>
        <td style={style(:fact_label)}>{fact.label}</td>
        <td style={style(:fact_value)}>{fact.value}</td>
      </tr>
    </table>
    """
  end

  defp quote_block(assigns) do
    assigns = assign(assigns, :lines, lines(assigns.quote.text))

    ~H"""
    <p style={style(:block_label)}>{@quote.label}</p>
    <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0">
      <tr>
        <td bgcolor={ground()} style={style(:quote)}>
          <%= for {line, index} <- Enum.with_index(@lines) do %>
            <br :if={index > 0} />{line}
          <% end %>
        </td>
      </tr>
    </table>
    """
  end

  defp command_block(assigns) do
    ~H"""
    <p style={style(:block_label)}>{@command.label}</p>
    <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0">
      <tr>
        <td bgcolor={ground()} style={style(:command)}>{@command.text}</td>
      </tr>
    </table>
    """
  end

  defp action_button(assigns) do
    ~H"""
    <table role="presentation" cellpadding="0" cellspacing="0" border="0" style="margin:8px 0 12px;">
      <tr>
        <td bgcolor={brand()} style={style(:button_cell)}>
          <a href={@action.url} style={style(:button_link)}>{@action.label}</a>
        </td>
      </tr>
    </table>
    <p style={style(:fallback)}>
      Jeśli przycisk nie działa, otwórz ten adres:<br /><a
        href={@action.url}
        style={style(:fallback_link)}
      >{@action.url}</a>
    </p>
    """
  end

  defp lines(text), do: String.split(text, ["\r\n", "\n", "\r"])

  defp ink, do: @ink
  defp brand, do: @brand
  defp ground, do: @ground
  defp white, do: @white

  defp style(:body),
    do: "margin:0;padding:0;width:100%;background-color:#{@ground};color:#{@ink};"

  defp style(:preheader),
    do:
      "display:none;max-height:0;max-width:0;overflow:hidden;opacity:0;mso-hide:all;font-size:1px;line-height:1px;color:#{@ground};"

  defp style(:ground), do: "width:100%;background-color:#{@ground};"

  defp style(:container), do: "width:100%;max-width:600px;margin:0 auto;"

  defp style(:header),
    do: "padding:18px 24px;background-color:#{@ink};border-radius:12px 12px 0 0;"

  defp style(:logo_white), do: logo_square(@white)
  defp style(:logo_brand), do: logo_square(@brand)

  defp style(:wordmark),
    do:
      "vertical-align:middle;font-family:#{@font_stack};font-size:19px;line-height:1;color:#{@white};"

  defp style(:card),
    do:
      "padding:32px 28px;background-color:#{@white};color:#{@ink};border:1px solid #{@line};border-top:0;border-radius:0 0 12px 12px;font-family:#{@font_stack};"

  defp style(:heading),
    do:
      "margin:0 0 20px;font-family:#{@font_stack};font-size:22px;line-height:1.3;font-weight:700;color:#{@ink};"

  defp style(:paragraph),
    do:
      "margin:0 0 16px;font-family:#{@font_stack};font-size:16px;line-height:1.55;color:#{@ink};"

  defp style(:facts), do: "margin:4px 0 20px;border-collapse:collapse;"

  defp style(:fact_label),
    do:
      "padding:10px 12px 10px 0;border-bottom:1px solid #{@line};font-family:#{@font_stack};font-size:14px;line-height:1.4;color:#{@muted};vertical-align:top;width:40%;"

  defp style(:fact_value),
    do:
      "padding:10px 0;border-bottom:1px solid #{@line};font-family:#{@font_stack};font-size:15px;line-height:1.4;font-weight:700;color:#{@ink};vertical-align:top;"

  defp style(:block_label),
    do:
      "margin:0 0 8px;font-family:#{@font_stack};font-size:14px;line-height:1.4;color:#{@muted};"

  defp style(:quote),
    do:
      "padding:16px 18px;background-color:#{@ground};border-radius:10px;font-family:#{@font_stack};font-size:16px;line-height:1.55;color:#{@ink};"

  defp style(:command),
    do:
      "padding:14px 16px;background-color:#{@ground};border-radius:10px;font-family:#{@monospace_stack};font-size:14px;line-height:1.5;color:#{@ink};word-break:break-all;"

  defp style(:button_cell),
    do: "background-color:#{@brand};border-radius:10px;"

  defp style(:button_link),
    do:
      "display:inline-block;padding:14px 26px;font-family:#{@font_stack};font-size:16px;line-height:1;font-weight:700;color:#{@ink};text-decoration:none;border-radius:10px;"

  defp style(:fallback),
    do:
      "margin:0 0 20px;font-family:#{@font_stack};font-size:13px;line-height:1.5;color:#{@muted};word-break:break-all;"

  defp style(:fallback_link), do: "color:#{@ink};text-decoration:underline;"

  defp style(:footer),
    do: "padding:20px 28px;background-color:#{@ground};"

  defp style(:footer_text),
    do:
      "margin:0 0 6px;font-family:#{@font_stack};font-size:12px;line-height:1.5;color:#{@muted};"

  defp logo_square(colour),
    do:
      "width:12px;height:12px;background-color:#{colour};border-radius:3px;font-size:0;line-height:0;"
end
