# Model ER – Hotel (podstawa do diagramów Chen / Barker / UML)

## Encje i atrybuty

| Encja | Atrybuty (PK podkreślone logicznie: **pogrubione**) |
|---|---|
| Osoba | **id_osoby**, imie, nazwisko, email, data_urodzenia, adres (kod_pocztowy, miasto, ulica, kraj) |
| Gość (podtyp Osoby) | numer_dokumentu, narodowosc, czy_vip, data_rejestracji, **telefon** (wielowartościowy) |
| Pracownik (podtyp Osoby) | data_zatrudnienia, pensja, czy_aktywny |
| Stanowisko | **id_stanowiska**, nazwa, pensja_min, pensja_max |
| TypPokoju | **id_typu**, nazwa, liczba_osob, cena_za_dobe, opis |
| Pokój | **id_pokoju**, numer, pietro, status |
| Rezerwacja | **id_rezerwacji**, data_utworzenia, status, uwagi |
| Usługa | **id_uslugi**, nazwa, cena, opis |
| Faktura | **id_faktury**, numer, data_wystawienia, kwota_netto, stawka_vat |
| Płatność | **id_platnosci**, kwota, data_platnosci, metoda |
| Sprzątanie | **id_sprzatania**, data_sprzatania, status, uwagi |

Razem 11 encji (z Osobą, Gościem i Pracownikiem liczonymi osobno).

## Hierarchia

`Osoba` → `Gość` | `Pracownik` (specjalizacja rozłączna, niecałkowita: osoba jest gościem albo pracownikiem).

## Związki

| # | Związek | Kardynalność | Udział | Uwagi |
|---|---|---|---|---|
| 1 | Gość – dokonuje – Rezerwacja | 1 : N | Gość: opcjonalny, Rezerwacja: obowiązkowy | rezerwacja zawsze ma gościa |
| 2 | Pracownik – obsługuje – Rezerwacja | 1 : N | Pracownik: opcjonalny, Rezerwacja: opcjonalny | recepcjonista może być nieprzypisany |
| 3 | Rezerwacja – obejmuje – Pokój | M : N | oba opcjonalne po stronie Pokoju, obowiązkowy po stronie Rezerwacji | **związek z atrybutami:** data_od, data_do, cena_za_dobe, liczba_gosci |
| 4 | Rezerwacja – zamawia – Usługa | M : N | Rezerwacja: opcjonalny, Usługa: opcjonalny | **związek z atrybutami:** data_realizacji, ilosc, cena_jednostkowa |
| 5 | TypPokoju – opisuje – Pokój | 1 : N | Pokój: obowiązkowy, TypPokoju: opcjonalny | |
| 6 | Stanowisko – zajmuje – Pracownik | 1 : N | Pracownik: obowiązkowy, Stanowisko: opcjonalny | |
| 7 | Pracownik – nadzoruje – Pracownik | 1 : N | opcjonalny po obu stronach | **związek unarny** (przełożony) |
| 8 | Rezerwacja – jest rozliczona – Faktura | 1 : 0..1 | Faktura: obowiązkowy, Rezerwacja: opcjonalny | |
| 9 | Rezerwacja – jest opłacana – Płatność | 1 : N | Płatność: obowiązkowy | |
| 10 | Faktura – obejmuje – Płatność | 1 : N | Płatność: opcjonalny (może nie mieć faktury) | |
| 11 | Pracownik – wykonuje – Sprzątanie | 1 : N | Sprzątanie: obowiązkowy | |
| 12 | Pokój – jest sprzątany – Sprzątanie | 1 : N | Sprzątanie: obowiązkowy | |
| 13 | Gość – ma – telefon | 1 : N | **atrybut wielowartościowy** | |

## Konwencja nazewnicza

Nazwy w kodzie (tabele, kolumny, ograniczenia, wartości `ENUM`) są po angielsku, a dane w tabelach po polsku.
Na diagramach ER encje można nazywać po polsku; poniższa tabela mapuje je na tabele w bazie.

| Encja (diagram) | Tabela | Klucz główny |
|---|---|---|
| Osoba | `person` | `person_id` |
| Gość | `guest` | `person_id` (FK do `person`) |
| Telefon gościa (atrybut wielowartościowy) | `guest_phone` | (`person_id`, `phone`) |
| Pracownik | `employee` | `person_id` (FK do `person`) |
| Stanowisko | `job_position` | `position_id` |
| Typ pokoju | `room_type` | `room_type_id` |
| Pokój | `room` | `room_id` |
| Rezerwacja | `reservation` | `reservation_id` |
| Rezerwacja–Pokój (związek M:N) | `reservation_room` | (`reservation_id`, `room_id`) |
| Usługa | `service` | `service_id` |
| Rezerwacja–Usługa (związek M:N) | `reservation_service` | (`reservation_id`, `service_id`, `service_date`) |
| Faktura | `invoice` | `invoice_id` |
| Płatność | `payment` | `payment_id` |
| Sprzątanie | `cleaning` | `cleaning_id` |

Wartości `ENUM`:

| Kolumna | Wartości |
|---|---|
| `room.status` | `AVAILABLE`, `OCCUPIED`, `CLEANING`, `MAINTENANCE` |
| `reservation.status` | `NEW`, `CONFIRMED`, `CHECKED_IN`, `COMPLETED`, `CANCELLED` |
| `payment.method` | `CASH`, `CARD`, `TRANSFER`, `BLIK` |
| `cleaning.status` | `SCHEDULED`, `IN_PROGRESS`, `DONE` |

## Konwersja – kluczowe decyzje

- **Hierarchia:** osobna tabela na każdy podtyp (`guest`, `employee`), klucz główny podtypu = klucz obcy do `person`.
- **Atrybut wielowartościowy:** tabela `guest_phone` (`person_id`, `phone`).
- **Związki M:N z atrybutami:** tabele `reservation_room` i `reservation_service`.
- **Związek unarny:** `employee.supervisor_id` -> `employee.person_id`.
- **Związek 1:0..1:** `invoice.reservation_id` z ograniczeniem UNIQUE.
