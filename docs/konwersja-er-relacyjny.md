# Konwersja modelu ER do modelu relacyjnego

Dokument opisuje kluczowe kroki przekształcenia modelu pojęciowego ER ([model-er.md](model-er.md)) w wynikowy schemat relacyjny zaimplementowany w [sql/01_schema.sql](../sql/01_schema.sql) (MariaDB, 14 tabel).

## Diagramy projektu

| Diagram | Pliki |
|---|---|
| Diagram ER – notacja Chena | [01_er_chen.svg](diagrams/01_er_chen.svg) / [01_er_chen.png](diagrams/01_er_chen.png) |
| Diagram ER – notacja Barkera | [02_er_barker.svg](diagrams/02_er_barker.svg) / [02_er_barker.png](diagrams/02_er_barker.png) |
| Diagram ER – notacja UML | [03_er_uml.svg](diagrams/03_er_uml.svg) / [03_er_uml.png](diagrams/03_er_uml.png) |
| Diagram modelu relacyjnego | [04_relational_schema.svg](diagrams/04_relational_schema.svg) / [04_relational_schema.png](diagrams/04_relational_schema.png) |

---

## Kluczowe kroki konwersji

### 1. Encje silne i atrybut złożony

Każda encja silna została odwzorowana na osobną tabelę z własnym sztucznym kluczem głównym (`AUTO_INCREMENT`): `person`, `job_position`, `room_type`, `room`, `reservation`, `service`, `invoice`, `payment`, `cleaning`.

Atrybut złożony **`adres`** z encji `Osoba` został spłaszczony do kolumn prostych w tabeli `person`:
- `postal_code` (`NULL`),
- `city` (`NULL`),
- `street` (`NULL`),
- `country` (`NOT NULL DEFAULT 'Polska'`).

Unikalne atrybuty naturalne zabezpieczono ograniczeniami `UNIQUE`: `person.email`, `guest.document_number`, `job_position.name`, `room_type.name`, `room.room_number`, `service.name`, `invoice.invoice_number`.

### 2. Hierarchia encji (`Osoba` → `Gość` | `Pracownik`)

Zastosowano strategię **osobnej tabeli na nadtyp i każdy podtyp** (*table-per-type*):
- `person` przechowuje wspólne dane osobowe (`person_id` jako PK),
- `guest` oraz `employee` przechowują atrybuty specyficzne podtypów, a ich klucz główny `person_id` jest jednocześnie kluczem obcym do `person.person_id` z regułą `ON DELETE CASCADE`.

Uzasadnienie:
- brak nadmiarowych wartości `NULL` (co występowałoby w jednej wspólnej tabeli),
- czysta separacja więzów obcych (np. `reservation.guest_id` wskazuje wyłącznie na `guest`, a `cleaning.employee_id` wyłącznie na `employee`),
- naturalne wsparcie dla specjalizacji niecałkowitej (osoba w `person` może nie być jeszcze przypisana ani do `guest`, ani do `employee`).

> [!NOTE]
> Rozłączność specjalizacji (`d` / `{disjoint}`) jest założeniem modelu biznesowego; w czystym DDL MariaDB bez dodatkowego wyzwalacza lub kolumny dyskryminującej jedna osoba mogłaby technicznie występować w obu tabelach podtypów.

### 3. Atrybut wielowartościowy (`Gość.telefon`)

W modelu relacyjnym każda komórka tabeli musi przechowywać wartość atomową (1NF). Dlatego atrybut wielowartościowy `telefon` wydzielono do osobnej tabeli **`guest_phone`**:
- klucz obcy `person_id` wskazuje na `guest(person_id)` z `ON DELETE CASCADE`,
- złożony klucz główny `(person_id, phone)` uniemożliwia wpisanie tego samego numeru dwukrotnie dla tego samego gościa.

### 4. Związki M:N z atrybutami

Oba związki wiele-do-wielu przekształcono w **tabele łączące** ze złożonymi kluczami głównymi i atrybutami związku:
1. **`reservation_room`** (`Rezerwacja` – *obejmuje* – `Pokój`):
   - PK: `(reservation_id, room_id)`,
   - atrybuty: `date_from`, `date_to`, `price_per_night`, `guest_count`,
   - ograniczenia: `CHECK (date_to > date_from)`, `CHECK (price_per_night > 0)`, `CHECK (guest_count > 0)`,
   - `price_per_night` jest **kopiowana** z `room_type` w chwili rezerwacji, dzięki czemu późniejsza zmiana cennika nie zmienia wartości historycznych rezerwacji.
2. **`reservation_service`** (`Rezerwacja` – *zamawia* – `Usługa`):
   - PK: `(reservation_id, service_id, service_date)` — włączenie `service_date` do klucza pozwala zamówić tę samą usługę w różnych dniach pobytu,
   - atrybuty: `quantity`, `unit_price`,
   - ograniczenia: `CHECK (quantity > 0)`, `CHECK (unit_price >= 0)`.

