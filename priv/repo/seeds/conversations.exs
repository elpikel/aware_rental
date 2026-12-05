# Example Inquiries, Space Requests and availability dates for local development only.
# Never load this data in production. People and companies are made up; every email
# address ends in .example. Days are counted back from the day the seeds run.
%{
  # Inquiries sent to the demo Owner (Panattoni) from its Property pages, after the
  # design's Inquiries board. `reply` and `visit_proposed` are the Owner's answers,
  # `status` the status set afterwards.
  inquiries: [
    %{
      property: "Panattoni Park Pruszków VI",
      days_ago: 1,
      attrs: %{
        kind: :message,
        name: "Karolina Zielińska",
        company: "Firma e-commerce",
        email: "k.zielinska@sklep-internetowy.example",
        area_needed_m2: 2380,
        move_in: :now,
        message:
          "Dzień dobry, szukamy 2 380 m² od zaraz pod magazyn sklepu internetowego. Czy moduł jest nadal wolny i od kiedy moglibyśmy wejść?"
      },
      reply: %{
        days_ago: 0,
        body:
          "Dzień dobry, moduł 2 380 m² jest wolny od zaraz. Prześlę dziś warunki najmu. Czy pasuje Pani wizyta w przyszłym tygodniu?"
      }
    },
    %{
      property: "Panattoni Park Kraków East IV",
      days_ago: 4,
      attrs: %{
        kind: :visit_request,
        name: "Paweł Nowicki",
        company: "Producent, lekka produkcja",
        email: "p.nowicki@lekka-produkcja.example",
        area_needed_m2: 7000,
        move_in: :now,
        message: "Chcielibyśmy obejrzeć halę z zespołem technicznym przed decyzją."
      },
      visit_proposed: %{days_ago: 3}
    },
    %{
      property: "Panattoni Park Lublin IV",
      days_ago: 0,
      attrs: %{
        kind: :message,
        name: "Agnieszka Wróblewska",
        company: "Dystrybutor chemii gospodarczej",
        email: "a.wroblewska@chemia-dystrybucja.example",
        area_needed_m2: 12_000,
        move_in: :within_12_months,
        message:
          "Interesuje nas moduł około 12 000 m². Jeśli rozmowy z obecnym najemcą się nie powiodą, prosimy o kontakt."
      }
    },
    %{
      property: "Panattoni Park Konotopa II",
      days_ago: 20,
      attrs: %{
        kind: :message,
        name: "Michał Sadowski",
        company: "Hurtownia materiałów budowlanych",
        email: "m.sadowski@hurtownia-budowlana.example",
        area_needed_m2: 5000,
        move_in: :within_6_months,
        message: "Prosimy o ofertę na 5 000 m² z placem manewrowym dla ciężarówek."
      },
      status: :closed
    }
  ],
  # Space Requests sent through the Space Request form. The first three are the design's;
  # `demo_owner_status` is the status the demo Owner gave the Inquiry matched to it.
  space_requests: [
    %{
      days_ago: 3,
      attrs: %{
        voivodeship: :lubelskie,
        area_min_m2: 12_000,
        move_in: :now,
        lease_length: :years_3_5,
        name: "Tomasz Lisowski",
        company: "Importer części samochodowych",
        email: "t.lisowski@czesci-import.example",
        phone: "+48 600 200 301",
        other_requirements: "Najlepiej w okolicach Lublina, blisko S17."
      }
    },
    %{
      days_ago: 2,
      attrs: %{
        voivodeship: :lodzkie,
        area_min_m2: 10_000,
        office_area_m2: 300,
        move_in: :within_6_months,
        lease_length: :years_3_5,
        food_grade: true,
        name: "Joanna Michalak",
        company: "Dystrybutor żywności",
        email: "j.michalak@dystrybutor-zywnosci.example",
        phone: "+48 600 200 302",
        advisor_email: "doradca@agencja-magazynowa.example"
      },
      demo_owner_status: :qualified
    },
    %{
      days_ago: 1,
      attrs: %{
        voivodeship: :mazowieckie,
        area_min_m2: 2000,
        move_in: :now,
        lease_length: :up_to_12_months,
        loading_docks: true,
        name: "Piotr Kaczmarczyk",
        company: "Firma kurierska",
        email: "p.kaczmarczyk@kurier-miejski.example",
        phone: "+48 600 200 303",
        show_company: false
      }
    },
    %{
      days_ago: 6,
      attrs: %{
        voivodeship: :malopolskie,
        area_min_m2: 7000,
        move_in: :within_6_months,
        lease_length: :years_1_3,
        heating: true,
        loading_docks: true,
        name: "Ewa Grabowska",
        company: "Producent mebli",
        email: "e.grabowska@meble-produkcja.example",
        phone: "+48 600 200 304"
      }
    },
    %{
      days_ago: 9,
      attrs: %{
        voivodeship: :slaskie,
        area_min_m2: 6000,
        move_in: :within_12_months,
        lease_length: :over_5_years,
        property_type: :light_production,
        high_power: true,
        name: "Rafał Dudek",
        company: "Producent opakowań",
        email: "r.dudek@opakowania-produkcja.example",
        phone: "+48 600 200 305"
      }
    },
    %{
      days_ago: 12,
      attrs: %{
        voivodeship: :wielkopolskie,
        area_min_m2: 25_000,
        move_in: :later,
        lease_length: :over_5_years,
        loading_docks: true,
        name: "Magdalena Sikora",
        company: "Operator logistyczny 3PL",
        email: "m.sikora@operator-3pl.example",
        phone: "+48 600 200 306"
      }
    },
    %{
      days_ago: 15,
      attrs: %{
        voivodeship: :dolnoslaskie,
        area_min_m2: 3500,
        move_in: :within_6_months,
        lease_length: :years_3_5,
        cold_storage: true,
        name: "Krzysztof Baran",
        company: "Hurtownia farmaceutyczna",
        email: "k.baran@hurtownia-farmacja.example",
        phone: "+48 600 200 307"
      }
    },
    %{
      days_ago: 18,
      attrs: %{
        voivodeship: :pomorskie,
        area_min_m2: 1500,
        move_in: :now,
        lease_length: :years_1_3,
        cold_storage: true,
        food_grade: true,
        name: "Natalia Jasińska",
        company: "Sieć sklepów spożywczych",
        email: "n.jasinska@sklepy-spozywcze.example",
        phone: "+48 600 200 308"
      }
    },
    %{
      days_ago: 22,
      attrs: %{
        voivodeship: nil,
        area_min_m2: 15_000,
        move_in: :within_12_months,
        lease_length: :years_3_5,
        high_power: true,
        loading_docks: true,
        name: "Bartosz Wieczorek",
        company: "Sieć sklepów DIY",
        email: "b.wieczorek@sklepy-diy.example",
        phone: "+48 600 200 309",
        other_requirements: "Lokalizacja do ustalenia, ważny dostęp do autostrady."
      }
    },
    %{
      days_ago: 26,
      attrs: %{
        voivodeship: :zachodniopomorskie,
        area_min_m2: 4000,
        move_in: :later,
        lease_length: :undecided,
        name: "Aleksandra Pietrzak",
        company: "Hurtownia elektryczna",
        email: "a.pietrzak@hurtownia-elektryczna.example",
        phone: "+48 600 200 310"
      }
    }
  ],
  # Days since the availability of an example Property available now was confirmed: the
  # design's three, the rest spread from 0 to 20 days (over 14 shows "Potwierdź teraz").
  availability_confirmed_days_ago: %{
    "Panattoni Park Pruszków VI" => 7,
    "Panattoni Park Kraków East IV" => 10,
    "Panattoni Park Lublin IV" => 17
  },
  # Months from today to the completion of the examples under construction or planned.
  completion_months_ahead: %{
    "Panattoni Park Katowice Airport" => 10,
    "Panattoni Park Rzeszów West II" => 14,
    "Panattoni Park Skwierzyna" => 18
  }
}
