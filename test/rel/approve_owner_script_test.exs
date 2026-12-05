defmodule AwareRental.ApproveOwnerScriptTest do
  use ExUnit.Case, async: true

  @script Path.expand("../../rel/overlays/bin/approve_owner", __DIR__)
  @usage "Użycie (usage): bin/approve_owner EMAIL\n"

  test "the release approval script refuses an address with characters an email cannot have" do
    for hostile <- [
          "a'b@firma.pl",
          ~s{a"b@firma.pl},
          "a\#{System.halt()}@firma.pl",
          "a;reboot@firma.pl",
          "a$(id)@firma.pl",
          "a b@firma.pl",
          "a\\b@firma.pl"
        ] do
      assert System.cmd("sh", [@script, hostile], stderr_to_stdout: true) ==
               {"Nieprawidłowy adres e-mail (invalid email): dozwolone są litery, cyfry i . _ % + - @\n",
                64}
    end
  end

  test "the release approval script needs exactly one non-empty address" do
    for arguments <- [[], [""], ["anna@firma.pl", "jan@firma.pl"]] do
      assert System.cmd("sh", [@script | arguments], stderr_to_stdout: true) == {@usage, 64}
    end
  end
end
