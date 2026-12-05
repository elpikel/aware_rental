defmodule AwareRental.EmailLayoutTest do
  use ExUnit.Case, async: true

  alias AwareRental.EmailLayout

  @hostile ~s{<script>alert(1)</script> <img src=x onerror=alert(2)> "cudzysłów" & <!-- komentarz}
  @escaped_hostile "&lt;script&gt;alert(1)&lt;/script&gt; &lt;img src=x onerror=alert(2)&gt; &quot;cudzysłów&quot; &amp; &lt;!-- komentarz"

  test "an email is a full Polish HTML document with one 600px container on the ground colour" do
    html =
      EmailLayout.render(%{
        heading: "Nowe zapytanie",
        preheader: "Jest nowe zapytanie.",
        footer_note: "Masz konto."
      })

    assert String.starts_with?(html, "<!DOCTYPE html>")
    assert html =~ ~r{<html[^>]* lang="pl">}
    assert html =~ ~s(<meta charset="utf-8">)
    assert html =~ ~s(<meta name="viewport" content="width=device-width, initial-scale=1">)
    assert html =~ "<title>Nowe zapytanie</title>"
    assert count(html, ~s(width="600")) == 1
    assert count(html, "max-width:600px") == 1
    assert html =~ ~s(bgcolor="#F4F7F6")
    refute html =~ "<style"
    refute html =~ "<svg"
    refute html =~ "<img"
    refute html =~ "<link"
  end

  test "the header carries the logo mark of three white squares and one brand green square and the wordmark" do
    html = EmailLayout.render(%{heading: "Nagłówek", preheader: "Wstęp.", footer_note: "Powód."})

    assert html =~ ~s(bgcolor="#1F3A3D")
    assert count(html, ~s(width="12" height="12" bgcolor="#FFFFFF")) == 3
    assert count(html, ~s(width="12" height="12" bgcolor="#2FCF9F")) == 1

    assert html =~
             ~s(<span style="font-weight:800;">Aware</span><span style="font-weight:500;">Rental</span>)
  end

  test "the heading, preheader, paragraphs and footer note are written out with the site line in the footer" do
    html =
      EmailLayout.render(%{
        heading: "Ustaw hasło",
        preheader: "Ustaw hasło do panelu.",
        paragraphs: ["Dzień dobry Anna,", "otwórz link."],
        closing_paragraphs: ["Link działa tylko raz."],
        footer_note: "Masz konto w panelu właściciela."
      })

    assert html =~ ~r{<h1 style="[^"]*">Ustaw hasło</h1>}
    assert html =~ ~r{<div style="display:none;[^"]*">Ustaw hasło do panelu\.</div>}
    assert html =~ ~r{<p[^>]* style="[^"]*">Dzień dobry Anna,</p>}
    assert html =~ ~r{<p[^>]* style="[^"]*">otwórz link\.</p>}
    assert html =~ ~r{<p[^>]* style="[^"]*">\s*Link działa tylko raz\.\s*</p>}

    assert html =~
             "AwareRental. Powierzchnie magazynowe i produkcyjne bezpośrednio od właścicieli."

    assert html =~ ~r{<p[^>]* style="[^"]*">Masz konto w panelu właściciela\.</p>}
  end

  test "facts are rows of a muted label and a bold value" do
    html =
      EmailLayout.render(%{
        heading: "Nagłówek",
        preheader: "Wstęp.",
        facts: [
          %{label: "Źródło", value: "Prośba o wizytę"},
          %{label: "Firma", value: "Logistyka Sp. z o.o."}
        ],
        footer_note: "Powód."
      })

    assert html =~
             ~r{<td style="[^"]*color:#55696B;[^"]*">Źródło</td>\s*<td style="[^"]*font-weight:700;[^"]*">Prośba o wizytę</td>}

    assert html =~
             ~r{<td style="[^"]*">Firma</td>\s*<td style="[^"]*">Logistyka Sp\. z o\.o\.</td>}

    assert count(html, "border-bottom:1px solid #DFE7E6") == 4
  end

  test "a quote keeps its line breaks as br elements under its label" do
    html =
      EmailLayout.render(%{
        heading: "Nagłówek",
        preheader: "Wstęp.",
        quote: %{label: "Wiadomość", text: "Czy jest rampa?\nPilne.\r\nDziękuję."},
        footer_note: "Powód."
      })

    assert html =~ ~r{<p[^>]* style="[^"]*">Wiadomość</p>}
    assert html =~ ~r{Czy jest rampa\?\s*<br>Pilne\.\s*<br>Dziękuję\.}
    assert count(html, "<br>") == 2
  end

  test "a command is shown as text in a monospace block under its label" do
    html =
      EmailLayout.render(%{
        heading: "Nagłówek",
        preheader: "Wstęp.",
        command: %{
          label: "Zatwierdź poleceniem:",
          text: "mix aware_rental.approve_owner 'anna@firma.pl'"
        },
        footer_note: "Powód."
      })

    assert html =~ ~r{<p[^>]* style="[^"]*">Zatwierdź poleceniem:</p>}

    assert html =~
             ~r{<td bgcolor="#F4F7F6" style="[^"]*monospace[^"]*">mix aware_rental\.approve_owner &#39;anna@firma\.pl&#39;</td>}
  end

  test "an action is a brand green button linking to the URL with the URL written out underneath" do
    url = "https://awarerental.example/panel/zapytania?z=1&status=new"

    html =
      EmailLayout.render(%{
        heading: "Nagłówek",
        preheader: "Wstęp.",
        action: %{label: "Odpowiedz w panelu", url: url},
        footer_note: "Powód."
      })

    escaped_url = "https://awarerental.example/panel/zapytania?z=1&amp;status=new"

    assert html =~ ~s(<td bgcolor="#2FCF9F" style="background-color:#2FCF9F;border-radius:10px;">)

    assert html =~
             ~r{<a href="#{Regex.escape(escaped_url)}" style="[^"]*color:#1F3A3D;[^"]*">Odpowiedz w panelu</a>}

    assert html =~
             ~r{<a href="#{Regex.escape(escaped_url)}" style="[^"]*">#{Regex.escape(escaped_url)}</a>}

    assert count(html, "<a href=") == 2
  end

  test "without facts, quote, command or action none of them is rendered" do
    html =
      EmailLayout.render(%{
        heading: "Nagłówek",
        preheader: "Wstęp.",
        paragraphs: ["Akapit."],
        facts: [],
        quote: nil,
        action: nil,
        footer_note: "Powód."
      })

    refute html =~ "border-bottom"
    refute html =~ "<br"
    refute html =~ "monospace"
    refute html =~ "<a "
    refute html =~ "#2FCF9F;border-radius:10px"
  end

  test "every value is escaped" do
    html =
      EmailLayout.render(%{
        heading: @hostile,
        preheader: @hostile,
        paragraphs: [@hostile],
        facts: [%{label: @hostile, value: @hostile}],
        quote: %{label: @hostile, text: @hostile},
        command: %{label: @hostile, text: @hostile},
        action: %{label: @hostile, url: "https://awarerental.example/haslo/abc"},
        closing_paragraphs: [@hostile],
        footer_note: @hostile
      })

    assert count(html, @escaped_hostile) == 13
    refute html =~ "<script"
    refute html =~ "<img"
    refute html =~ "<!--"
    refute html =~ ~s("cudzysłów")
  end

  defp count(html, fragment), do: html |> String.split(fragment) |> length() |> Kernel.-(1)
end
