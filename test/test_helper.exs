ExUnit.start()

ExUnit.after_suite(fn _results ->
  :aware_rental |> Application.fetch_env!(:uploads_dir) |> File.rm_rf!()
end)

Ecto.Adapters.SQL.Sandbox.mode(AwareRental.Repo, :manual)
