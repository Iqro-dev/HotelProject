-- =============================================================
-- 01_insert_sequences.sql  –  sekwencje dopisujące dane (min. 5)
--
-- Uruchamiać na bazie po 02_data.sql, w podanej kolejności.
-- Każda sekwencja to jedna operacja biznesowa wykonywana w transakcji:
-- albo zapisze się cała, albo wcale.
--
-- Uwaga: sekwencje zmieniają dane testowe (np. dodają nowego gościa).
-- Jeśli chcesz zachować oryginalny stan bazy do zapytań SELECT,
-- uruchom je wcześniej albo zresetuj bazę: docker compose down -v && docker compose up -d
--
-- Uruchomienie z terminala:
--   docker compose exec -T db mariadb -uhotel_user -photel_pass hotel < sql/queries/01_insert_sequences.sql
-- =============================================================

SET NAMES utf8mb4;

-- =============================================================
-- Sekwencja 1: rejestracja nowego gościa
-- Logika: gość jest specjalizacją osoby, więc dane trafiają do trzech
-- tabel: person (dane osobowe), guest (dane gościa) i guest_phone
-- (atrybut wielowartościowy: kilka numerów telefonu).
-- Klucz nowej osoby pobieramy przez LAST_INSERT_ID(), żeby użytkownik
-- aplikacji nie musiał nic wiedzieć o identyfikatorach.
-- =============================================================
START TRANSACTION;

INSERT INTO person (first_name, last_name, email, birth_date, postal_code, city, street)
VALUES ('Zofia', 'Mazur', 'zofia.mazur@example.com', '1990-04-18', '85-010', 'Bydgoszcz', 'ul. Gdańska 55');

SET @guest_id = LAST_INSERT_ID();

INSERT INTO guest (person_id, document_number, nationality)
VALUES (@guest_id, 'ABP445566', 'polska');

INSERT INTO guest_phone (person_id, phone)
VALUES (@guest_id, '+48 612 345 678'),
       (@guest_id, '+48 52 321 00 11');

COMMIT;

-- Sprawdzenie wyniku
SELECT p.person_id, p.first_name, p.last_name, g.document_number,
       GROUP_CONCAT(gp.phone SEPARATOR ', ') AS phones
FROM person p
JOIN guest g ON g.person_id = p.person_id
LEFT JOIN guest_phone gp ON gp.person_id = g.person_id
WHERE p.email = 'zofia.mazur@example.com'
GROUP BY p.person_id, p.first_name, p.last_name, g.document_number;


-- =============================================================
-- Sekwencja 2: zatrudnienie nowego pracownika
-- Logika: osoba + pracownik. Stanowisko i przełożonego wyszukujemy po
-- nazwie/e-mailu (bez zgadywania kluczy). Pensja jest wstawiana tylko
-- wtedy, gdy mieści się w widełkach stanowiska (job_position.min/max_salary);
-- w przeciwnym razie do employee nie trafi żaden wiersz.
-- =============================================================
START TRANSACTION;

INSERT INTO person (first_name, last_name, email, birth_date, postal_code, city, street)
VALUES ('Rafał', 'Kubiak', 'rafal.kubiak@hotel.example', '1999-09-09', '85-150', 'Bydgoszcz', 'ul. Sielska 12');

SET @employee_id = LAST_INSERT_ID();

INSERT INTO employee (person_id, position_id, supervisor_id, hire_date, salary)
SELECT @employee_id, jp.position_id, sup.person_id, '2026-12-16', 4500.00
FROM job_position jp
CROSS JOIN person sup
WHERE jp.name = 'Recepcjonista'
  AND sup.email = 'cezary.pawlak@hotel.example'
  AND 4500.00 BETWEEN jp.min_salary AND jp.max_salary;

-- Liczba dodanych pracowników: 1 = sukces, 0 = pensja poza widełkami (wtedy ROLLBACK)
SELECT ROW_COUNT() AS employees_added;

COMMIT;

-- Sprawdzenie wyniku
SELECT p.first_name, p.last_name, jp.name AS position, e.salary,
       CONCAT(sp.first_name, ' ', sp.last_name) AS supervisor
FROM employee e
JOIN person p ON p.person_id = e.person_id
JOIN job_position jp ON jp.position_id = e.position_id
LEFT JOIN person sp ON sp.person_id = e.supervisor_id
WHERE p.email = 'rafal.kubiak@hotel.example';


-- =============================================================
-- Sekwencja 3: utworzenie rezerwacji z pokojem
-- Logika: rezerwacja (nagłówek) + pozycja w reservation_room.
-- Cena za dobę jest kopiowana z typu pokoju w chwili rezerwacji
-- (zmiana cennika nie zmieni cen istniejących rezerwacji).
-- Pokój jest dopisywany tylko wtedy, gdy nie jest w remoncie i nie ma
-- kolidującej, nieanulowanej rezerwacji w tym terminie.
-- =============================================================
START TRANSACTION;

INSERT INTO reservation (guest_id, receptionist_id, status, notes)
SELECT g.person_id, e.person_id, 'CONFIRMED', 'Pobyt weekendowy'
FROM person g
CROSS JOIN person e
WHERE g.email = 'zofia.mazur@example.com'
  AND e.email = 'edyta.krol@hotel.example';

SET @reservation_id = LAST_INSERT_ID();

INSERT INTO reservation_room (reservation_id, room_id, date_from, date_to, price_per_night, guest_count)
SELECT @reservation_id, r.room_id, '2027-01-10', '2027-01-13', rt.price_per_night, 2
FROM room r
JOIN room_type rt ON rt.room_type_id = r.room_type_id
WHERE r.room_number = '105'
  AND r.status <> 'MAINTENANCE'
  AND NOT EXISTS (
        SELECT 1
        FROM reservation_room x
        JOIN reservation xr ON xr.reservation_id = x.reservation_id
        WHERE x.room_id = r.room_id
          AND xr.status <> 'CANCELLED'
          AND x.date_from < '2027-01-13'
          AND x.date_to   > '2027-01-10'
      );

