defmodule AwareRental.Mailer do
  use Swoosh.Mailer, otp_app: :aware_rental

  def failure_type(%{__exception__: true, __struct__: exception}), do: inspect(exception)
  def failure_type(reason) when is_atom(reason), do: inspect(reason)
  def failure_type({reason, _details}) when is_atom(reason), do: inspect(reason)
  def failure_type({status, _body}) when is_integer(status), do: "HTTP #{status}"
  def failure_type(_reason), do: "unknown"
end
