defmodule AwareRental.Validations do
  @moduledoc false

  import Ecto.Changeset

  @control_characters ~r/\p{C}/u
  @control_characters_except_line_breaks ~r/(?![\r\n])\p{C}/u
  @email_format ~r/\A[A-Za-z0-9._%+-]+@(?:[A-Za-z0-9-]+\.)+[A-Za-z]{2,}\z/
  @max_email_length 160
  @max_phone_length 20
  @phone_format ~r/\A[0-9 +\-()]{7,#{@max_phone_length}}\z/
  @min_phone_digits 7
  @max_area_m2 10_000_000
  @max_rate_eur_m2 1000

  def invalid_value_message(_field, _metadata), do: "Nieprawidłowa wartość"

  def max_email_length, do: @max_email_length

  def max_phone_length, do: @max_phone_length

  def max_rate_eur_m2, do: @max_rate_eur_m2

  def strip_control_characters(text) when is_binary(text),
    do: String.replace(text, @control_characters, "")

  def trim_text(changeset, fields) when is_list(fields) do
    Enum.reduce(fields, changeset, fn field, changeset ->
      update_change(changeset, field, &trim/1)
    end)
  end

  def validate_required_fields(changeset, fields) when is_list(fields) do
    validate_required(changeset, fields, message: "Uzupełnij to pole")
  end

  def validate_text(changeset, fields, max: max_length) when is_list(fields) do
    Enum.reduce(fields, changeset, fn field, changeset ->
      changeset
      |> reject_matching(field, @control_characters)
      |> validate_max_length(field, max_length)
    end)
  end

  def validate_multiline_text(changeset, field, max: max_length) do
    changeset
    |> reject_matching(field, @control_characters_except_line_breaks)
    |> validate_max_length(field, max_length)
  end

  def valid_email?(email) when is_binary(email),
    do: String.length(email) <= @max_email_length and Regex.match?(@email_format, email)

  def validate_email(changeset, field) do
    changeset
    |> validate_format(field, @email_format, message: "Podaj adres e-mail, np. jan@firma.pl")
    |> validate_max_length(field, @max_email_length)
  end

  def validate_phone(changeset, field) do
    validate_change(changeset, field, fn ^field, phone ->
      if phone_number?(phone),
        do: [],
        else: [{field, "Podaj numer telefonu, np. +48 600 100 200"}]
    end)
  end

  def validate_area(changeset, field, options \\ []) do
    changeset
    |> validate_area_minimum(field, Keyword.get(options, :allow_zero, false))
    |> validate_number(field,
      less_than_or_equal_to: @max_area_m2,
      message: "Ta powierzchnia jest zbyt duża"
    )
  end

  defp validate_area_minimum(changeset, field, false) do
    validate_number(changeset, field,
      greater_than: 0,
      message: "Podaj powierzchnię większą od zera"
    )
  end

  defp validate_area_minimum(changeset, field, true) do
    validate_number(changeset, field,
      greater_than_or_equal_to: 0,
      message: "Podaj powierzchnię nie mniejszą od zera"
    )
  end

  defp reject_matching(changeset, field, pattern) do
    validate_change(changeset, field, fn ^field, text ->
      if Regex.match?(pattern, text),
        do: [{field, "Usuń niedozwolone znaki"}],
        else: []
    end)
  end

  defp validate_max_length(changeset, field, max_length) do
    validate_length(changeset, field, max: max_length, message: "Najwyżej %{count} znaków")
  end

  defp phone_number?(phone) do
    Regex.match?(@phone_format, phone) and digit_count(phone) >= @min_phone_digits
  end

  defp digit_count(phone), do: phone |> String.replace(~r/[^0-9]/, "") |> String.length()

  defp trim(nil), do: nil
  defp trim(text) when is_binary(text), do: String.trim(text)
end
