defmodule Mix.Tasks.AwareRental.ApproveOwnerTest do
  use AwareRental.DataCase, async: false

  import AwareRental.AccountsFixtures
  import Swoosh.TestAssertions

  alias AwareRental.Accounts.User
  alias Mix.Tasks.AwareRental.ApproveOwner

  test "approving an Owner by email sets the approval date, emails a set-password link and says so" do
    use_process_shell()
    user = unapproved_user_fixture(%{email: "anna@firma.pl", password: nil})

    ApproveOwner.run(["anna@firma.pl"])

    assert_received {:mix_shell, :info,
                     [
                       "Zatwierdzono anna@firma.pl; wysłano link do ustawienia hasła (approved, link sent)."
                     ]}

    assert %User{approved_at: %DateTime{}} = Repo.reload!(user)
    assert_received {:email, sent}
    assert sent.to == [{"", "anna@firma.pl"}]
    assert sent.text_body =~ "\n#{AwareRentalWeb.Endpoint.url()}/haslo/"
  end

  test "approving an already approved Owner without a password sends a fresh link and says so" do
    use_process_shell()
    user_fixture(%{email: "anna@firma.pl", password: nil})

    ApproveOwner.run(["anna@firma.pl"])

    assert_received {:mix_shell, :info,
                     [
                       "anna@firma.pl był już zatwierdzony; wysłano nowy link do ustawienia hasła (already approved, new link sent)."
                     ]}

    assert_received {:email, %{subject: "Ustaw hasło do AwareRental"}}
  end

  test "approving an Owner who has a password changes nothing and says so" do
    use_process_shell()
    user_fixture(%{email: "anna@firma.pl"})

    ApproveOwner.run(["anna@firma.pl"])

    assert_received {:mix_shell, :info,
                     [
                       "anna@firma.pl jest już zatwierdzony i ma hasło; nic nie zmieniono (already active, nothing changed)."
                     ]}

    refute_email_sent()
  end

  test "an unknown email fails with a clear message and sends nothing" do
    assert_raise Mix.Error,
                 "Nie ma użytkownika z adresem nikt@firma.pl (no user with this email).",
                 fn -> ApproveOwner.run(["nikt@firma.pl"]) end

    refute_email_sent()
  end

  test "an address starting with a hyphen is looked up as an email, not read as an option" do
    use_process_shell()
    user = unapproved_user_fixture(%{email: "-x@a.pl", password: nil})

    ApproveOwner.run(["-x@a.pl"])

    assert_received {:mix_shell, :info,
                     [
                       "Zatwierdzono -x@a.pl; wysłano link do ustawienia hasła (approved, link sent)."
                     ]}

    assert %User{approved_at: %DateTime{}} = Repo.reload!(user)
  end

  test "an unknown address starting with a hyphen fails as not found and sends nothing" do
    assert_raise Mix.Error,
                 "Nie ma użytkownika z adresem -y@a.pl (no user with this email).",
                 fn -> ApproveOwner.run(["-y@a.pl"]) end

    refute_email_sent()
  end

  test "a missing or extra argument fails with the usage" do
    for arguments <- [[], ["anna@firma.pl", "jan@firma.pl"]] do
      assert_raise Mix.Error, "Użycie (usage): mix aware_rental.approve_owner EMAIL", fn ->
        ApproveOwner.run(arguments)
      end
    end
  end

  defp use_process_shell do
    Mix.shell(Mix.Shell.Process)
    on_exit(fn -> Mix.shell(Mix.Shell.IO) end)
  end
end