### 5. Związek unarny (`Pracownik` – *nadzoruje* – `Pracownik`)

Związek rekurencyjny 1:N został zrealizowany przez klucz obcy wskazujący na tę samą tabelę:
- `employee.supervisor_id` (`NULL`) → `employee.person_id` z regułą `ON DELETE SET NULL`.

Najwyższy przełożony (dyrektor hotelu) ma `supervisor_id IS NULL`.

### 6. Związek 1 : 0..1 (`Rezerwacja` – *jest rozliczona* – `Faktura`)

Faktura zawsze dotyczy dokładnie jednej rezerwacji, a rezerwacja może mieć zero lub jedną fakturę. Dlatego klucz obcy umieszczono po stronie obowiązkowej (`invoice`):
- `invoice.reservation_id` (`NOT NULL`) → `reservation(reservation_id)` z regułą `ON DELETE RESTRICT`,
- ograniczenie **`UNIQUE KEY uq_invoice_reservation (reservation_id)`** gwarantuje, że dla jednej rezerwacji nie można wystawić więcej niż jednej faktury.

### 7. Związki 1 : N

Dla każdego związku 1:N klucz główny strony „1” przeniesiono jako klucz obcy do tabeli po stronie „N”:
- `job_position.position_id` → `employee.position_id` (`NOT NULL`, `ON DELETE RESTRICT`),
- `room_type.room_type_id` → `room.room_type_id` (`NOT NULL`, `ON DELETE RESTRICT`),
- `guest.person_id` → `reservation.guest_id` (`NOT NULL`, `ON DELETE RESTRICT`),
- `employee.person_id` → `reservation.receptionist_id` (`NULL`, `ON DELETE SET NULL`),
- `reservation.reservation_id` → `payment.reservation_id` (`NOT NULL`, `ON DELETE RESTRICT`),
- `invoice.invoice_id` → `payment.invoice_id` (`NULL`, `ON DELETE SET NULL` — pozwala rejestrować zaliczki przed wystawieniem faktury),
- `room.room_id` → `cleaning.room_id` (`NOT NULL`, `ON DELETE CASCADE`),
- `employee.person_id` → `cleaning.employee_id` (`NOT NULL`, `ON DELETE RESTRICT`).

### 8. Zasady integralności (`ON DELETE`, `CHECK`, `ENUM`)

- **`CASCADE`** dla danych zależnych bez samodzielnej historii (`guest`, `employee`, `guest_phone`, `reservation_room`, `reservation_service`, `cleaning` przy usunięciu pokoju).
- **`RESTRICT`** dla danych chronionych historycznie i księgowo (np. nie można usunąć gościa z rezerwacjami, rezerwacji z fakturą/płatnością, typu pokoju przypisanego do pokoju).
- **`SET NULL`** dla relacji opcjonalnych (przełożony pracownika, recepcjonista rezerwacji, faktura przypisana do zaliczki).
- **`ENUM`** dla skończonych dziedzin statusów i metod płatności: `room.status`, `reservation.status`, `payment.method`, `cleaning.status`.
- **`CHECK`** dla poprawności zakresów finansowych, pojemności, liczby gości i dat (`date_to > date_from`).

---

## Zestawienie tabel wynikowych (14)

| Tabela SQL | Pochodzenie w modelu ER | Klucz główny | Klucze obce |
|---|---|---|---|
| `person` | Encja `Osoba` (nadtyp) | `person_id` | — |
| `guest` | Encja `Gość` (podtyp `Osoba`) | `person_id` | `person_id` → `person` |
| `guest_phone` | Atrybut wielowartościowy `telefon` | `(person_id, phone)` | `person_id` → `guest` |
| `job_position` | Encja `Stanowisko` | `position_id` | — |
| `employee` | Encja `Pracownik` (podtyp `Osoba`) + związek unarny | `person_id` | `person_id` → `person`, `position_id` → `job_position`, `supervisor_id` → `employee` |
| `room_type` | Encja `TypPokoju` | `room_type_id` | — |
| `room` | Encja `Pokój` | `room_id` | `room_type_id` → `room_type` |
| `reservation` | Encja `Rezerwacja` | `reservation_id` | `guest_id` → `guest`, `receptionist_id` → `employee` |
| `reservation_room` | Związek M:N `obejmuje` z atrybutami | `(reservation_id, room_id)` | `reservation_id` → `reservation`, `room_id` → `room` |
| `service` | Encja `Usługa` | `service_id` | — |
| `reservation_service` | Związek M:N `zamawia` z atrybutami | `(reservation_id, service_id, service_date)` | `reservation_id` → `reservation`, `service_id` → `service` |
| `invoice` | Encja `Faktura` (związek 1:0..1) | `invoice_id` | `reservation_id` → `reservation` (`UNIQUE`) |
| `payment` | Encja `Płatność` | `payment_id` | `reservation_id` → `reservation`, `invoice_id` → `invoice` |
| `cleaning` | Encja `Sprzątanie` | `cleaning_id` | `room_id` → `room`, `employee_id` → `employee` |
