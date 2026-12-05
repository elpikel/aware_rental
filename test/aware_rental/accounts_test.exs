defmodule AwareRental.AccountsTest do
  use AwareRental.DataCase, async: true
  use Oban.Testing, repo: AwareRental.Repo

  import AwareRental.AccountsFixtures
  import Swoosh.TestAssertions

  alias AwareRental.Accounts
  alias AwareRental.Accounts.CallRequest
  alias AwareRental.Accounts.Scope
  alias AwareRental.Accounts.User
  alias AwareRental.Owners.Owner
  alias AwareRental.PropertiesFixtures
  alias AwareRental.Workers.DeliverTeamEmail

  @sender {"AwareRental", "kontakt@awarerental.example"}
  @team [{"", "zespol@awarerental.example"}]
  @hostile ~s{<script>alert(1)</script> <img src=x onerror=alert(2)> "cudzysłów" & <!-- komentarz}
  @escaped_hostile "&lt;script&gt;alert(1)&lt;/script&gt; &lt;img src=x onerror=alert(2)&gt; &quot;cudzysłów&quot; &amp; &lt;!-- komentarz"

  test "an approved user signs in with the right email and password" do
    %User{id: user_id} = user = user_fixture()

    assert %User{id: ^user_id} =
             Accounts.get_user_by_email_and_password(user.email, valid_user_password())
  end

  test "the sign-in email is matched regardless of letter case" do
    %User{id: user_id} = user_fixture(%{email: "anna.nowak@firma.pl"})

    assert %User{id: ^user_id} =
             Accounts.get_user_by_email_and_password("Anna.Nowak@Firma.pl", valid_user_password())
  end

  test "a wrong password, an unknown email and an unapproved user all find nobody" do
    user = user_fixture()
    unapproved_user = unapproved_user_fixture()

    assert Accounts.get_user_by_email_and_password(user.email, "złe hasło 12345") == nil

    assert Accounts.get_user_by_email_and_password("nikt@firma.pl", valid_user_password()) ==
             nil

    assert Accounts.get_user_by_email_and_password(
             unapproved_user.email,
             valid_user_password()
           ) == nil
  end

  test "a session token finds its approved user together with the user's Owner" do
    owner = PropertiesFixtures.owner_fixture(%{name: "Panattoni"})
    %User{id: user_id} = user = user_fixture(%{owner: owner})

    token = Accounts.generate_user_session_token(user)

    assert %{user: %User{id: ^user_id} = found_user, inserted_at: %DateTime{}} =
             Accounts.get_user_by_session_token(token)

    assert found_user.owner.name == "Panattoni"
  end

  test "a session token of a user whose approval was withdrawn finds nobody" do
    user = user_fixture()
    token = Accounts.generate_user_session_token(user)

    user |> Ecto.Changeset.change(approved_at: nil) |> Repo.update!()

    assert Accounts.get_user_by_session_token(token) == nil
  end

  test "an unknown or expired session token finds nobody" do
    user = user_fixture()
    token = Accounts.generate_user_session_token(user)

    assert Accounts.get_user_by_session_token(:crypto.strong_rand_bytes(32)) == nil

    age_user_tokens(user, 15 * 24)

    assert Accounts.get_user_by_session_token(token) == nil
  end

  test "a deleted session token finds nobody" do
    user = user_fixture()
    token = Accounts.generate_user_session_token(user)

    assert Accounts.delete_user_session_token(token) == :ok
    assert Accounts.get_user_by_session_token(token) == nil
  end

  test "the scope of a user carries the user and their Owner" do
    owner = PropertiesFixtures.owner_fixture(%{name: "Panattoni"})
    %User{id: user_id} = user = user_fixture(%{owner: owner})

    owner_id = owner.id

    assert %Scope{user: %User{id: ^user_id}, owner: %{id: ^owner_id, name: "Panattoni"}} =
             Scope.for_user(user)
  end

  test "the set-password email goes to the user's address with the link and its validity" do
    user = user_fixture(%{email: "anna@firma.pl", name: "Anna Nowak"})

    assert {:ok, email} =
             Accounts.deliver_set_password_instructions(user, &"https://example.com/haslo/#{&1}")

    assert email.to == [{"", "anna@firma.pl"}]
    assert email.from == @sender
    assert email.subject == "Ustaw hasło do AwareRental"
    assert email.text_body =~ "https://example.com/haslo/"
    assert email.text_body =~ "Link jest ważny przez 24\u00A0godz. i działa tylko raz."
  end

  test "the set-password email has an HTML version with a button to the exact link and its validity" do
    user = user_fixture(%{email: "anna@firma.pl", name: "Anna Nowak"})

    assert {:ok, email} =
             Accounts.deliver_set_password_instructions(user, &"https://example.com/haslo/#{&1}")

    [url] = Regex.run(~r{https://example\.com/haslo/[A-Za-z0-9_-]+}, email.text_body)

    assert email.html_body =~ ~r{<h1[^>]*>Ustaw hasło</h1>}
    assert email.html_body =~ ~r{<p[^>]*>Dzień dobry Anna Nowak,</p>}

    assert Regex.scan(~r{<a href="([^"]*)"}, email.html_body, capture: :all_but_first) == [
             [url],
             [url]
           ]

    assert email.html_body =~ ~r{<a href="#{Regex.escape(url)}"[^>]*>Ustaw hasło</a>}
    assert email.html_body =~ ~r{<a href="#{Regex.escape(url)}"[^>]*>#{Regex.escape(url)}</a>}
    assert email.html_body =~ "Link jest ważny przez 24 godz. i działa tylko raz."
  end

  test "a password reset for an approved user emails a set-password link" do
    user = user_fixture(%{email: "anna@firma.pl"})

    assert Accounts.request_password_reset(user.email, &"https://example.com/haslo/#{&1}") == :ok

    assert_email_sent(to: [{"", "anna@firma.pl"}], subject: "Ustaw hasło do AwareRental")
  end

  test "a password reset for an unknown email sends nothing and answers the same" do
    assert Accounts.request_password_reset("nikt@firma.pl", &"https://example.com/haslo/#{&1}") ==
             :ok

    refute_email_sent()
  end

  test "a password reset for an unapproved user sends nothing" do
    user = unapproved_user_fixture()

    assert Accounts.request_password_reset(user.email, &"https://example.com/haslo/#{&1}") == :ok

    refute_email_sent()
  end

  test "a password reset with an email that is not text sends nothing" do
    assert Accounts.request_password_reset(%{"x" => "y"}, &"https://example.com/haslo/#{&1}") ==
             :ok

    assert Accounts.request_password_reset(nil, &"https://example.com/haslo/#{&1}") == :ok

    refute_email_sent()
  end

  test "a set-password token finds its user" do
    %User{id: user_id} = user = user_fixture()
    token = set_password_token_fixture(user)

    assert %User{id: ^user_id} = Accounts.get_user_by_set_password_token(token)
  end

  test "a set-password token older than 24 hours finds nobody" do
    user = user_fixture()
    token = set_password_token_fixture(user)

    age_user_tokens(user, 25)

    assert Accounts.get_user_by_set_password_token(token) == nil
  end

  test "a made-up, malformed or session token is not a set-password token" do
    user = user_fixture()
    session_token = Accounts.generate_user_session_token(user)

    assert Accounts.get_user_by_set_password_token(Base.url_encode64("made up", padding: false)) ==
             nil

    assert Accounts.get_user_by_set_password_token("%%%not-base64%%%") == nil
    assert Accounts.get_user_by_set_password_token(Base.url_encode64(session_token)) == nil
    assert Accounts.get_user_by_set_password_token(nil) == nil
  end

  test "a set-password token of an unapproved user finds nobody" do
    user = unapproved_user_fixture()
    token = set_password_token_fixture(user)

    assert Accounts.get_user_by_set_password_token(token) == nil
  end

  test "setting a password stores it and deletes all of the user's links and sessions" do
    user = user_fixture()
    session_token = Accounts.generate_user_session_token(user)
    set_password_token_fixture(user)

    assert {:ok, %{user: %User{}, deleted_session_tokens: [^session_token]}} =
             Accounts.set_user_password(user, %{
               "password" => "nowe hasło właściciela",
               "password_confirmation" => "nowe hasło właściciela"
             })

    assert %User{} = Accounts.get_user_by_email_and_password(user.email, "nowe hasło właściciela")
    assert Accounts.get_user_by_email_and_password(user.email, valid_user_password()) == nil
    assert user_token_count(user) == 0
  end

  test "a too short password or a mismatched confirmation is refused and nothing is stored" do
    user = user_fixture()
    Accounts.generate_user_session_token(user)

    assert {:error, short_changeset} =
             Accounts.set_user_password(user, %{
               "password" => "krótkie",
               "password_confirmation" => "krótkie"
             })

    assert errors_on(short_changeset) == %{
             password: ["Hasło musi mieć co najmniej 12 znaków"]
           }

    assert {:error, mismatched_changeset} =
             Accounts.set_user_password(user, %{
               "password" => "nowe hasło właściciela",
               "password_confirmation" => "inne hasło właściciela"
             })

    assert errors_on(mismatched_changeset) == %{password_confirmation: ["Hasła się nie zgadzają"]}

    assert %User{} = Accounts.get_user_by_email_and_password(user.email, valid_user_password())
    assert user_token_count(user) == 1
  end

  test "a password longer than 72 bytes is refused" do
    user = user_fixture()
    password = String.duplicate("a", 73)

    assert {:error, changeset} =
             Accounts.set_user_password(user, %{
               "password" => password,
               "password_confirmation" => password
             })

    assert errors_on(changeset) == %{password: ["Hasło jest zbyt długie"]}
  end

  test "a password that is not text is refused with the Polish message" do
    user = user_fixture()

    assert {:error, changeset} =
             Accounts.set_user_password(user, %{
               "password" => %{"x" => "y"},
               "password_confirmation" => ["a"]
             })

    assert errors_on(changeset) == %{
             password: ["Nieprawidłowa wartość"],
             password_confirmation: ["Hasła się nie zgadzają"]
           }
  end

  test "the password form changeset validates without hashing" do
    user = user_fixture()

    changeset =
      Accounts.change_user_password(user, %{
        "password" => "nowe hasło właściciela",
        "password_confirmation" => "nowe hasło właściciela"
      })

    assert changeset.valid?
    assert Ecto.Changeset.get_change(changeset, :password) == "nowe hasło właściciela"
    assert Ecto.Changeset.get_change(changeset, :hashed_password) == nil
  end

  test "a registration stores an Owner named after the company and its unapproved user without a password" do
    email = unique_user_email()

    assert Accounts.register_owner_user(registration_attrs(%{"email" => email})) ==
             {:ok, :accepted}

    user = User |> Repo.get_by!(email: email) |> Repo.preload(:owner)

    assert %{name: "Anna Nowak", phone: "+48 600 100 200", approved_at: nil} = user
    assert user.hashed_password == nil
    assert user.owner.name == "Magazyny Nowak Sp. z o.o."
  end

  test "a registration enqueues one team email job holding only the new user's id and sends nothing at once" do
    email = unique_user_email()

    assert Accounts.register_owner_user(registration_attrs(%{"email" => email})) ==
             {:ok, :accepted}

    user = Repo.get_by!(User, email: email)

    assert [%Oban.Job{args: args, queue: "mailers", max_attempts: 5}] =
             all_enqueued(worker: DeliverTeamEmail)

    assert args == %{"email" => "owner_registration", "user_id" => user.id}
    refute inspect(args) =~ "@"
    refute_email_sent()
  end

  test "a registration emails the applicant's details to the AwareRental team" do
    email = unique_user_email()

    Accounts.register_owner_user(registration_attrs(%{"email" => email}))

    Oban.drain_queue(queue: :mailers)

    assert_received {:email, sent}
    assert sent.to == @team
    assert sent.from == @sender
    assert sent.subject == "Nowe zgłoszenie właściciela"
    assert sent.reply_to == nil
    assert sent.cc == []

    assert sent.text_body == """
           Nowe zgłoszenie konta właściciela na AwareRental.

           Firma: Magazyny Nowak Sp. z o.o.
           Imię i nazwisko: Anna Nowak
           E-mail: #{email}
           Telefon: +48 600 100 200

           Po weryfikacji firmy zatwierdź konto poleceniem:
           mix aware_rental.approve_owner '#{email}'
           """
  end

  test "the registration email has an HTML version with the applicant's details and the approval command" do
    email = unique_user_email()

    Accounts.register_owner_user(registration_attrs(%{"email" => email}))

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(fn sent ->
      refute sent.html_body =~ "<a href="
      assert sent.subject == "Nowe zgłoszenie właściciela"
      assert sent.html_body =~ ~r{<h1[^>]*>Nowe zgłoszenie właściciela</h1>}
      assert sent.html_body =~ fact_row("Firma", "Magazyny Nowak Sp. z o.o.")
      assert sent.html_body =~ fact_row("Imię i nazwisko", "Anna Nowak")
      assert sent.html_body =~ fact_row("E-mail", email)
      assert sent.html_body =~ fact_row("Telefon", "+48 600 100 200")
      assert sent.html_body =~ ~r{<p[^>]*>Po weryfikacji firmy zatwierdź konto poleceniem:</p>}

      assert sent.html_body =~
               ~r{<td[^>]*monospace[^>]*>mix aware_rental\.approve_owner &#39;#{Regex.escape(email)}&#39;</td>}
    end)
  end

  test "the applicant's company and name are escaped in the registration email HTML" do
    Accounts.register_owner_user(registration_attrs(%{"company" => @hostile, "name" => @hostile}))

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(fn sent ->
      refute sent.html_body =~ "<script"
      refute sent.html_body =~ "<img"
      refute sent.html_body =~ "<!--"
      assert sent.html_body =~ fact_row("Firma", @escaped_hostile)
      assert sent.html_body =~ fact_row("Imię i nazwisko", @escaped_hostile)
    end)
  end

  test "registration fields are trimmed before they are stored" do
    email = unique_user_email()

    Accounts.register_owner_user(%{
      "company" => "  Magazyny Nowak  ",
      "name" => " Anna Nowak ",
      "email" => " #{email} ",
      "phone" => " 600 100 200 "
    })

    user = User |> Repo.get_by!(email: email) |> Repo.preload(:owner)

    assert %{name: "Anna Nowak", phone: "600 100 200"} = user
    assert user.owner.name == "Magazyny Nowak"
  end

  test "a registration missing any field stores nothing, sends nothing and has an error on each field" do
    assert {:error, changeset} =
             Accounts.register_owner_user(%{
               "company" => "",
               "name" => " ",
               "email" => nil,
               "phone" => ""
             })

    assert errors_on(changeset) == %{
             company: ["Uzupełnij to pole"],
             name: ["Uzupełnij to pole"],
             email: ["Uzupełnij to pole"],
             phone: ["Uzupełnij to pole"]
           }

    assert Repo.aggregate(User, :count) == 0
    assert Repo.aggregate(Owner, :count) == 0
    refute_email_sent()
  end

  test "a registration with a malformed email stores nothing" do
    assert {:error, changeset} =
             Accounts.register_owner_user(registration_attrs(%{"email" => "anna@firma"}))

    assert errors_on(changeset) == %{email: ["Podaj adres e-mail, np. jan@firma.pl"]}
    assert Repo.aggregate(User, :count) == 0
    refute_email_sent()
  end

  test "a registration with a malformed phone stores nothing" do
    assert {:error, changeset} =
             Accounts.register_owner_user(registration_attrs(%{"phone" => "600 abc"}))

    assert errors_on(changeset) == %{phone: ["Podaj numer telefonu, np. +48 600 100 200"]}
    assert Repo.aggregate(User, :count) == 0
  end

  test "a registration with a too long company or name stores nothing" do
    too_long = String.duplicate("a", 161)

    assert {:error, changeset} =
             Accounts.register_owner_user(
               registration_attrs(%{"company" => too_long, "name" => too_long})
             )

    assert errors_on(changeset) == %{
             company: ["Najwyżej 160 znaków"],
             name: ["Najwyżej 160 znaków"]
           }
  end

  test "a registration with control characters or non-text values stores nothing" do
    assert {:error, changeset} =
             Accounts.register_owner_user(%{
               "company" => "Nowak\r\nBcc: x@y.z",
               "name" => "Anna\u0000Nowak",
               "email" => ["anna@firma.pl"],
               "phone" => %{"x" => "y"}
             })

    assert errors_on(changeset) == %{
             company: ["Usuń niedozwolone znaki"],
             name: ["Usuń niedozwolone znaki"],
             email: ["Nieprawidłowa wartość"],
             phone: ["Nieprawidłowa wartość"]
           }

    assert Repo.aggregate(User, :count) == 0
    refute_email_sent()
  end

  test "a registration with an email that already has an account stores nothing and answers the same" do
    existing_user = user_fixture(%{email: "anna@firma.pl"})
    unapproved_user = unapproved_user_fixture(%{email: "jan@firma.pl"})
    owner_count = Repo.aggregate(Owner, :count)

    for email <- ["anna@firma.pl", "ANNA@firma.pl", "jan@firma.pl"] do
      assert Accounts.register_owner_user(registration_attrs(%{"email" => email})) ==
               {:ok, :accepted}
    end

    assert Repo.aggregate(User, :count) == 2
    assert Repo.aggregate(Owner, :count) == owner_count
    assert Repo.reload!(existing_user).name == existing_user.name
    assert Repo.reload!(unapproved_user).approved_at == nil
    refute_enqueued(worker: DeliverTeamEmail)
    refute_email_sent()
  end

  test "a registration cannot set the user's Owner or approval" do
    other_owner = PropertiesFixtures.owner_fixture()
    email = unique_user_email()

    Accounts.register_owner_user(
      registration_attrs(%{
        "email" => email,
        "owner_id" => other_owner.id,
        "approved_at" => "2026-01-01T00:00:00Z",
        "hashed_password" => "x"
      })
    )

    user = Repo.get_by!(User, email: email)

    assert user.owner_id != other_owner.id
    assert user.approved_at == nil
    assert user.hashed_password == nil
  end

  test "a newly registered user can neither sign in nor reset a password" do
    email = unique_user_email()
    Accounts.register_owner_user(registration_attrs(%{"email" => email}))

    Oban.drain_queue(queue: :mailers)
    assert_received {:email, %{subject: "Nowe zgłoszenie właściciela"}}

    assert Accounts.get_user_by_email_and_password(email, valid_user_password()) == nil
    assert Accounts.request_password_reset(email, &"https://example.com/haslo/#{&1}") == :ok
    refute_email_sent()
  end

  test "the registration form changeset reports errors without storing anything" do
    changeset = Accounts.change_owner_registration(%{"email" => "anna@firma"})

    assert errors_on(changeset) == %{
             company: ["Uzupełnij to pole"],
             name: ["Uzupełnij to pole"],
             email: ["Podaj adres e-mail, np. jan@firma.pl"],
             phone: ["Uzupełnij to pole"]
           }

    assert Repo.aggregate(User, :count) == 0
  end

  test "approving a user sets the approval date and emails a set-password link" do
    user = unapproved_user_fixture(%{email: "anna@firma.pl", password: nil})

    assert Accounts.approve_user(user, &"https://example.com/haslo/#{&1}") == {:ok, :approved}

    assert %DateTime{} = Repo.reload!(user).approved_at
    assert_received {:email, sent}
    assert sent.to == [{"", "anna@firma.pl"}]
    assert sent.subject == "Ustaw hasło do AwareRental"
    assert sent.text_body =~ ~r{https://example\.com/haslo/[A-Za-z0-9_-]+}
  end

  test "approving a user sends the set-password email at once and stores no job carrying its link" do
    user = unapproved_user_fixture(%{email: "anna@firma.pl", password: nil})

    assert Accounts.approve_user(user, &"https://example.com/haslo/#{&1}") == {:ok, :approved}

    assert_email_sent(to: [{"", "anna@firma.pl"}], subject: "Ustaw hasło do AwareRental")
    assert all_enqueued() == []
  end

  test "approving an approved user without a password sends a fresh link and keeps the date" do
    approved_at = DateTime.add(DateTime.utc_now(:second), -2, :day)
    user = user_fixture(%{password: nil, approved_at: approved_at})

    assert Accounts.approve_user(user, &"https://example.com/haslo/#{&1}") ==
             {:ok, :link_resent}

    assert Repo.reload!(user).approved_at == approved_at
    assert_received {:email, %{subject: "Ustaw hasło do AwareRental"}}
  end

  test "approving a user who has set a password changes nothing and sends nothing" do
    user = user_fixture()

    assert Accounts.approve_user(user, &"https://example.com/haslo/#{&1}") ==
             {:ok, :already_active}

    assert Repo.reload!(user).approved_at == user.approved_at
    refute_email_sent()
  end

  test "a registered and approved Owner sets a password from the emailed link and signs in" do
    email = unique_user_email()
    Accounts.register_owner_user(registration_attrs(%{"email" => email}))
    user = Accounts.get_user_by_email(email)

    {:ok, :approved} = Accounts.approve_user(user, &"[TOKEN]#{&1}[TOKEN]")
    assert_received {:email, %{subject: "Ustaw hasło do AwareRental", text_body: body}}
    [_before, token | _after] = String.split(body, "[TOKEN]")

    {:ok, _result} =
      token
      |> Accounts.get_user_by_set_password_token()
      |> Accounts.set_user_password(%{
        "password" => "nowe hasło właściciela",
        "password_confirmation" => "nowe hasło właściciela"
      })

    assert %User{email: ^email} =
             Accounts.get_user_by_email_and_password(email, "nowe hasło właściciela")
  end

  test "a user is found by email regardless of letter case, and an unknown email finds nobody" do
    %User{id: user_id} = user_fixture(%{email: "anna@firma.pl"})

    assert %User{id: ^user_id} = Accounts.get_user_by_email("Anna@Firma.pl")
    assert Accounts.get_user_by_email("nikt@firma.pl") == nil
  end

  test "a call request is stored and emailed to the AwareRental team" do
    assert {:ok, %CallRequest{id: id}} =
             Accounts.create_call_request(registration_attrs(%{"email" => "anna@firma.pl"}))

    Oban.drain_queue(queue: :mailers)

    assert %CallRequest{
             company: "Magazyny Nowak Sp. z o.o.",
             name: "Anna Nowak",
             email: "anna@firma.pl",
             phone: "+48 600 100 200"
           } = Repo.get!(CallRequest, id)

    assert_received {:email, sent}
    assert sent.to == @team
    assert sent.from == @sender
    assert sent.subject == "Prośba o rozmowę"
    assert sent.reply_to == nil

    assert sent.text_body == """
           Właściciel prosi o rozmowę. Oddzwońcie na podany numer.

           Firma: Magazyny Nowak Sp. z o.o.
           Imię i nazwisko: Anna Nowak
           E-mail: anna@firma.pl
           Telefon: +48 600 100 200
           """
  end

  test "a call request enqueues one team email job holding only its id and sends nothing at once" do
    assert {:ok, %CallRequest{id: call_request_id}} =
             Accounts.create_call_request(registration_attrs(%{"email" => "anna@firma.pl"}))

    assert [%Oban.Job{args: args, queue: "mailers", max_attempts: 5}] =
             all_enqueued(worker: DeliverTeamEmail)

    assert args == %{"email" => "call_request", "call_request_id" => call_request_id}
    refute inspect(args) =~ "@"
    refute_email_sent()
  end

  test "the call request email has an HTML version with the caller's details" do
    Accounts.create_call_request(registration_attrs(%{"email" => "anna@firma.pl"}))

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(fn sent ->
      refute sent.html_body =~ "<a href="
      assert sent.subject == "Prośba o rozmowę"
      assert sent.html_body =~ ~r{<h1[^>]*>Prośba o rozmowę</h1>}

      assert sent.html_body =~
               ~r{<p[^>]*>Właściciel prosi o rozmowę\. Oddzwońcie na podany numer\.</p>}

      assert sent.html_body =~ fact_row("Firma", "Magazyny Nowak Sp. z o.o.")
      assert sent.html_body =~ fact_row("Imię i nazwisko", "Anna Nowak")
      assert sent.html_body =~ fact_row("E-mail", "anna@firma.pl")
      assert sent.html_body =~ fact_row("Telefon", "+48 600 100 200")
    end)
  end

  test "a call request creates no account" do
    Accounts.create_call_request(registration_attrs(%{"email" => "anna@firma.pl"}))

    assert Accounts.get_user_by_email("anna@firma.pl") == nil
  end

  test "an invalid call request stores nothing and sends nothing" do
    assert {:error, changeset} =
             Accounts.create_call_request(registration_attrs(%{"phone" => "", "name" => "A\tB"}))

    assert errors_on(changeset) == %{
             phone: ["Uzupełnij to pole"],
             name: ["Usuń niedozwolone znaki"]
           }

    assert Repo.aggregate(CallRequest, :count) == 0
    refute_enqueued(worker: DeliverTeamEmail)
    refute_email_sent()
  end

  defp fact_row(label, value),
    do: ~r{>#{Regex.escape(label)}</td>\s*<td[^>]*>#{Regex.escape(value)}</td>}

  defp registration_attrs(overrides) do
    Map.merge(
      %{
        "company" => "Magazyny Nowak Sp. z o.o.",
        "name" => "Anna Nowak",
        "email" => unique_user_email(),
        "phone" => "+48 600 100 200"
      },
      overrides
    )
  end

  test "an Owner's user ids list only that Owner's approved users, oldest account first" do
    owner = PropertiesFixtures.owner_fixture()
    first = user_fixture(%{owner: owner})
    unapproved_user_fixture(%{owner: owner})
    second = user_fixture(%{owner: owner})
    user_fixture()

    assert Accounts.list_owner_user_ids(owner.id) == [first.id, second.id]
    assert Accounts.list_owner_user_ids(PropertiesFixtures.owner_fixture().id) == []
  end

  test "an Owner user's email is found only for that Owner's approved user" do
    owner = PropertiesFixtures.owner_fixture()
    approved = user_fixture(%{owner: owner})
    unapproved = unapproved_user_fixture(%{owner: owner})
    foreign = user_fixture()

    assert Accounts.get_owner_user_email(owner.id, approved.id) == approved.email
    assert Accounts.get_owner_user_email(owner.id, unapproved.id) == nil
    assert Accounts.get_owner_user_email(owner.id, foreign.id) == nil
  end
end
