# Details of the example Properties, by Property name: address, headline, description, distances,
# technical data, buildings and type. AwareRental.ExampleProperties.fill_details/0 writes each
# field only where the Property has nothing stored.
#
# `source` is the page the facts were taken from (mostly brokers' listings and press; null when no
# page about the park was found). `from_park_page` lists the fields found on a page about that
# park. Every other field is the developer's standard specification or a typical class A value,
# and distances not published are estimates: check them with the Owner before real Tenants rely
# on them.
%{
  "Panattoni Park Lublin IV" => %{
    address: "Strefa Aktywności Gospodarczej, Świdnik",
    headline: "W strefie gospodarczej Świdnika, przy węźle S12 i S17 i lotnisku Lublin",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki rozładunkowe i bramy z poziomu zero",
    lighting: "LED, świetliki",
    certificate: "BREEAM Excellent",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, produkcja",
    description:
      "Park składa się z dwóch budynków w Strefie Aktywności Gospodarczej w Świdniku, tuż za granicą Lublina. Leży przy węźle łączącym drogi ekspresowe S12 i S17, z dojazdem do S19, w sąsiedztwie Portu Lotniczego Lublin. Hale klasy A nadają się na magazyn, dystrybucję i produkcję, a ich dachy są przygotowane pod panele fotowoltaiczne.",
    distances: [
      %{place: "Drogi ekspresowe S12/S17, węzeł Lublin Zadębie", distance: "4 km"},
      %{place: "Centrum Lublina", distance: "11 km"},
      %{place: "Port Lotniczy Lublin", distance: "4 km"},
      %{place: "Przejście graniczne Dorohusk", distance: "85 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source: "https://www.axiimmo.com/en/warehouse-space/panattoni-park-lublin-iv-mp12137/",
    from_park_page: [
      :address,
      :headline,
      :description,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :certificate,
      :intended_use
    ]
  },
  "Panattoni Park Kraków East IV" => %{
    address: "Niepołomice, przy węźle autostrady A4",
    headline: "W Niepołomicach, przy węźle autostrady A4 na wschód od Krakowa",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    certificate: "BREEAM Excellent",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka",
    description:
      "Obiekt magazynowo-biurowy stoi w Niepołomicach, bezpośrednio przy węźle autostrady A4. Położenie na wschód od Krakowa sprzyja dystrybucji regionalnej i obsłudze transportu drogowego. Budynek klasy A wyposażono w rozwiązania ograniczające zużycie energii.",
    distances: [
      %{place: "Autostrada A4, węzeł Niepołomice", distance: "1 km"},
      %{place: "Centrum Krakowa", distance: "25 km"},
      %{place: "Lotnisko Kraków Balice", distance: "40 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source: "https://inzynierbudownictwa.pl/panattoni-park-krakow-east-iv-ukonczony/",
    from_park_page: [:address, :headline, :description, :certificate]
  },
  "Panattoni Park Poznań West Gate I" => %{
    address: "Tarnowo Podgórne, przy drodze krajowej nr 92",
    headline: "W Tarnowie Podgórnym przy drodze krajowej 92, 7 km od węzła Poznań Zachód",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze, klapy dymowe",
    loading: "126 doków załadunkowych, bramy z poziomu zero",
    lighting: "LED, świetliki",
    certificate: "BREEAM Excellent",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, dystrybucja",
    description:
      "Kompleks dwóch budynków leży w Tarnowie Podgórnym przy drodze krajowej nr 92, która prowadzi do drogi ekspresowej S11 i dalej do autostrady A2. Park jest przeznaczony dla logistyki i dystrybucji, ma 126 doków załadunkowych. Hale mają 12 m wysokości składowania.",
    distances: [
      %{place: "Droga ekspresowa S11, węzeł Poznań Zachód", distance: "7 km"},
      %{place: "Centrum Poznania", distance: "20 km"},
      %{place: "Lotnisko Poznań Ławica", distance: "14 km"},
      %{place: "Autostrada A2, węzeł Poznań Zachód", distance: "17 km"}
    ],
    clear_height_m: "12",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://industrialpl.azurewebsites.net/en/parks/poznan/689-panattoni-park-poznan-west-gate-i",
    from_park_page: [
      :address,
      :headline,
      :description,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :certificate
    ]
  },
  "Panattoni Park Poznań IX" => %{
    address: "ul. św. Mikołaja 1, Swadzim, gm. Tarnowo Podgórne",
    headline: "W Swadzimiu przy zachodniej obwodnicy Poznania, niecały kilometr od S11",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "Oświetlenie hali, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Park leży w Swadzimiu pod Poznaniem, przy drodze krajowej nr 92 i zachodniej obwodnicy miasta w ciągu S11. Dwa budynki klasy A z elastycznymi modułami służą do magazynowania i lekkiej produkcji. Hale mają 10 m wysokości, doki i bramy z poziomu zero oraz place manewrowe dla ciężarówek.",
    distances: [
      %{place: "Droga ekspresowa S11, węzeł Poznań Tarnowo Podgórne", distance: "0,7 km"},
      %{place: "Centrum Poznania", distance: "13 km"},
      %{place: "Lotnisko Poznań Ławica", distance: "8 km"},
      %{place: "Autostrada A2", distance: "10,4 km"}
    ],
    buildings: [
      %{name: "Budynek 1", area_m2: 26000},
      %{name: "Budynek 2", area_m2: 44603}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.sharespace.work/en/warehouses-to-rent/poland/poznan/other/panattoni-park-poznan-ix",
    from_park_page: [
      :address,
      :headline,
      :description,
      :distances,
      :clear_height_m,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :buildings,
      :intended_use,
      :heating
    ]
  },
  "Panattoni Park Kalisz" => %{
    address: "Kalisz, południowo-zachodnia część strefy przemysłowej, przy drodze krajowej nr 25",
    headline: "W strefie przemysłowej Kalisza, przy drodze krajowej nr 25",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze, klapy dymowe",
    loading: "Doki rozładunkowe, cross-dock, bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, produkcja",
    description:
      "Park leży w południowo-zachodniej części strefy przemysłowej Kalisza, przy drodze krajowej nr 25 i 2,5 km od obwodnicy miasta. Dwa budynki w formacie Small Business Units mają moduły od 1380 m², które nadają się zarówno na magazyn, jak i na produkcję. Standard klasy A obejmuje 10 m wysokości składowania, doki i bramy z poziomu zero.",
    distances: [
      %{place: "Obwodnica Kalisza", distance: "2,5 km"},
      %{place: "Centrum Kalisza", distance: "6 km"},
      %{place: "Droga krajowa nr 12", distance: "7 km"},
      %{place: "Port lotniczy Łódź", distance: "110 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :small_units,
    heating: true,
    source: "https://www.axiimmo.com/en/waregouse-space/panattoni-park-kalisz",
    from_park_page: [
      :address,
      :headline,
      :description,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :intended_use,
      :property_type
    ]
  },
  "Panattoni Park Kraków North I" => %{
    address: "Wężerów, gm. Słomniki",
    headline: "W Wężerowie na północ od Krakowa, przy trasie E77 i budowanej S7",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    certificate: "BREEAM Excellent",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, produkcja",
    description:
      "Park leży w Wężerowie na północ od Krakowa, przy trasie E77 i w pobliżu drogi ekspresowej S7. Dwa budynki zaprojektowano tak, by można je było dostosować do magazynowania, logistyki i produkcji. Obiekty zbudowano z myślą o niższym zużyciu energii i wody.",
    distances: [
      %{place: "Droga ekspresowa S7, węzeł Widoma", distance: "4 km"},
      %{place: "Centrum Krakowa", distance: "22 km"},
      %{place: "Lotnisko Kraków Balice", distance: "35 km"},
      %{place: "Lotnisko Katowice Pyrzowice", distance: "90 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.property-forum.eu/news/panattoni-completes-its-largest-project-in-malopolska/16595",
    from_park_page: [:address, :headline, :description, :certificate, :intended_use]
  },
  "Panattoni Park Katowice Airport" => %{
    address: "Pyrzowice, gm. Ożarowice, przy węźle A1 i S1",
    headline: "W Pyrzowicach przy węźle A1 i S1, 3 km od lotniska Katowice",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    certificate: "BREEAM Excellent",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, dystrybucja",
    description:
      "Park powstaje w Pyrzowicach, przy węźle autostrady A1 z drogą ekspresową S1 i 3 km od lotniska Katowice. Lokalizacja nadaje się do dystrybucji krajowej i międzynarodowej, w tym z użyciem transportu lotniczego. Hale mają 12 m wysokości składowania i są przygotowane pod automatykę magazynową.",
    distances: [
      %{place: "Autostrada A1 i droga S1, węzeł Pyrzowice", distance: "1 km"},
      %{place: "Centrum Katowic", distance: "27 km"},
      %{place: "Lotnisko Katowice Pyrzowice", distance: "3 km"}
    ],
    clear_height_m: "12",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://industrialpl.azurewebsites.net/en/parks/upper-silesia/708-panattoni-park-katowice-airport",
    from_park_page: [
      :address,
      :headline,
      :description,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :certificate
    ]
  },
  "Panattoni Park Rzeszów West II" => %{
    address: "Rzeszów, zachodnia część miasta",
    headline: "Po zachodniej stronie Rzeszowa, z dojazdem do autostrady A4 i drogi S19",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    certificate: "BREEAM Excellent",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Planowany park po zachodniej stronie Rzeszowa, w zasięgu autostrady A4 i drogi ekspresowej S19. Lokalizacja nadaje się do obsługi Podkarpacia oraz ruchu w stronę granicy z Ukrainą i Słowacją. Hale w standardzie klasy A dewelopera przewidziano na magazyn, logistykę i lekką produkcję.",
    distances: [
      %{place: "Autostrada A4, węzeł Rzeszów Zachód", distance: "4 km"},
      %{place: "Centrum Rzeszowa", distance: "8 km"},
      %{place: "Lotnisko Rzeszów Jasionka", distance: "15 km"},
      %{place: "Przejście graniczne Korczowa", distance: "95 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source: nil,
    from_park_page: []
  },
  "Panattoni Park Skwierzyna" => %{
    address: "Skwierzyna, przy węźle Skwierzyna Południe na S3",
    headline: "Przy drodze ekspresowej S3, między Gorzowem Wielkopolskim a Międzyrzeczem",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    certificate: "BREEAM Excellent",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Planowany park magazynowy pod Skwierzyną, około 700 m od węzła Skwierzyna Południe na drodze ekspresowej S3. Położenie na osi północ-południe zachodniej Polski sprawdza się w dystrybucji krajowej i w obsłudze rynku niemieckiego. Hale zaplanowano w standardzie klasy A stosowanym przez dewelopera.",
    distances: [
      %{place: "Droga ekspresowa S3, węzeł Skwierzyna Południe", distance: "0,7 km"},
      %{place: "Centrum Gorzowa Wielkopolskiego", distance: "23 km"},
      %{place: "Lotnisko Zielona Góra-Babimost", distance: "65 km"},
      %{place: "Granica z Niemcami, Kostrzyn nad Odrą", distance: "65 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://industrialpl.azurewebsites.net/en/parks/western-poland/663-panattoni-park-skwierzyna",
    from_park_page: [:address, :distances, :headline]
  },
  "Panattoni Park Konotopa II" => %{
    address: "Konotopa, gm. Ożarów Mazowiecki, przy węźle Konotopa",
    headline: "Przy węźle Konotopa, gdzie autostrada A2 łączy się z obwodnicą Warszawy",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze, klapy dymowe",
    loading: "Doki rozładunkowe i bramy z poziomu zero",
    lighting: "Świetliki dachowe, LED",
    certificate: "BREEAM Good",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, dystrybucja, lekka produkcja",
    description:
      "Park leży w gminie Ożarów Mazowiecki, tuż przy węźle Konotopa łączącym autostradę A2 z trasami S8 i S2. Nadaje się do magazynowania, dystrybucji i dostaw ostatniej mili na terenie Warszawy, a także do lekkiej produkcji. Hala klasy A ma 10 m wysokości składowania i posadzkę o nośności 5 t/m².",
    distances: [
      %{place: "Autostrada A2 i S8, węzeł Konotopa", distance: "1 km"},
      %{place: "Centrum Warszawy", distance: "14 km"},
      %{place: "Lotnisko Chopina w Warszawie", distance: "13 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/panattoni-park-konotopa-ii-warehouse-for-rent-in-the-warsaw-area-mp10546",
    from_park_page: [
      :address,
      :headline,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :certificate,
      :intended_use
    ]
  },
  "Panattoni Park City Logistics" => %{
    address: "Warszawa, dzielnica Ursus",
    headline: "W zachodniej części Warszawy, między węzłami Mory i Konotopa",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki hydrauliczne i bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Logistyka miejska, dostawy ostatniej mili, dystrybucja",
    description:
      "Miejski park magazynowy w warszawskim Ursusie, w pobliżu węzłów Mory i Konotopa z dojazdem do S8, S2 i autostrady A2. Służy logistyce miejskiej i dostawom ostatniej mili, z miejscem na biura i obsługę klienta. Ogrzewane hale klasy A mają 10 m wysokości, a w sąsiedztwie są przystanki autobusowe i stacje kolejowe.",
    distances: [
      %{place: "S8 i S2, węzeł Konotopa", distance: "4 km"},
      %{place: "Centrum Warszawy", distance: "11 km"},
      %{place: "Lotnisko Chopina w Warszawie", distance: "9 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :urban_logistics,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/panattoni-park-city-logistics-warsaw-urban-warehouse-in-ursus-poland-mp11847",
    from_park_page: [
      :address,
      :headline,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :intended_use,
      :property_type,
      :heating
    ]
  },
  "Panattoni Park Łódź West I" => %{
    address: "Konstantynów Łódzki, skrzyżowanie DK71 i drogi wojewódzkiej 710",
    headline: "Na zachód od centrum Łodzi, przy skrzyżowaniu DK71 i drogi 710",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze, klapy dymowe",
    loading: "Doki i bramy z poziomu zero, liczba dopasowana do najemcy",
    lighting: "Świetliki dachowe, LED",
    certificate: "BREEAM Very Good",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Park leży w Konstantynowie Łódzkim, przy skrzyżowaniu drogi krajowej 71 z drogą wojewódzką 710, około 7 km od centrum Łodzi i niedaleko lotniska. Jest przeznaczony na magazyny, centra logistyczne i lekką produkcję. Hale klasy A mają 10 m wysokości składowania, siatkę słupów 12 × 22,5 m i posadzkę o nośności 5 t/m².",
    distances: [
      %{place: "Droga ekspresowa S14, węzeł Konstantynów Łódzki", distance: "3 km"},
      %{place: "Centrum Łodzi", distance: "7 km"},
      %{place: "Lotnisko Łódź im. Władysława Reymonta", distance: "6 km"},
      %{place: "Autostrada A2, węzeł Emilia", distance: "20 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/lodz-region/panattoni-park-lodz-west-warehouses-to-let-western-lodz-poland-central-mp10748",
    from_park_page: [
      :address,
      :headline,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :certificate,
      :intended_use
    ]
  },
  "Panattoni Park Bytom" => %{
    address: "ul. Węglowa, Bytom",
    headline: "W środku Górnośląsko-Zagłębiowskiej Metropolii, blisko autostrady A1 i DK11",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze, podział na strefy pożarowe, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    certificate: "BREEAM Excellent",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Park powstaje przy ul. Węglowej w Bytomiu, w centralnej części Górnośląsko-Zagłębiowskiej Metropolii, z dojazdem do autostrady A1 i drogi krajowej 11. Jest przeznaczony na duże powierzchnie magazynowe i logistyczne oraz lekką produkcję. Hale klasy A mają instalację tryskaczową i podział na strefy pożarowe, a kompleks ma uzyskać certyfikat BREEAM Excellent.",
    distances: [
      %{place: "Autostrada A1, węzeł Bytom", distance: "3 km"},
      %{place: "Centrum Katowic", distance: "17 km"},
      %{place: "Lotnisko Katowice-Pyrzowice", distance: "22 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source: "https://inwestycje.pl/nieruchomosci/panattoni-ruszyl-z-inwestycja-w-bytomiu/",
    from_park_page: [:address, :headline, :fire_protection, :certificate]
  },
  "Panattoni Park Tychy" => %{
    address: "Tychy, wschodnia część miasta",
    headline: "We wschodniej części Tychów, 2 km od drogi krajowej 44",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze, klapy dymowe",
    loading: "Doki rozładunkowe i bramy z poziomu zero",
    lighting: "Energooszczędne oświetlenie LED",
    certificate: "BREEAM Very Good",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Park leży we wschodniej części Tychów, niedaleko centrum miasta i około 2 km od drogi krajowej 44 łączącej Górny Śląsk z Krakowem. Służy magazynowaniu, logistyce i lekkiej produkcji, z modułami od około 1200 m². Ogrzewane hale klasy A mają 10 m wysokości składowania, tryskacze i oświetlenie LED.",
    distances: [
      %{place: "Droga krajowa DK44", distance: "2 km"},
      %{place: "Droga ekspresowa S1", distance: "3 km"},
      %{place: "Centrum Katowic", distance: "20 km"},
      %{place: "Lotnisko Katowice-Pyrzowice", distance: "50 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/tychy-2/warehouse-space-for-lease-in-tychy-panattoni-park-tychy",
    from_park_page: [
      :address,
      :headline,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :certificate,
      :intended_use,
      :heating
    ]
  },
  "Panattoni Park Poznań VIII" => %{
    address: "Komorniki koło Poznania",
    headline: "W Komornikach, przy obwodnicy Poznania i autostradzie A2",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki załadunkowe w liczbie dopasowanej do najemcy, bramy z poziomu zero",
    lighting: "Świetliki dachowe, LED",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, lekka produkcja",
    description:
      "Park leży w Komornikach pod Poznaniem, około 10 minut jazdy od autostrady A2 i drogi ekspresowej S11, z dojazdem do S5 w stronę Wrocławia. Nadaje się na magazyny i lekką produkcję, z biurami urządzanymi osobno. Hale klasy A mają 10 m wysokości składowania, tryskacze ESFR i ogrzewanie gazowe.",
    distances: [
      %{place: "Autostrada A2, węzeł Poznań Komorniki", distance: "5 km"},
      %{place: "Centrum Poznania", distance: "13 km"},
      %{place: "Lotnisko Poznań-Ławica", distance: "11 km"},
      %{place: "Granica z Niemcami", distance: "195 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/panattoni-park-poznan-viii-warehouse-in-poznan-mp10324",
    from_park_page: [
      :address,
      :headline,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :intended_use,
      :heating
    ]
  },
  "Panattoni Park Wrocław XIII" => %{
    address: "Pietrzykowice, gm. Kąty Wrocławskie",
    headline: "Przy węźle Pietrzykowice na autostradzie A4, na południowy zachód od Wrocławia",
    column_grid: "12 × 24 m",
    fire_protection: "Tryskacze, instalacja oddymiania",
    loading: "Doki z bramami, uszczelnieniami i odbojami oraz bramy z poziomu zero",
    lighting: "Świetliki dachowe, LED",
    certificate: "Certyfikacja BREEAM",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, produkcja",
    description:
      "Park leży w Pietrzykowicach w gminie Kąty Wrocławskie, przy węźle Pietrzykowice na autostradzie A4 i niedaleko węzła Wrocław Południe łączącego A4 z A8. Jest przeznaczony dla firm logistycznych i produkcyjnych, średnich i dużych. Hale mają 10 m wysokości, siatkę słupów 12 × 24 m i posadzkę o nośności 5 t/m², a park ma być certyfikowany w systemie BREEAM.",
    distances: [
      %{place: "Autostrada A4, węzeł Pietrzykowice", distance: "1 km"},
      %{place: "Centrum Wrocławia", distance: "15 km"},
      %{place: "Lotnisko Wrocław-Strachowice", distance: "12 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/panattoni-park-wroclaw-xiii-warehouse-pietrzykowice-wroclaw-for-rent-mp11741",
    from_park_page: [
      :address,
      :headline,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :certificate,
      :intended_use
    ]
  },
  "Panattoni Park Wrocław Airport II" => %{
    address: "54-530 Wrocław, okolice Portu Lotniczego Wrocław",
    headline: "Zachodni Wrocław, przy lotnisku i obwodnicy A8",
    column_grid: "12 × 22,5 m",
    fire_protection: "Instalacja tryskaczowa, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "Oświetlenie LED, świetliki dachowe",
    certificate: "BREEAM Excellent",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, e-commerce, lekka produkcja",
    description:
      "Park leży w zachodniej części Wrocławia, obok portu lotniczego i około 3 km od autostradowej obwodnicy A8. Składa się z kilku hal klasy A o wysokości składowania 12 m, z dokami i bramami z poziomu zero. Nadaje się do magazynowania, dystrybucji regionalnej, obsługi e-commerce i lekkiej produkcji.",
    distances: [
      %{place: "Autostradowa obwodnica Wrocławia A8", distance: "3,2 km"},
      %{place: "Centrum Wrocławia", distance: "12 km"},
      %{place: "Port Lotniczy Wrocław", distance: "2 km"},
      %{place: "Autostrada A4", distance: "9,9 km"}
    ],
    buildings: [
      %{name: "Budynek A", area_m2: 15317},
      %{name: "Budynek B", area_m2: 9966},
      %{name: "Budynek C-D", area_m2: 31269}
    ],
    clear_height_m: "12",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.sharespace.work/en/warehouses-to-rent/poland/wroclaw/other/panattoni-park-wroclaw-airport-ii",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :buildings,
      :intended_use,
      :heating
    ]
  },
  "Panattoni Park Tricity East III" => %{
    address: "Gdańsk, wschodnia część miasta, okolice portu",
    headline: "Wschodni Gdańsk, kilka kilometrów od portu i terminalu kontenerowego",
    column_grid: "12 × 22,5 m oraz 22,5 × 24 m",
    fire_protection: "Instalacja tryskaczowa, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "Energooszczędne oświetlenie LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Park znajduje się we wschodniej części Gdańska, około 7 km od portu morskiego i 3 km od Trasy Sucharskiego. To jedna hala klasy A o wysokości składowania 10 m, z dokami i bramami z poziomu zero. Sprawdza się w logistyce portowej oraz dystrybucji lokalnej i krajowej.",
    distances: [
      %{place: "Trasa Sucharskiego, węzeł Błonia", distance: "3 km"},
      %{place: "Centrum Gdańska", distance: "6 km"},
      %{place: "Port Lotniczy Gdańsk im. Lecha Wałęsy", distance: "23 km"},
      %{place: "Port Gdańsk, terminal kontenerowy", distance: "7 km"}
    ],
    buildings: [
      %{name: "Budynek A", area_m2: 44383}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source: "https://www.axiimmo.com/en/warehouse-space/panattoni-park-tricity-east-iii-mp11724",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :buildings,
      :intended_use
    ]
  },
  "Panattoni Park Tricity North" => %{
    address: "ul. Działkowców 15, Gdynia (przy granicy z Rumią)",
    headline: "Na granicy Gdyni i Rumi, blisko portu w Gdyni",
    column_grid: "12 × 22,5 m oraz 22,5 × 24 m",
    fire_protection: "Instalacja tryskaczowa, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "Oświetlenie LED, świetliki",
    certificate: "BREEAM",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn wysokiego składowania, lekka produkcja",
    description:
      "Park leży na północ od centrum Gdyni, przy granicy z Rumią, w pobliżu drogi krajowej nr 6 i terminali kontenerowych portu w Gdyni. To jedna hala klasy A z dokami, bramami z poziomu zero i oświetleniem LED. Nadaje się na magazyn wysokiego składowania i lekką produkcję.",
    distances: [
      %{place: "Obwodnica Trójmiasta S6, węzeł Gdynia Chylonia", distance: "5 km"},
      %{place: "Centrum Gdyni", distance: "9 km"},
      %{place: "Port Lotniczy Gdańsk im. Lecha Wałęsy", distance: "30 km"},
      %{place: "Bałtycki Terminal Kontenerowy, Port Gdynia", distance: "7 km"}
    ],
    buildings: [
      %{name: "Budynek A", area_m2: 44730}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source: "https://www.axiimmo.com/en/warehouse-space/panattoni-park-tricity-north-mp11060",
    from_park_page: [
      :address,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :certificate,
      :buildings,
      :intended_use,
      :heating
    ]
  },
  "Panattoni Park Tricity South III" => %{
    address: "Pruszcz Gdański, południowa część aglomeracji trójmiejskiej",
    headline: "Pruszcz Gdański, przy obwodnicy Trójmiasta i autostradzie A1",
    column_grid: "12 × 22,5 m",
    fire_protection: "Instalacja tryskaczowa, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    certificate: "BREEAM Excellent",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Park znajduje się w Pruszczu Gdańskim, z bezpośrednim dojazdem do obwodnicy Trójmiasta S6 i łatwym połączeniem z autostradą A1. To jedna hala klasy A o wysokości składowania 12 m i nośności posadzki 7 t/m², z częścią biurową. Nadaje się do magazynowania, dystrybucji i lekkiej produkcji.",
    distances: [
      %{place: "Węzeł Rusocin, S6 i autostrada A1", distance: "3 km"},
      %{place: "Centrum Gdańska", distance: "18 km"},
      %{place: "Port Lotniczy Gdańsk im. Lecha Wałęsy", distance: "20 km"},
      %{place: "Port Gdańsk", distance: "25 km"}
    ],
    buildings: [
      %{name: "Budynek A", area_m2: 14739}
    ],
    clear_height_m: "12",
    floor_load_t_m2: "7",
    property_type: :big_box,
    heating: true,
    source: "https://www.axiimmo.com/en/warehouse-space/panattoni-park-tricity-south-iii-mp12673",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :certificate,
      :buildings
    ]
  },
  "Panattoni Park Gdańsk Airport V" => %{
    address: "ul. Budowlanych, Gdańsk Kokoszki",
    headline: "Zachodni Gdańsk, dzielnica przemysłowa Kokoszki przy lotnisku",
    column_grid: "12 × 22,5 m",
    fire_protection: "Instalacja tryskaczowa, oddymianie",
    loading: "Doki i bramy z poziomu zero",
    lighting: "Energooszczędne oświetlenie LED, świetliki",
    certificate: "BREEAM Excellent",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, dystrybucja, lekka produkcja",
    description:
      "Park leży w zachodniej części Gdańska, w przemysłowej dzielnicy Kokoszki, kilka minut jazdy od lotniska i blisko obwodnicy Trójmiasta S6. To jedna ogrzewana hala klasy A o wysokości 12 m i nośności posadzki 7 t/m². Nadaje się do logistyki, dystrybucji, obsługi e-commerce i lekkiej produkcji.",
    distances: [
      %{place: "Obwodnica Trójmiasta S6, węzeł Gdańsk Lotnisko", distance: "4 km"},
      %{place: "Centrum Gdańska", distance: "13 km"},
      %{place: "Port Lotniczy Gdańsk im. Lecha Wałęsy", distance: "3 km"},
      %{place: "Baltic Hub, Port Gdańsk", distance: "27 km"}
    ],
    buildings: [
      %{name: "Budynek A", area_m2: 19174}
    ],
    clear_height_m: "12",
    floor_load_t_m2: "7",
    property_type: :big_box,
    heating: true,
    source: "https://www.axiimmo.com/en/warehouse-space/panattoni-park-gdansk-airport-v-mp12587",
    from_park_page: [
      :address,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :certificate,
      :buildings,
      :intended_use,
      :heating
    ]
  },
  "Panattoni Park Szczecin Dunikowo" => %{
    address: "ul. Kobaltowa, 70-456 Szczecin (Dunikowo, Prawobrzeże)",
    headline: "Prawobrzeże Szczecina, strefa Dunikowo przy autostradzie A6",
    column_grid: "12 × 22,5 m",
    fire_protection: "Instalacja tryskaczowa, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    certificate: "BREEAM Excellent",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Park leży we wschodniej części Szczecina, w strefie przemysłowej Dunikowo, nieco ponad kilometr od autostrady A6 i blisko dróg S3 i S10. Hala klasy A ma 10 m wysokości składowania, posadzkę o nośności 6 t/m², doki i bramy z poziomu zero. Nadaje się do magazynowania, logistyki i lekkiej produkcji, także w obsłudze rynku niemieckiego.",
    distances: [
      %{place: "Autostrada A6", distance: "1,3 km"},
      %{place: "Centrum Szczecina", distance: "12 km"},
      %{place: "Port Lotniczy Szczecin-Goleniów", distance: "35 km"},
      %{place: "Granica z Niemcami, Kołbaskowo", distance: "26 km"}
    ],
    buildings: [
      %{name: "Budynek A", area_m2: 68040}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "6",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.sharespace.work/en/warehouses-to-rent/poland/szczecin/prawobrzeze/panattoni-park-szczecin-dunikowo",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :certificate,
      :buildings,
      :intended_use,
      :heating
    ]
  },
  "Panattoni Park Stargard" => %{
    address: "ul. Metalowa, Stargard",
    headline: "Południowa część Stargardu, blisko S10 i 45 km od Szczecina",
    column_grid: "12 × 22,5 m",
    fire_protection: "Instalacja tryskaczowa, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "Oświetlenie LED, świetliki",
    certificate: "BREEAM",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Park leży w południowej części Stargardu, niedaleko drogi ekspresowej S10 prowadzącej do S3 i autostrady A6, około 45 km od centrum Szczecina. Hale klasy A mają doki, bramy z poziomu zero, oświetlenie LED i świetliki. Nadaje się do magazynowania, dystrybucji na rynek polski i niemiecki oraz lekkiej produkcji.",
    distances: [
      %{place: "Droga ekspresowa S10, obwodnica Stargardu", distance: "3 km"},
      %{place: "Centrum Szczecina", distance: "45 km"},
      %{place: "Port Lotniczy Szczecin-Goleniów", distance: "40 km"},
      %{place: "Autostrada A6", distance: "34 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source: "https://www.axiimmo.com/en/warehouse-space/panattoni-park-stargard-mp12106",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :certificate,
      :heating
    ]
  },
  "Panattoni Park Bydgoszcz V" => %{
    address: "Bydgoszcz, w granicach miasta, przy drodze krajowej nr 10",
    headline: "W granicach Bydgoszczy, przy drodze krajowej nr 10",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "Oświetlenie LED, świetliki",
    certificate: "BREEAM Excellent",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Park leży w granicach administracyjnych Bydgoszczy, z bezpośrednim dojazdem do drogi krajowej nr 10, około 8 km od centrum i 10 km od lotniska. Dwa budynki klasy A mają posadzkę bezspoinową o nośności 7 t/m², tryskacze ESFR i ogrzewanie gazowe. Nadaje się do magazynowania, logistyki i lekkiej produkcji.",
    distances: [
      %{place: "Droga krajowa nr 10", distance: "1 km"},
      %{place: "Centrum Bydgoszczy", distance: "8 km"},
      %{place: "Port Lotniczy Bydgoszcz", distance: "10 km"},
      %{place: "Drogi ekspresowe S5 i S10, obwodnica Bydgoszczy", distance: "12 km"}
    ],
    clear_height_m: "12",
    floor_load_t_m2: "7",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/warehouse-for-lease-in-bydgoszcz-panattoni-park-bydgoszcz-v-mp12542",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :certificate,
      :heating
    ]
  },
  "7R City Park Łódź North" => %{
    address: "Zgierz, przy drodze ekspresowej S14 i drodze krajowej nr 71",
    headline: "Zgierz, przy zachodniej obwodnicy Łodzi S14",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka miejska, lekka produkcja",
    description:
      "Park położony w Zgierzu, w bezpośrednim sąsiedztwie drogi ekspresowej S14 i drogi krajowej nr 71, na północ od Łodzi. Obiekt klasy A przeznaczony na magazyn i produkcję, z modułami dla firm obsługujących aglomerację łódzką. Parametry techniczne odpowiadają standardowi dewelopera.",
    distances: [
      %{place: "Droga ekspresowa S14, węzeł w Zgierzu", distance: "2 km"},
      %{place: "Centrum Łodzi", distance: "12 km"},
      %{place: "Lotnisko Łódź im. Władysława Reymonta", distance: "17 km"},
      %{place: "Autostrada A2, węzeł Emilia", distance: "8 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "7",
    property_type: :urban_logistics,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/7r-city-park-lodz-north-modern-warehouse-close-to-lodz-poland-mp11826",
    from_park_page: [:address, :intended_use]
  },
  "7R Park Katowice I" => %{
    address: "Katowice Szopienice, teren dawnej Huty Metali Nieżelaznych Szopienice",
    headline: "Katowice Szopienice, przy węźle drogi ekspresowej S86",
    column_grid: "12 × 22,6 m",
    fire_protection: "Instalacja tryskaczowa, klapy dymowe",
    loading: "Doki oraz bramy wjazdowe z poziomu zero",
    lighting: "LED, świetliki dachowe",
    office_fit_out: "Biura realizowane według potrzeb najemcy",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Park powstał na terenie poprzemysłowym dawnej huty w Katowicach Szopienicach, przy węźle drogi S86 i w sąsiedztwie drogi krajowej nr 79. Hala klasy A nadaje się na magazyn i logistykę, a także na lekką produkcję, z możliwością podziału na mniejsze moduły. Wyposażenie obejmuje tryskacze, doki, bramy z poziomu zero, oświetlenie LED i świetliki.",
    distances: [
      %{place: "Droga ekspresowa S86, węzeł przy parku", distance: "1 km"},
      %{place: "Centrum Katowic", distance: "6 km"},
      %{place: "Lotnisko Katowice-Pyrzowice", distance: "32 km"},
      %{place: "Autostrada A4", distance: "4 km"}
    ],
    buildings: [
      %{name: "Budynek A", area_m2: 41054}
    ],
    clear_height_m: "12",
    floor_load_t_m2: "7",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/katowice/7r-park-katowice-1-for-rent-warehouse-in-katowice-south-poland-mp11502",
    from_park_page: [
      :address,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :buildings,
      :office_fit_out,
      :intended_use
    ]
  },
  "7R City Park Gniezno" => %{
    address: "Gniezno, zachodnia część miasta, przy drodze krajowej nr 5 i obwodnicy S5",
    headline: "Na zachód od Gniezna, przy drodze ekspresowej S5",
    column_grid: "12 × 22,6 m",
    fire_protection: "Instalacja tryskaczowa, klapy dymowe",
    loading: "Doki oraz bramy wjazdowe z poziomu zero",
    lighting: "LED, świetliki",
    certificate: "BREEAM",
    office_fit_out: "Biura dopasowane do potrzeb najemcy",
    intended_use: "Magazyn wysokiego składowania, logistyka",
    description:
      "Park leży na zachód od Gniezna, przy drodze krajowej nr 5 i drodze ekspresowej S5, która łączy miasto z Poznaniem i Bydgoszczą. Składa się z dwóch budynków wysokiego składowania przeznaczonych na magazyn i dystrybucję. Hale są ogrzewane, mają tryskacze, klapy dymowe, oświetlenie LED i destryfikatory powietrza.",
    distances: [
      %{place: "Droga ekspresowa S5, węzeł Gniezno Południe", distance: "4,5 km"},
      %{place: "Centrum Gniezna", distance: "4,5 km"},
      %{place: "Centrum Poznania", distance: "52 km"},
      %{place: "Lotnisko Poznań-Ławica", distance: "50 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "7",
    property_type: :big_box,
    heating: true,
    source:
      "https://axiimmo.com/en/warehouse-space/7r-city-park-gniezno-a-modern-warehouse-in-the-wielkopolska-region-mp11680",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :certificate,
      :office_fit_out,
      :intended_use,
      :heating
    ]
  },
  "7R Park Kraków" => %{
    address: "Kokotów 777, 32-002 Kokotów, gm. Wieliczka",
    headline: "Kokotów pod Krakowem, przy węźle A4 Kraków Bieżanów i drodze S7",
    column_grid: "12 × 22,5 m",
    fire_protection: "Instalacja tryskaczowa, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "Oświetlenie hali, świetliki dachowe",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, obiekty szyte na miarę",
    description:
      "Kompleks kilku hal w Kokotowie, w Wielickiej Strefie Aktywności Gospodarczej, przy południowo-wschodnim odcinku obwodnicy Krakowa. Bliskość autostrady A4 i drogi S7 sprzyja dystrybucji na południu Polski. Hale są ogrzewane, wyposażone w tryskacze, doki i bramy z poziomu zero.",
    distances: [
      %{place: "Autostrada A4, węzeł Kraków Bieżanów", distance: "0,9 km"},
      %{place: "Droga ekspresowa S7", distance: "1,8 km"},
      %{place: "Centrum Krakowa", distance: "10 km"},
      %{place: "Lotnisko Kraków-Balice", distance: "30 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.sharespace.work/en/warehouses-to-rent/poland/krakow/other/7r-park-krakow",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :intended_use,
      :heating
    ]
  },
  "7R Park Brzesko" => %{
    address: "Brzesko, przy drodze krajowej nr 94",
    headline: "Brzesko, przy drodze krajowej 94 i 5 km od autostrady A4",
    column_grid: "12 × 22,6 m",
    fire_protection: "Instalacja tryskaczowa, obciążenie ogniowe powyżej 4000 MJ/m²",
    loading: "Doki rozładunkowe oraz bramy z poziomu zero",
    lighting: "LED, świetliki dachowe, doświetlenie strefy rozładunku światłem dziennym",
    certificate: "BREEAM",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, dystrybucja, lekka produkcja",
    description:
      "Park leży w Brzesku przy drodze krajowej nr 94, w pobliżu drogi nr 75 i węzła autostrady A4, między Krakowem a Tarnowem. Hala klasy A z 2020 roku nadaje się na magazyn, centrum dystrybucyjne i lekką produkcję. Część magazynowa jest ogrzewana, ma tryskacze, posadzkę o nośności 7 t/m² i oświetlenie LED.",
    distances: [
      %{place: "Autostrada A4, węzeł Brzesko", distance: "5 km"},
      %{place: "Centrum Krakowa", distance: "55 km"},
      %{place: "Lotnisko Kraków-Balice", distance: "70 km"},
      %{place: "Centrum Tarnowa", distance: "27 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "7",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/krakow-region/7r-park-brzesko-krakow-warehouses-rent-breeam-certificate-over-4000-mj-sqm-fire-load-poland-south-mp11236/",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :certificate,
      :intended_use,
      :heating
    ]
  },
  "7R Park Gdańsk Port" => %{
    address: "Gdańsk, Pomorskie Centrum Logistyczne, w sąsiedztwie terminalu Baltic Hub",
    headline: "Gdańsk, przy porcie i terminalu kontenerowym Baltic Hub",
    column_grid: "12 × 24 m",
    fire_protection:
      "Instalacja tryskaczowa zgodna z NFPA 13, obciążenie ogniowe powyżej 4000 MJ/m²",
    loading: "Doki hydrauliczne oraz bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Logistyka, dystrybucja, e-commerce",
    description:
      "Park położony w Gdańsku na terenie Pomorskiego Centrum Logistycznego, w pobliżu portu, terminalu Baltic Hub, drogi S7 i autostrady A1. Dwa budynki klasy A są przeznaczone dla logistyki, dystrybucji i handlu internetowego powiązanych z obsługą portu. Hale mają wysokość składowania 11,7 m, tryskacze w standardzie NFPA 13 i oświetlenie LED.",
    distances: [
      %{place: "Droga ekspresowa S7, Południowa Obwodnica Gdańska", distance: "3 km"},
      %{place: "Centrum Gdańska", distance: "9 km"},
      %{place: "Lotnisko Gdańsk im. Lecha Wałęsy", distance: "25 km"},
      %{place: "Terminal kontenerowy Baltic Hub", distance: "2 km"}
    ],
    clear_height_m: "11.7",
    floor_load_t_m2: "7",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/7r-park-gdansk-port-warehouse-for-lease-gdansk-port-mp12579",
    from_park_page: [
      :address,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :intended_use
    ]
  },
  "7R Park Gdynia I" => %{
    address: "Gdynia, przy drodze ekspresowej S6",
    headline: "Gdynia, niespełna kilometr od drogi ekspresowej S6",
    column_grid: "12 × 24 m",
    fire_protection: "Instalacja tryskaczowa, klapy dymowe",
    loading: "Doki oraz bramy z poziomu zero",
    lighting: "LED, świetliki",
    certificate: "BREEAM",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Park składa się z dwóch budynków położonych w Gdyni, około 850 m od drogi ekspresowej S6, czyli obwodnicy Trójmiasta. Jest przeznaczony na magazyn i logistykę z zapleczem biurowo-socjalnym. Hale mają wysokość składowania 11,7 m, tryskacze, doki i bramy z poziomu zero.",
    distances: [
      %{place: "Droga ekspresowa S6", distance: "0,9 km"},
      %{place: "Centrum Gdyni", distance: "22 km"},
      %{place: "Lotnisko Gdańsk im. Lecha Wałęsy", distance: "18 km"},
      %{place: "Port Gdynia", distance: "22 km"}
    ],
    clear_height_m: "11.7",
    floor_load_t_m2: "7",
    property_type: :big_box,
    heating: true,
    source: "https://www.axiimmo.com/en/warehouse-space/7r-park-gdynia-i-mp12597",
    from_park_page: [
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :certificate,
      :intended_use
    ]
  },
  "7R Park Bydgoszcz I" => %{
    address: "ul. Wojska Polskiego 60, 85-825 Bydgoszcz",
    headline: "Bydgoszcz, część przemysłowa miasta około 6 km od centrum",
    column_grid: "12 × 24 m",
    fire_protection:
      "Instalacja tryskaczowa, klapy dymowe, obciążenie ogniowe powyżej 4000 MJ/m²",
    loading: "Doki rozładunkowe oraz bramy z poziomu zero",
    lighting: "LED, świetliki",
    certificate: "BREEAM",
    office_fit_out: "Biura i zaplecze socjalne aranżowane pod najemcę",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Park leży w przemysłowej części Bydgoszczy przy ul. Wojska Polskiego, około 6 km od centrum, z dojazdem do dróg ekspresowych S10 i S5. Dwie hale klasy A nadają się na magazyn, dystrybucję regionalną i lekką produkcję. Budynki są ogrzewane, mają tryskacze, klapy dymowe, doki oraz oświetlenie LED.",
    distances: [
      %{place: "Droga ekspresowa S10", distance: "6,8 km"},
      %{place: "Centrum Bydgoszczy", distance: "6 km"},
      %{place: "Lotnisko Bydgoszcz", distance: "9 km"},
      %{place: "Droga ekspresowa S5", distance: "12,3 km"}
    ],
    buildings: [
      %{name: "Budynek 1", area_m2: 13000},
      %{name: "Budynek 2", area_m2: 49203}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "7",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.sharespace.work/en/warehouses-to-rent/poland/bydgoszcz/other/7r-park-bydgoszcz",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :buildings,
      :office_fit_out,
      :intended_use,
      :heating
    ]
  },
  "Accolade Funds Park Bydgoszcz I" => %{
    address: "Bydgoski Park Przemysłowo-Technologiczny, Bydgoszcz",
    headline: "Na terenie Bydgoskiego Parku Przemysłowo-Technologicznego, przy obwodnicy miasta",
    column_grid: "12 × 24 m",
    fire_protection: "Instalacja tryskaczowa, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    certificate: "BREEAM Very Good",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, dystrybucja, lekka produkcja",
    description:
      "Park leży w południowo-wschodniej części Bydgoszczy, na zrewitalizowanym terenie dawnych zakładów chemicznych, w pobliżu dróg S10, S5 i S25. Hale klasy A o wysokości 10 m nadają się na magazyn, dystrybucję i lekką produkcję. Budynki mają certyfikat BREEAM Very Good.",
    distances: [
      %{place: "Droga ekspresowa S10", distance: "3 km"},
      %{place: "Centrum Bydgoszczy", distance: "5 km"},
      %{place: "Port lotniczy Bydgoszcz", distance: "8 km"}
    ],
    buildings: [
      %{name: "Budynek 1.1", area_m2: 16539},
      %{name: "Budynek 2.2", area_m2: 10488},
      %{name: "Budynek 3", area_m2: 23053}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source: "https://accolade.eu/en/park/17/park-bydgoszcz-i",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :certificate,
      :buildings,
      :office_fit_out,
      :intended_use
    ]
  },
  "Accolade Funds Park Bydgoszcz II" => %{
    address: "ul. bł. Franciszka Dachtery 3, 85-820 Bydgoszcz",
    headline: "W Bydgoskim Parku Przemysłowo-Technologicznym, niespełna 5 km od centrum",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    certificate: "BREEAM Very Good",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, dystrybucja",
    description:
      "Park znajduje się w Bydgoskim Parku Przemysłowo-Technologicznym, przy obwodnicy miasta i w zasięgu dróg S10, S5 i S25. Jedna hala klasy A o wysokości 10 m jest przeznaczona dla logistyki i dystrybucji. Budynek ma certyfikat BREEAM Very Good.",
    distances: [
      %{place: "Droga ekspresowa S10", distance: "3 km"},
      %{place: "Centrum Bydgoszczy", distance: "5 km"},
      %{place: "Port lotniczy Bydgoszcz", distance: "8 km"}
    ],
    buildings: [
      %{name: "Budynek 1.1", area_m2: 36885}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source: "https://accolade.eu/en/park/24/park-bydgoszcz-ii",
    from_park_page: [:address, :clear_height_m, :certificate, :buildings]
  },
  "Exeter Park Wrocław" => %{
    address: "Bielany Wrocławskie, gm. Kobierzyce",
    headline: "Na południe od Wrocławia, przy węzłach Bielany Wrocławskie i Wrocław Południe",
    column_grid: "12 × 22,5 m",
    fire_protection: "Instalacja tryskaczowa, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki dachowe",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, dystrybucja",
    description:
      "Park leży w Bielanach Wrocławskich, przy skrzyżowaniu autostrad A4 i A8 z drogą S8. Dwie hale typu big box klasy A o wysokości składowania 10 m służą logistyce i dystrybucji. Hale są ogrzewane, wyposażone w tryskacze, doki i bramy z poziomu zero.",
    distances: [
      %{place: "Autostrada A4, węzeł Bielany Wrocławskie", distance: "2 km"},
      %{place: "Centrum Wrocławia", distance: "15 km"},
      %{place: "Port lotniczy Wrocław", distance: "9 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source: "https://www.axiimmo.com/en/warehouse-space/exeter-park-wroclaw-mp11935",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :intended_use,
      :property_type,
      :heating
    ]
  },
  "Exeter Park Szczecin I" => %{
    address: "Szczecin, północna część miasta",
    headline: "W Szczecinie, z dojazdem do autostrady A6 i drogi S3",
    column_grid: "12 × 24 m",
    fire_protection: "Instalacja tryskaczowa, monitoring i ochrona",
    loading: "Doki z rampami wyrównawczymi i uszczelnieniami, bez bram z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, produkcja",
    description:
      "Park, znany też jako North-West Logistic Park, leży w Szczecinie i ma połączenie z autostradą A6 oraz drogą S3, w zasięgu granicy z Niemcami i portów morskich. Pięć budynków o wysokości składowania 10 m mieści powierzchnie magazynowe, produkcyjne i biurowe. Hale mają ogrzewanie gazowe i elektryczne, tryskacze oraz doki z rampami wyrównawczymi.",
    distances: [
      %{place: "Autostrada A6, węzeł Szczecin Kijewo", distance: "8 km"},
      %{place: "Centrum Szczecina", distance: "12 km"},
      %{place: "Port lotniczy Szczecin-Goleniów", distance: "30 km"},
      %{place: "Port morski Świnoujście", distance: "100 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "6",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/szczecin-region/north-west-logistic-park/",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :intended_use,
      :heating
    ]
  },
  "Exeter Bydgoszcz" => %{
    address: "ul. Hermana Frankego 9, Bydgoszcz",
    headline: "W strefie przemysłowej Bydgoszczy, około 5 km od drogi krajowej nr 10",
    column_grid: "12 × 24 m",
    fire_protection: "Bez instalacji tryskaczowej według oferty pośrednika, monitoring i ochrona",
    loading: "Bramy z poziomu zero, bez doków",
    lighting: "Świetliki dachowe",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Produkcja, lekki przemysł, magazyn",
    description:
      "Obiekt stoi przy ul. Hermana Frankego w przemysłowej części Bydgoszczy, około 15 minut jazdy od centrum. To jeden budynek z 2008 roku o wysokości do 10,7 m, przystosowany głównie do produkcji i lekkiego przemysłu, a także do magazynowania. Hala ma bramy z poziomu zero i świetliki, bez doków i bez instalacji tryskaczowej.",
    distances: [
      %{place: "Droga krajowa nr 10", distance: "5 km"},
      %{place: "Centrum Bydgoszczy", distance: "8 km"},
      %{place: "Port lotniczy Bydgoszcz", distance: "10 km"},
      %{place: "Droga krajowa nr 80", distance: "7 km"}
    ],
    clear_height_m: "10.7",
    floor_load_t_m2: "5",
    property_type: :light_production,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/exeter-bydgoszcz-a-class-warehouse-for-lease-mp11083",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :intended_use,
      :property_type
    ]
  },
  "Marq Łódź III" => %{
    address: "ul. Brzezińska 275D, 92-776 Łódź",
    headline: "We wschodniej Łodzi, przy drodze krajowej nr 72 i węźle Brzeziny na A1",
    column_grid: "12 × 22,6 m",
    fire_protection: "Instalacja tryskaczowa, klapy dymowe, obciążenie ogniowe ponad 4000 MJ/m²",
    loading: "Doki hydrauliczne i bramy z poziomu zero",
    lighting: "LED, świetliki",
    certificate: "BREEAM Very Good",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Park leży na Nowosolnej we wschodniej części Łodzi, bezpośrednio przy drodze krajowej nr 72 i około 5 km od autostrady A1. Trzy budynki o wysokości składowania 10 m i posadzce o nośności 7 t/m² nadają się na magazyn, logistykę i lekką produkcję. Obiekt ma oświetlenie LED, tryskacze i certyfikat BREEAM.",
    distances: [
      %{place: "Autostrada A1, węzeł Brzeziny", distance: "5 km"},
      %{place: "Centrum Łodzi", distance: "10 km"},
      %{place: "Port lotniczy Łódź", distance: "16 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "7",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/marq-glp-lodz-iii-logistics-centre-space-for-lease-in-lodz-mp11473/",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :certificate,
      :office_fit_out,
      :intended_use,
      :heating
    ]
  },
  "Hillwood Łódź Chocianowice II" => %{
    address: "Chocianowice, Łódź Górna, przy drodze krajowej nr 14",
    headline: "W południowej Łodzi, bezpośrednio przy drodze krajowej nr 14",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze ESFR K360, klapy dymowe, obciążenie ogniowe ponad 4000 MJ/m²",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, składowanie, lekka produkcja",
    description:
      "Park leży w południowej części Łodzi z bezpośrednim wjazdem na drogę krajową nr 14, około 8 km od drogi S14 i od centrum miasta. Jeden budynek klasy A nadaje się na magazyn, składowanie i lekką produkcję. Hala ma tryskacze ESFR K360, oświetlenie LED, doki i bramy z poziomu zero.",
    distances: [
      %{place: "Droga ekspresowa S14", distance: "8 km"},
      %{place: "Centrum Łodzi", distance: "8 km"},
      %{place: "Port lotniczy Łódź", distance: "9 km"},
      %{place: "Autostrada A1", distance: "17 km"}
    ],
    buildings: [
      %{name: "Budynek A", area_m2: 19994}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/warehouse-for-lease-at-hillwood-lodz-chocianowice-ii-directly-by-the-lodz-bypass-mp12416",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :buildings,
      :intended_use
    ]
  },
  "Hillwood Wrocław East II" => %{
    address: "Wojkowice, gm. Żórawina",
    headline: "Na południe od Wrocławia, przy węźle Wrocław Wschód na autostradzie A4",
    column_grid: "12 × 24 m",
    fire_protection:
      "Instalacja tryskaczowa, tryskacze K360 w części przystosowanej do składowania opon",
    loading: "Doki z rampami ruchomymi i kołnierzami uszczelniającymi, bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, dystrybucja",
    description:
      "Park leży w Wojkowicach w gminie Żórawina, tuż przy zjeździe z autostrady A4 i około 20 km od centrum Wrocławia. Cztery ogrzewane budynki o wysokości 10 m i posadzce o nośności 6 t/m² służą magazynowaniu i dystrybucji. Część powierzchni ma tryskacze K360 i jest przystosowana do składowania opon.",
    distances: [
      %{place: "Autostrada A4, węzeł Wrocław Wschód", distance: "0,1 km"},
      %{place: "Centrum Wrocławia", distance: "20 km"},
      %{place: "Port lotniczy Wrocław", distance: "25 km"},
      %{place: "Stacja kolejowa", distance: "2,7 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "6",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/wroclaw-regio/hillwood-wroclaw-east-ii-warehouses-for-rent-close-a4-motorway",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :intended_use,
      :heating
    ]
  },
  "Logicor Teresin" => %{
    address: "Teresin, pow. sochaczewski, przy drodze krajowej nr 92",
    headline: "Zachodnie okolice Warszawy, przy trasie Warszawa–Poznań",
    column_grid: "12 × 25 m",
    fire_protection: "Tryskacze, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, dystrybucja",
    description:
      "Park leży w Teresinie, około 33 km na zachód od centrum Warszawy, przy drodze krajowej w kierunku Poznania i z dojazdem do autostrady A2. Hala klasy A o wysokości 10 m nadaje się na magazyn dystrybucyjny i obsługę logistyczną regionu warszawskiego. Obiekt ma instalację tryskaczową i klapy dymowe.",
    distances: [
      %{place: "Autostrada A2, węzeł Wiskitki", distance: "15 km"},
      %{place: "Centrum Warszawy", distance: "33 km"},
      %{place: "Lotnisko Chopina w Warszawie", distance: "31 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source: "https://industrialpl.azurewebsites.net/en/parks/warsaw-suburbs/98-logicor-teresin",
    from_park_page: [
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection
    ]
  },
  "Logicor Święcice II" => %{
    address: "Święcice, między Ożarowem Mazowieckim a Błoniem, przy drodze krajowej nr 92",
    headline: "Między Ożarowem Mazowieckim a Błoniem, przy drodze krajowej nr 92",
    column_grid: "12 × 22 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, dystrybucja",
    description:
      "Park znajduje się w Święcicach, około 19 km na zachód od Warszawy, bezpośrednio przy drodze krajowej nr 92 i 15 km od węzła Konotopa. Hale klasy A o wysokości 10 m sprawdzają się w dystrybucji na rynek warszawski i w obsłudze logistycznej. Standard obejmuje posadzkę o nośności 5 t/m².",
    distances: [
      %{place: "Węzeł Konotopa (A2/S8)", distance: "15 km"},
      %{place: "Centrum Warszawy", distance: "19 km"},
      %{place: "Lotnisko Chopina w Warszawie", distance: "25 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://industrialpl.azurewebsites.net/en/parks/warsaw-suburbs/97-logicor-swiecice-ii",
    from_park_page: [:distances, :clear_height_m, :column_grid, :floor_load_t_m2]
  },
  "Logicor Park Okęcie" => %{
    address: "ul. Szyszkowa, Warszawa Włochy",
    headline: "W granicach Warszawy, 2 km od Lotniska Chopina",
    column_grid: "12 × 13,5 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki rozładunkowe i bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Biura klimatyzowane, aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka miejska, dystrybucja",
    description:
      "Park leży na warszawskich Włochach, w pobliżu Alei Krakowskiej, około 2 km od Lotniska Chopina i węzła Opacz na trasie S8. Cztery hale z modułami o niższej wysokości składowania nadają się do logistyki miejskiej, dystrybucji ostatniej mili i obsługi ładunków lotniczych. Budynki mają tryskacze, doki oraz bramy z poziomu zero.",
    distances: [
      %{place: "Droga ekspresowa S8, węzeł Opacz", distance: "2 km"},
      %{place: "Centrum Warszawy", distance: "9 km"},
      %{place: "Lotnisko Chopina w Warszawie", distance: "2 km"}
    ],
    clear_height_m: "7.2",
    floor_load_t_m2: "5",
    property_type: :urban_logistics,
    heating: true,
    source: "https://www.axiimmo.com/en/warehouse-space/logicor-park-okecie-mp10107",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading
    ]
  },
  "MLP Łódź II" => %{
    address: "Łódź Górna, południowa część miasta, przy obwodnicy w ciągu DK14",
    headline: "Południe Łodzi, przy obwodnicy w ciągu drogi krajowej nr 14",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Park powstaje w dzielnicy Łódź Górna, 9 km od centrum miasta i 8 km od drogi ekspresowej S14, z dojazdem do autostrady A1. Hale klasy A o wysokości 12 m są przeznaczone na magazyny, logistykę i lekką produkcję. Budynki mają tryskacze ESFR, oświetlenie LED i ogrzewanie gazowe.",
    distances: [
      %{place: "Droga ekspresowa S14", distance: "8 km"},
      %{place: "Centrum Łodzi", distance: "9 km"},
      %{place: "Port Lotniczy Łódź im. Władysława Reymonta", distance: "8 km"},
      %{place: "Autostrada A1", distance: "17 km"}
    ],
    clear_height_m: "12",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/mlp-lodz-ii-new-warehouse-park-in-lodz-gorna-district-mp12283",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :heating
    ]
  },
  "MLP Bieruń" => %{
    address: "Bieruń, teren specjalnej strefy ekonomicznej, około 2 km od Tychów",
    headline: "Na Górnym Śląsku, 2 km od Tychów, blisko S1 i A4",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze, klapy dymowe, kurtyny dymowe",
    loading: "Doki z rampami hydraulicznymi, bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn wysokiego składowania, produkcja",
    description:
      "Park leży w Bieruniu na terenie specjalnej strefy ekonomicznej, około 2 km od Tychów, z dojazdem do drogi ekspresowej S1 i autostrady A4. Cztery ogrzewane hale o wysokości 10 m są przystosowane do składowania wysokiego i produkcji. Standard obejmuje posadzkę o nośności 6 t/m², tryskacze oraz doki z rampami hydraulicznymi.",
    distances: [
      %{place: "Droga ekspresowa S1 w Tychach", distance: "6 km"},
      %{place: "Centrum Katowic", distance: "26 km"},
      %{place: "Lotnisko Katowice-Pyrzowice", distance: "55 km"},
      %{place: "Centrum Tychów", distance: "2 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "6",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/silesia-region/warehouse-spaces-mlp-bierun-poland/",
    from_park_page: [
      :address,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :intended_use,
      :heating
    ]
  },
  "MLP Wrocław Psie Pole" => %{
    address: "ul. Łąkowa 23, 55-095 Mirków",
    headline: "Północny wschód Wrocławia, 9 km od węzła drogi ekspresowej S8",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze ESFR, świetliki i klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    certificate: "BREEAM dla wybranych budynków",
    office_fit_out: "Biura na życzenie najemcy",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Park leży w Mirkowie przy wrocławskim Psim Polu, 14 km od centrum miasta i 9 km od węzła drogi ekspresowej S8. Hale klasy A o wysokości 10 m nadają się na magazyny, logistykę i lekką produkcję. Standard obejmuje posadzkę o nośności 6 t/m², tryskacze ESFR, oświetlenie LED i ogrzewanie gazowe.",
    distances: [
      %{place: "Droga ekspresowa S8, najbliższy węzeł", distance: "9 km"},
      %{place: "Centrum Wrocławia", distance: "14 km"},
      %{place: "Port Lotniczy Wrocław", distance: "29 km"},
      %{place: "Autostrada A4, węzeł Bielany Wrocławskie", distance: "22 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "6",
    property_type: :big_box,
    heating: true,
    source: "https://mlpgroup.com/en/parks/mlp-wroclaw/",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :lighting,
      :certificate,
      :office_fit_out,
      :heating
    ]
  },
  "Mapletree Park Będzin" => %{
    address: "Będzin, przy granicy z Sosnowcem",
    headline: "W Będzinie przy granicy z Sosnowcem, 13 km od Katowic",
    column_grid: "12 × 24 m",
    fire_protection: "Tryskacze, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, dystrybucja, lekka produkcja",
    description:
      "Park leży w Będzinie przy granicy z Sosnowcem, około 13 km od Katowic, z dojazdem do drogi ekspresowej S1 i autostrady A4. Dwie ogrzewane hale klasy A o wysokości 10 m służą do składowania i dystrybucji oraz lekkiej produkcji. Posadzka ma nośność 5 t/m², a w jednym z budynków 7 t/m².",
    distances: [
      %{place: "Droga ekspresowa S86 w Będzinie", distance: "3 km"},
      %{place: "Centrum Katowic", distance: "13 km"},
      %{place: "Lotnisko Katowice-Pyrzowice", distance: "30 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/gorny-slask-region/bedzin/warehouse-for-rent-bedzin-close-katowice-mapletree-park-bedzin-poland-south-mp4953",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :intended_use,
      :heating
    ]
  },
  "P3 Park Gliwice" => %{
    address: "Gliwice, przy zjeździe z autostrady A4",
    headline: "Przy zjeździe z autostrady A4, na zachód od aglomeracji katowickiej",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze w standardzie NFPA 13, obciążenie ogniowe powyżej 4000 MJ",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED z czujnikami ruchu",
    certificate: "BREEAM Excellent (planowany)",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Logistyka, magazyn, dystrybucja, e-commerce, produkcja",
    description:
      "Park leży w Gliwicach, niespełna 2 km od autostrady A4 i w zasięgu autostrady A1. Budynek o wysokości 12 m i posadzce o nośności 7,5 t/m² jest przeznaczony dla logistyki, dystrybucji, e-commerce i produkcji. Standard obejmuje tryskacze według NFPA 13 i oświetlenie LED.",
    distances: [
      %{place: "Autostrada A4, najbliższy węzeł", distance: "1,8 km"},
      %{place: "Centrum Katowic", distance: "30 km"},
      %{place: "Lotnisko Katowice-Pyrzowice", distance: "40 km"},
      %{place: "Centrum Gliwic", distance: "6 km"}
    ],
    buildings: [
      %{name: "Budynek 1", area_m2: 98938}
    ],
    clear_height_m: "12",
    floor_load_t_m2: "7.5",
    property_type: :big_box,
    heating: true,
    source: "https://www.p3parks.com/our-locations/poland/p3-gliwice",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :floor_load_t_m2,
      :fire_protection,
      :lighting,
      :certificate,
      :buildings,
      :intended_use,
      :heating
    ]
  },
  "P3 Wrocław City" => %{
    address: "ul. Rakietowa 35, 54-615 Wrocław",
    headline: "W granicach Wrocławia, przy lotnisku i autostradowej obwodnicy A8",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze w standardzie NFPA 13, obciążenie ogniowe powyżej 4000 MJ",
    loading: "Co najmniej jeden dok na 750 m² powierzchni magazynowej",
    lighting: "Energooszczędne LED",
    certificate: "BREEAM Excellent",
    office_fit_out: "Aranżacja pod najemcę, możliwy showroom",
    intended_use: "Logistyka miejska, magazyn, dystrybucja, showroom",
    description:
      "Obiekt stoi przy ul. Rakietowej we Wrocławiu, tuż obok lotniska i obwodnicy A8, około 10 km od centrum miasta. Elastyczne moduły nadają się do logistyki miejskiej, dostaw ostatniej mili i dystrybucji regionalnej, także z funkcją showroomu lub punktu odbioru. Budynek ma 10 m wysokości, tryskacze według NFPA 13 i oświetlenie LED.",
    distances: [
      %{place: "Autostrada A8, węzeł Wrocław Lotnisko", distance: "2 km"},
      %{place: "Centrum Wrocławia", distance: "10 km"},
      %{place: "Port Lotniczy Wrocław", distance: "1 km"}
    ],
    buildings: [
      %{name: "Budynek 1", area_m2: 16700}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :urban_logistics,
    heating: true,
    source: "https://www.p3parks.com/our-locations/poland/p3-wroclaw-city",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :certificate,
      :buildings,
      :intended_use
    ]
  },
  "Prologis Park Dąbrowa Górnicza" => %{
    address: "ul. Roździeńskiego 12, 41-303 Dąbrowa Górnicza",
    headline: "We wschodniej części aglomeracji śląskiej, przy S1 i drodze nr 94",
    column_grid: "12 × 24 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki i bramy z poziomu zero, bocznica kolejowa",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, dystrybucja",
    description:
      "Park leży w Dąbrowie Górniczej w pobliżu drogi ekspresowej S1 i drogi krajowej nr 94, z dojazdem do autostrady A4 i lotniska w Pyrzowicach. Ogrzewane hale o wysokości 10 m służą do magazynowania i dystrybucji, a park ma bocznicę kolejową. Standard obejmuje tryskacze, klapy dymowe, doki oraz bramy z poziomu zero.",
    distances: [
      %{place: "Droga ekspresowa S1, węzeł w Dąbrowie Górniczej", distance: "3 km"},
      %{place: "Centrum Katowic", distance: "20 km"},
      %{place: "Lotnisko Katowice-Pyrzowice", distance: "25 km"},
      %{place: "Terminal szerokotorowy w Sławkowie", distance: "12 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/pm-slaskie/dabrowa-gornicza/prologis-park-dobrowa-gornicza",
    from_park_page: [
      :address,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :heating
    ]
  },
  "Prologis Park Wrocław I" => %{
    address: "ul. Magazynowa 1, 55-040 Bielany Wrocławskie",
    headline: "W Bielanach Wrocławskich, przy węźle autostrady A4",
    column_grid: "12 × 25 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki przeładunkowe i bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, dystrybucja",
    description:
      "Park leży w Bielanach Wrocławskich przy węźle autostrady A4, około 15 km od centrum Wrocławia, z dojazdem do tras A8, S5 i S8. Pięć ogrzewanych hal o wysokości składowania 10 m służy do magazynowania i dystrybucji dla firm o różnym profilu. Standard obejmuje tryskacze ESFR, doki oraz bramy z poziomu zero.",
    distances: [
      %{place: "Autostrada A4, węzeł Bielany Wrocławskie", distance: "1 km"},
      %{place: "Centrum Wrocławia", distance: "15 km"},
      %{place: "Port Lotniczy Wrocław", distance: "9 km"},
      %{place: "Granica z Niemcami", distance: "157 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/bielany-wroclawskie-2/prologis-park-wroclaw",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :heating
    ]
  },
  "Waimea Cargo Terminal Szczecin Airport" => %{
    address: "Port Lotniczy Szczecin-Goleniów, Glewice, gm. Goleniów",
    headline: "Przy płycie lotniska Szczecin-Goleniów, blisko dróg S3 i S6",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Terminal cargo, obsługa ładunków lotniczych, magazyn, odprawy celne",
    description:
      "Terminal przylega do Portu Lotniczego Szczecin-Goleniów i stanowi część jego infrastruktury, kilka kilometrów od dróg ekspresowych S3 i S6. Obiekt służy do obsługi ładunków lotniczych, magazynowania, czasowego składowania, odpraw celnych i logistyki e-commerce. Budynek z częścią biurowo-socjalną oddano do użytku w 2019 roku.",
    distances: [
      %{place: "Drogi ekspresowe S3 i S6, węzeł Goleniów Północ", distance: "6 km"},
      %{place: "Centrum Szczecina", distance: "45 km"},
      %{place: "Port Lotniczy Szczecin-Goleniów", distance: "0,5 km"},
      %{place: "Port morski w Szczecinie", distance: "42 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://dlapilota.pl/wiadomosci/polska/nowoczesny-terminal-cargo-na-lotnisku-w-szczecinie",
    from_park_page: [:address, :intended_use]
  },
  "SPACEPLUS Warsaw" => %{
    address: "Warszawa Targówek, przy trasie S8, w sąsiedztwie IKEA i Leroy Merlin",
    headline: "Małe moduły na Targówku, przy trasie S8",
    column_grid: "12 × 22,5 m",
    fire_protection: "Instalacja tryskaczowa, klapy dymowe",
    loading: "Bramy z poziomu zero przy każdym module",
    lighting: "LED, świetliki",
    office_fit_out: "Biuro przy każdym module, aranżacja pod najemcę",
    intended_use: "Mały magazyn z biurem, usługi, handel, lekka produkcja",
    description:
      "Park małych modułów magazynowo-biurowych w warszawskiej dzielnicy Targówek, w pobliżu trasy S8 i dużego węzła handlowego. Moduły łączą magazyn z biurem i nadają się dla firm usługowych, handlowych oraz lekkiej produkcji. Standard odpowiada nowym obiektom typu SBU.",
    distances: [
      %{place: "Trasa S8, węzeł Warszawa Targówek", distance: "1 km"},
      %{place: "Centrum Warszawy", distance: "9 km"},
      %{place: "Lotnisko Chopina w Warszawie", distance: "18 km"}
    ],
    clear_height_m: "8",
    floor_load_t_m2: "5",
    property_type: :small_units,
    heating: true,
    source:
      "https://www.property-forum.eu/news/speedwell-buys-warsaw-site-for-splaceplus-expansion/21526",
    from_park_page: [:address, :intended_use, :property_type]
  },
  "Logistic Centre Stryków III" => %{
    address: "Stryków, przy węźle Stryków autostrady A2",
    headline: "Przy węźle Stryków, blisko skrzyżowania autostrad A1 i A2",
    column_grid: "12 × 22,5 m",
    fire_protection:
      "Tryskacze ESFR, klapy dymowe, dopuszczalne obciążenie ogniowe do 4000 MJ/m²",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, produkcja",
    description:
      "Park trzech hal w Strykowie, tuż przy zjeździe z autostrady A2 i kilka kilometrów od węzła Łódź Północ, gdzie krzyżują się A1 i A2. Położenie w środku kraju sprzyja dystrybucji krajowej i międzynarodowej, a hale nadają się też dla produkcji. Standard klasy A z ogrzewaniem magazynu i biur.",
    distances: [
      %{place: "Autostrada A2, węzeł Stryków", distance: "1,5 km"},
      %{place: "Węzeł Łódź Północ (A1/A2)", distance: "6 km"},
      %{place: "Centrum Łodzi", distance: "19 km"},
      %{place: "Lotnisko Łódź im. Władysława Reymonta", distance: "30 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://axiimmo.com/en/warehouse-space/lodz-region/strykow/to-lease-warehouse-strykow-logistic-centre-strykow-3-central-poland-mp10964",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :intended_use,
      :heating
    ]
  },
  "BTV Park Łódź" => %{
    address: "ul. Wieńcowa, Łódź",
    headline: "Wschodnia Łódź, niecały kilometr od autostrady A1",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Hala we wschodniej części Łodzi, w dzielnicy Widzew, z szybkim wjazdem na autostradę A1. Powierzchnię można przystosować do logistyki, lekkiej produkcji lub długoterminowego składowania. Obiekt w standardzie klasy A, w zasięgu miejskiej komunikacji autobusowej.",
    distances: [
      %{place: "Autostrada A1, węzeł Brzeziny", distance: "0,9 km"},
      %{place: "Centrum Łodzi", distance: "11 km"},
      %{place: "Lotnisko Łódź im. Władysława Reymonta", distance: "17 km"},
      %{place: "Autostrada A2, węzeł Łódź Północ", distance: "17 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.sharespace.work/en/warehouses-to-rent/poland/lodz/widzew/btv-park-lodz-i",
    from_park_page: [:address, :intended_use]
  },
  "Magazyn Swadzim" => %{
    address: "Swadzim, gm. Tarnowo Podgórne",
    headline: "Zachodnie obrzeża Poznania, przy drodze ekspresowej S11",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Hala magazynowa w Swadzimiu, po zachodniej stronie Poznania, przy zachodniej obwodnicy miasta. Lokalizacja sprawdza się w dystrybucji na Poznań i zachodnią Polskę oraz w obsłudze ruchu w stronę granicy z Niemcami. Standard typowy dla nowoczesnych hal klasy A.",
    distances: [
      %{place: "Droga ekspresowa S11, węzeł Poznań Tarnowo Podgórne", distance: "1 km"},
      %{place: "Centrum Poznania", distance: "13 km"},
      %{place: "Lotnisko Poznań Ławica", distance: "8 km"},
      %{place: "Autostrada A2, węzeł Poznań Zachód", distance: "11 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source: nil,
    from_park_page: []
  },
  "Hala magazynowo-produkcyjna Luboń" => %{
    address: "Luboń, pow. poznański",
    headline: "Południowa granica Poznania, blisko autostrady A2",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Lekka produkcja, magazyn, logistyka",
    description:
      "Hala magazynowo-produkcyjna w Luboniu, mieście graniczącym z Poznaniem od południa, niedaleko węzła autostrady A2. Nadaje się do lekkiej produkcji, magazynowania i dystrybucji miejskiej. Standard typowy dla nowoczesnych hal klasy A.",
    distances: [
      %{place: "Autostrada A2, węzeł Poznań Luboń", distance: "2 km"},
      %{place: "Centrum Poznania", distance: "8 km"},
      %{place: "Lotnisko Poznań Ławica", distance: "12 km"},
      %{place: "Droga ekspresowa S5/S11, węzeł Poznań Zachód", distance: "9 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :light_production,
    heating: true,
    source: nil,
    from_park_page: []
  },
  "Magazyn Niepołomice" => %{
    address: "Niepołomice, pow. wielicki",
    headline: "Strefa przemysłowa na wschód od Krakowa, przy autostradzie A4",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Hala magazynowa w Niepołomicach, w strefie przemysłowej na wschód od Krakowa, z dojazdem do autostrady A4. Lokalizacja odpowiada firmom obsługującym Kraków i Małopolskę oraz zakładom produkcyjnym z okolicy. Standard typowy dla nowoczesnych hal klasy A.",
    distances: [
      %{place: "Autostrada A4, węzeł Niepołomice", distance: "5 km"},
      %{place: "Centrum Krakowa", distance: "25 km"},
      %{place: "Lotnisko Kraków Balice", distance: "40 km"},
      %{place: "Droga ekspresowa S7, węzeł Kraków Bieżanów", distance: "14 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source: nil,
    from_park_page: []
  },
  "Moduły przy lotnisku Balice" => %{
    address: "Balice, gm. Zabierzów",
    headline: "Obok lotniska Kraków Balice i węzła autostrady A4",
    column_grid: "12 × 22,5 m",
    fire_protection: "Tryskacze ESFR, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, logistyka, lekka produkcja",
    description:
      "Moduły magazynowe w Balicach, przy krakowskim lotnisku i zachodniej obwodnicy miasta. Lokalizacja pasuje do dystrybucji miejskiej, obsługi ładunków lotniczych i lekkiej produkcji. Standard typowy dla nowoczesnych hal klasy A.",
    distances: [
      %{place: "Autostrada A4, węzeł Balice", distance: "2 km"},
      %{place: "Centrum Krakowa", distance: "12 km"},
      %{place: "Lotnisko Kraków Balice", distance: "2 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source: nil,
    from_park_page: []
  },
  "Multipark Gdańsk" => %{
    address: "ul. Szczęśliwa, Gdańsk",
    headline: "Zachodni Gdańsk, przy węźle drogi ekspresowej S6",
    column_grid: "12 × 22,5 m",
    fire_protection: "Instalacja tryskaczowa, obciążenie ogniowe do 4000 MJ/m²",
    loading: "Doki i bramy segmentowe z poziomu zero, wjazd dla samochodów dostawczych",
    lighting: "LED, świetliki",
    office_fit_out: "Biuro przy każdym module",
    intended_use: "Małe moduły magazynowe, usługi, lekka produkcja",
    description:
      "Park małych modułów magazynowych w zachodniej części Gdańska, tuż przy węźle Obwodnicy Trójmiasta. Moduły z bramami segmentowymi i częścią biurową są przeznaczone dla lokalnych firm, usług, kurierów i lekkiej produkcji. W pobliżu znajdują się przystanki autobusowe i stacja kolei metropolitalnej.",
    distances: [
      %{place: "Droga ekspresowa S6, węzeł Gdańsk Karczemki", distance: "1 km"},
      %{place: "Centrum Gdańska", distance: "10 km"},
      %{place: "Lotnisko Gdańsk im. Lecha Wałęsy", distance: "7 km"},
      %{place: "Port Gdańsk", distance: "20 km"}
    ],
    clear_height_m: "9",
    floor_load_t_m2: "5",
    property_type: :small_units,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/multipark-gdansk-small-warehouses-mp11920",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :fire_protection,
      :loading,
      :lighting,
      :intended_use,
      :property_type,
      :heating
    ]
  },
  "City Flex Gdynia" => %{
    address: "ul. Hutnicza, Gdynia",
    headline: "Magazyn miejski w Gdyni, blisko portu i Obwodnicy Trójmiasta",
    column_grid: "12 × 24 m",
    fire_protection: "Instalacja tryskaczowa, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Logistyka miejska, magazyn, lekka produkcja",
    description:
      "Jednobudynkowy magazyn miejski w północnej części Gdyni, w pobliżu portu i z bezpośrednim wyjazdem na Obwodnicę Trójmiasta. Sprawdza się w logistyce ostatniej mili, obsłudze ładunków portowych i lekkiej produkcji. Hala w standardzie klasy A.",
    distances: [
      %{place: "Obwodnica Trójmiasta S6, węzeł Gdynia Chylonia", distance: "2 km"},
      %{place: "Centrum Gdyni", distance: "6 km"},
      %{place: "Lotnisko Gdańsk im. Lecha Wałęsy", distance: "27 km"},
      %{place: "Port Gdynia, terminale kontenerowe", distance: "4 km"}
    ],
    buildings: [
      %{name: "Budynek A", area_m2: 15230}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :urban_logistics,
    heating: true,
    source:
      "https://www.axiimmo.com/en/warehouse-space/trojmiasto-region/gdynia/For-rent-warehouse-city-logistics-gdynia-northern-poland-7r-city-flex-gdynia-park-mp11076",
    from_park_page: [
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :buildings,
      :intended_use,
      :property_type,
      :heating
    ]
  },
  "Westside Szczecin" => %{
    address: "ul. Kasztanowa, Szczecin",
    headline: "Południowo-zachodni Szczecin, kilka kilometrów od autostrady A6",
    column_grid: "12 × 22,6 m",
    fire_protection: "Instalacja tryskaczowa, klapy dymowe",
    loading: "Doki i bramy z poziomu zero",
    lighting: "LED, świetliki",
    certificate: "BREEAM Excellent (poziom docelowy)",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Logistyka, dystrybucja, lekka produkcja",
    description:
      "Kompleks magazynowo-biurowy w południowo-zachodniej części Szczecina, przy obwodnicy miasta, z dojazdem do A6, S3 i przejścia granicznego w Kołbaskowie. Nadaje się do logistyki, dystrybucji i lekkiej produkcji, także z myślą o rynku niemieckim. Hale klasy A są ogrzewane pompami ciepła.",
    distances: [
      %{place: "Autostrada A6", distance: "4,1 km"},
      %{place: "Centrum Szczecina", distance: "8 km"},
      %{place: "Lotnisko Szczecin Goleniów", distance: "49 km"},
      %{place: "Autostrada A11, granica z Niemcami w Kołbaskowie", distance: "8 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "7",
    property_type: :big_box,
    heating: true,
    source:
      "https://www.sharespace.work/en/warehouses-to-rent/poland/szczecin/other/westside-szczecin",
    from_park_page: [
      :address,
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :lighting,
      :certificate,
      :office_fit_out,
      :intended_use,
      :heating
    ]
  },
  "Szczecin-Stargard Warehouse Centre" => %{
    address: "Stargard, woj. zachodniopomorskie",
    headline: "Stargard, kilka kilometrów od drogi ekspresowej S10",
    column_grid: "12 × 24 m",
    fire_protection: "Instalacja tryskaczowa, klapy dymowe",
    loading: "Doki hydrauliczne i bramy z poziomu zero, osobna brama w każdym małym module",
    lighting: "LED, świetliki",
    office_fit_out: "Aranżacja pod najemcę",
    intended_use: "Magazyn, lekka produkcja, małe moduły, logistyka ostatniej mili",
    description:
      "Centrum magazynowe w Stargardzie, na wschód od Szczecina, z dojazdem do S10 oraz dalej do A6, S3 i S6. Obejmuje halę wielkopowierzchniową do składowania lub lekkiej produkcji oraz halę podzieloną na małe moduły, każdy z własną bramą. Teren jest ogrodzony i monitorowany, a w pobliżu przebiega linia kolejowa do portu.",
    distances: [
      %{place: "Droga ekspresowa S10, zjazd Stargard", distance: "6 km"},
      %{place: "Centrum Szczecina", distance: "37 km"},
      %{place: "Lotnisko Szczecin Goleniów", distance: "35 km"},
      %{place: "Autostrada A6 oraz drogi S3 i S6", distance: "24 km"}
    ],
    clear_height_m: "10",
    floor_load_t_m2: "5",
    property_type: :big_box,
    heating: true,
    source:
      "https://axiimmo.com/en/warehouse-space/region-szczecin/szczecin-stargard-warehouse-centre-for-rent-warehouse-space-north-western-poland-mp12354",
    from_park_page: [
      :distances,
      :clear_height_m,
      :column_grid,
      :floor_load_t_m2,
      :fire_protection,
      :loading,
      :intended_use
    ]
  }
}
