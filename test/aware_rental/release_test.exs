defmodule AwareRental.ReleaseTest do
  use AwareRental.DataCase, async: true

  import AwareRental.AccountsFixtures
  import ExUnit.CaptureIO
  import Swoosh.TestAssertions

  alias AwareRental.Accounts.User
  alias AwareRental.Release

  test "approving an Owner by email in a release sets the approval date, emails a set-password link and says so" do
    user = unapproved_user_fixture(%{email: "anna@firma.pl", password: nil})

    output = capture_io(fn -> Release.approve_owner("anna@firma.pl") end)

    assert output ==
             "Zatwierdzono anna@firma.pl; wysłano link do ustawienia hasła (approved, link sent).\n"

    assert %User{approved_at: %DateTime{}} = Repo.reload!(user)
    assert_received {:email, sent}
    assert sent.to == [{"", "anna@firma.pl"}]
    assert sent.subject == "Ustaw hasło do AwareRental"
    assert sent.text_body =~ "\n#{AwareRentalWeb.Endpoint.url()}/haslo/"
  end

  test "approving an already approved Owner without a password in a release sends a fresh link and says so" do
    user_fixture(%{email: "anna@firma.pl", password: nil})

    output = capture_io(fn -> Release.approve_owner("anna@firma.pl") end)

    assert output ==
             "anna@firma.pl był już zatwierdzony; wysłano nowy link do ustawienia hasła (already approved, new link sent).\n"

    assert_received {:email, %{subject: "Ustaw hasło do AwareRental"}}
  end

  test "approving an Owner who has a password in a release changes nothing and says so" do
    user_fixture(%{email: "anna@firma.pl"})

    output = capture_io(fn -> Release.approve_owner("anna@firma.pl") end)

    assert output ==
             "anna@firma.pl jest już zatwierdzony i ma hasło; nic nie zmieniono (already active, nothing changed).\n"

    refute_email_sent()
  end

  test "approving an unknown email in a release fails with a clear message and sends nothing" do
    assert_raise RuntimeError,
                 "Nie ma użytkownika z adresem nikt@firma.pl (no user with this email).",
                 fn -> Release.approve_owner("nikt@firma.pl") end

    refute_email_sent()
  end

  test "approving a malformed address in a release fails before any lookup and sends nothing" do
    for malformed <- [
          ~s{a"b@firma.pl},
          "a\#{1}@firma.pl",
          "anna@firma",
          "",
          String.duplicate("a", 155) <> "@firma.pl"
        ] do
      assert_raise RuntimeError, "Nieprawidłowy adres e-mail (invalid email).", fn ->
        Release.approve_owner(malformed)
      end
    end

    refute_email_sent()
  end
end
