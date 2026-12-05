defmodule AwareRental.Accounts.TeamNotifierTest do
  use AwareRental.DataCase, async: false

  import AwareRental.AccountsFixtures
  import Swoosh.TestAssertions

  alias AwareRental.Accounts

  test "the registration email shows the release command in production, with the address in single quotes" do
    use_approve_owner_command("/app/bin/approve_owner")
    user = unapproved_user_fixture(%{email: "-anna+magazyn@firma.pl", password: nil})

    Accounts.deliver_team_email(%{email: :owner_registration, user_id: user.id})

    assert_email_sent(fn sent ->
      refute sent.text_body =~ "mix aware_rental.approve_owner"

      assert sent.text_body =~
               "Po weryfikacji firmy zatwierdź konto poleceniem:\n/app/bin/approve_owner '-anna+magazyn@firma.pl'\n"

      assert sent.html_body =~
               ~r{<td[^>]*monospace[^>]*>/app/bin/approve_owner &#39;-anna\+magazyn@firma\.pl&#39;</td>}
    end)
  end

  test "the registration email shows the Mix task outside production" do
    user = unapproved_user_fixture(%{email: "anna@firma.pl", password: nil})

    Accounts.deliver_team_email(%{email: :owner_registration, user_id: user.id})

    assert_email_sent(text_body: ~r/\nmix aware_rental\.approve_owner 'anna@firma\.pl'\n/)
  end

  defp use_approve_owner_command(command) do
    previous = Application.fetch_env!(:aware_rental, :approve_owner_command)
    Application.put_env(:aware_rental, :approve_owner_command, command)
    on_exit(fn -> Application.put_env(:aware_rental, :approve_owner_command, previous) end)
  end
end