-- Liczba dodanych pokoi: 1 = sukces, 0 = pokój niedostępny (wtedy ROLLBACK zamiast COMMIT)
SELECT ROW_COUNT() AS rooms_added;

COMMIT;

-- Sprawdzenie wyniku
SELECT r.reservation_id, p.last_name AS guest, ro.room_number,
       rr.date_from, rr.date_to, rr.price_per_night,
       DATEDIFF(rr.date_to, rr.date_from) * rr.price_per_night AS room_total
FROM reservation r
JOIN person p ON p.person_id = r.guest_id
JOIN reservation_room rr ON rr.reservation_id = r.reservation_id
JOIN room ro ON ro.room_id = rr.room_id
WHERE r.reservation_id = @reservation_id;


-- =============================================================
-- Sekwencja 4: dodanie usług dodatkowych do rezerwacji
-- Logika: usługi zamawiane w kilku pozycjach naraz. Cena jednostkowa jest
-- kopiowana z cennika usług. Jeśli ta sama usługa jest zamawiana ponownie
-- na ten sam dzień, zwiększamy ilość zamiast zgłaszać błąd klucza
-- (INSERT ... ON DUPLICATE KEY UPDATE).
-- Dotyczy rezerwacji nr 20 (John Smith, sylwester).
-- =============================================================
START TRANSACTION;

INSERT INTO reservation_service (reservation_id, service_id, service_date, quantity, unit_price)
SELECT 20, s.service_id, v.service_date, v.qty, s.price
FROM (
        SELECT 'Śniadanie' AS service_name, '2026-12-29' AS service_date, 2 AS qty
        UNION ALL SELECT 'Parking',             '2026-12-28', 6
        UNION ALL SELECT 'Transfer lotniskowy', '2026-12-28', 1
     ) v
JOIN service s ON s.name = v.service_name COLLATE utf8mb4_unicode_ci
ON DUPLICATE KEY UPDATE
    reservation_service.quantity = reservation_service.quantity + VALUES(quantity);

-- Gość dokupił jeszcze jedno śniadanie tego samego dnia: ilość rośnie z 2 do 3
INSERT INTO reservation_service (reservation_id, service_id, service_date, quantity, unit_price)
SELECT 20, s.service_id, '2026-12-29', 1, s.price
FROM service s
WHERE s.name = 'Śniadanie'
ON DUPLICATE KEY UPDATE
    reservation_service.quantity = reservation_service.quantity + VALUES(quantity);

COMMIT;

-- Sprawdzenie wyniku
SELECT s.name AS service, rs.service_date, rs.quantity, rs.unit_price,
       rs.quantity * rs.unit_price AS line_total
FROM reservation_service rs
JOIN service s ON s.service_id = rs.service_id
WHERE rs.reservation_id = 20
ORDER BY rs.service_date, s.name;


-- =============================================================
-- Sekwencja 5: wystawienie faktury i rozliczenie płatności
-- Logika (rezerwacja nr 18, pobyt w toku, wcześniej wpłacona zaliczka 300 zł):
--  1. wyliczamy kwotę netto (noclegi + usługi),
--  2. wystawiamy fakturę z kolejnym numerem,
--  3. podpinamy wcześniejsze zaliczki (płatności bez faktury) pod fakturę,
--  4. rejestrujemy płatność na brakującą kwotę brutto (jeśli jest do zapłaty).
-- =============================================================
START TRANSACTION;

SET @reservation_id = 18;

SET @net_amount =
      (SELECT COALESCE(SUM(DATEDIFF(date_to, date_from) * price_per_night), 0)
       FROM reservation_room WHERE reservation_id = @reservation_id)
    + (SELECT COALESCE(SUM(quantity * unit_price), 0)
       FROM reservation_service WHERE reservation_id = @reservation_id);

SET @invoice_seq = (SELECT COUNT(*) + 1 FROM invoice);

INSERT INTO invoice (reservation_id, invoice_number, issue_date, net_amount, vat_rate)
VALUES (@reservation_id, CONCAT('FV/2026/', LPAD(@invoice_seq, 3, '0')), '2026-12-17', @net_amount, 8.00);

SET @invoice_id = LAST_INSERT_ID();

UPDATE payment
SET invoice_id = @invoice_id
WHERE reservation_id = @reservation_id
  AND invoice_id IS NULL;

INSERT INTO payment (reservation_id, invoice_id, amount, method)
SELECT d.reservation_id, d.invoice_id, d.amount_due, 'CARD'
FROM (
        SELECT i.reservation_id, i.invoice_id,
               ROUND(i.net_amount * (1 + i.vat_rate / 100), 2)
               - COALESCE((SELECT SUM(p.amount) FROM payment p WHERE p.invoice_id = i.invoice_id), 0) AS amount_due
        FROM invoice i
        WHERE i.invoice_id = @invoice_id
     ) d
WHERE d.amount_due > 0;

COMMIT;

-- Sprawdzenie wyniku: brutto faktury powinno być równe sumie wpłat
SELECT i.invoice_number, i.net_amount,
       ROUND(i.net_amount * (1 + i.vat_rate / 100), 2) AS gross_amount,
       (SELECT SUM(p.amount) FROM payment p WHERE p.invoice_id = i.invoice_id) AS paid_amount,
       (SELECT COUNT(*) FROM payment p WHERE p.invoice_id = i.invoice_id) AS payments_count
FROM invoice i
WHERE i.invoice_id = @invoice_id;
