-- =============================================================
-- 02_update_delete_sequences.sql  –  sekwencje modyfikujące i usuwające (min. 5)
--
-- Uruchamiać na świeżej bazie po 02_data.sql (plik jest niezależny od
-- 01_insert_sequences.sql). Sekwencje wykonują się w podanej kolejności
-- i zmieniają dane, więc do ponownego uruchomienia zresetuj bazę:
--   docker compose down -v && docker compose up -d
--
-- Każda sekwencja to jedna operacja biznesowa w transakcji. Tam, gdzie
-- operacja może się nie powieść (np. kolizja terminów), liczba zmienionych
-- wierszy jest sprawdzana przez ROW_COUNT().
--
-- Uruchomienie z terminala:
--   docker compose exec -T db mariadb -uhotel_user -photel_pass hotel < sql/queries/02_update_delete_sequences.sql
-- =============================================================

SET NAMES utf8mb4;

-- =============================================================
-- Sekwencja 1: potwierdzenie rezerwacji
-- Logika: nowa rezerwacja online (nr 21, bez recepcjonisty) zostaje
-- potwierdzona i przypisana do recepcjonisty. Zmiana dotyczy tylko
-- rezerwacji o statusie NEW, więc ponowne uruchomienie niczego nie psuje.
-- =============================================================
START TRANSACTION;

UPDATE reservation
SET status = 'CONFIRMED',
    receptionist_id = COALESCE(receptionist_id,
        (SELECT person_id FROM person WHERE email = 'filip.wieczorek@hotel.example'))
WHERE reservation_id = 21
  AND status = 'NEW';

SELECT ROW_COUNT() AS reservations_confirmed;

COMMIT;

SELECT r.reservation_id, r.status, CONCAT(p.first_name, ' ', p.last_name) AS receptionist
FROM reservation r
LEFT JOIN person p ON p.person_id = r.receptionist_id
WHERE r.reservation_id = 21;


-- =============================================================
-- Sekwencja 2: zameldowanie gościa
-- Logika: rezerwacja nr 20 przechodzi z CONFIRMED na CHECKED_IN, a wszystkie
-- jej pokoje, które są wolne, zmieniają status na OCCUPIED. Jeśli rezerwacja
-- nie miała statusu CONFIRMED, pokoje nie są ruszane (@checked_in = 0).
-- =============================================================
START TRANSACTION;

UPDATE reservation
SET status = 'CHECKED_IN'
WHERE reservation_id = 20
  AND status = 'CONFIRMED';

SET @checked_in = ROW_COUNT();

UPDATE room r
JOIN reservation_room rr ON rr.room_id = r.room_id
SET r.status = 'OCCUPIED'
WHERE rr.reservation_id = 20
  AND r.status = 'AVAILABLE'
  AND @checked_in = 1;

SELECT @checked_in AS reservations_checked_in, ROW_COUNT() AS rooms_occupied;

COMMIT;

SELECT r.reservation_id, r.status AS reservation_status, ro.room_number, ro.status AS room_status
FROM reservation r
JOIN reservation_room rr ON rr.reservation_id = r.reservation_id
JOIN room ro ON ro.room_id = rr.room_id
WHERE r.reservation_id = 20;


-- =============================================================
-- Sekwencja 3: wymeldowanie gościa
-- Logika: rezerwacja nr 19 (gość VIP) przechodzi z CHECKED_IN na COMPLETED,
-- pokoje przechodzą na CLEANING, a do tabeli cleaning trafia zadanie
-- sprzątania dla każdego pokoju. Sprzątanie dostaje aktywna pokojowa
-- z najmniejszą liczbą niezakończonych zadań (równomierne obciążenie).
-- =============================================================
START TRANSACTION;

UPDATE reservation
SET status = 'COMPLETED'
WHERE reservation_id = 19
  AND status = 'CHECKED_IN';

SET @checked_out = ROW_COUNT();

SET @cleaner_id = (
    SELECT e.person_id
    FROM employee e
    JOIN job_position jp ON jp.position_id = e.position_id
    LEFT JOIN cleaning c ON c.employee_id = e.person_id AND c.status <> 'DONE'
    WHERE jp.name = 'Pokojowa' AND e.is_active = TRUE
    GROUP BY e.person_id
    ORDER BY COUNT(c.cleaning_id), e.person_id
    LIMIT 1
);

UPDATE room r
JOIN reservation_room rr ON rr.room_id = r.room_id
SET r.status = 'CLEANING'
WHERE rr.reservation_id = 19
  AND @checked_out = 1;

INSERT INTO cleaning (room_id, employee_id, cleaning_date, status, notes)
SELECT rr.room_id, @cleaner_id, CURRENT_DATE, 'SCHEDULED', 'Sprzątanie po wymeldowaniu'
FROM reservation_room rr
WHERE rr.reservation_id = 19
  AND @checked_out = 1;

COMMIT;

SELECT r.reservation_id, r.status AS reservation_status, ro.room_number, ro.status AS room_status,
       c.cleaning_date, c.status AS cleaning_status,
       CONCAT(p.first_name, ' ', p.last_name) AS cleaner
FROM reservation r
JOIN reservation_room rr ON rr.reservation_id = r.reservation_id
JOIN room ro ON ro.room_id = rr.room_id
LEFT JOIN cleaning c ON c.room_id = ro.room_id AND c.cleaning_date = CURRENT_DATE AND c.status = 'SCHEDULED'
LEFT JOIN person p ON p.person_id = c.employee_id
WHERE r.reservation_id = 19;


-- =============================================================
-- Sekwencja 4: przedłużenie pobytu
-- Logika: gość z rezerwacji nr 18 chce zostać w pokoju 102 do 2026-12-19
-- (zamiast do 17.12). Termin zmienia się tylko wtedy, gdy żadna inna,
-- nieanulowana rezerwacja nie koliduje w nowym terminie.
-- ROW_COUNT = 1 -> przedłużono, 0 -> pokój zajęty.
-- =============================================================
START TRANSACTION;

UPDATE reservation_room rr
SET rr.date_to = '2026-12-19'
WHERE rr.reservation_id = 18
  AND rr.room_id = (SELECT room_id FROM room WHERE room_number = '102')
  AND NOT EXISTS (
        SELECT 1
        FROM reservation_room x
        JOIN reservation xr ON xr.reservation_id = x.reservation_id
        WHERE x.room_id = rr.room_id
          AND x.reservation_id <> rr.reservation_id
          AND xr.status <> 'CANCELLED'
          AND x.date_from < '2026-12-19'
          AND x.date_to   > rr.date_from
      );

SELECT ROW_COUNT() AS stays_extended;

COMMIT;

SELECT rr.reservation_id, ro.room_number, rr.date_from, rr.date_to,
       DATEDIFF(rr.date_to, rr.date_from) AS nights
FROM reservation_room rr
JOIN room ro ON ro.room_id = rr.room_id
WHERE rr.reservation_id = 18;


-- =============================================================
-- Sekwencja 5: anulowanie rezerwacji
-- Logika: rezerwacja nie jest usuwana (zostaje ślad do statystyk i faktur),
-- tylko dostaje status CANCELLED i adnotację. Anulować można wyłącznie
-- rezerwacje NEW lub CONFIRMED. Zamówione usługi na ten pobyt są usuwane,
-- bo nie zostaną zrealizowane; pokoje zwalniają się automatycznie,
-- ponieważ zapytania o dostępność pomijają anulowane rezerwacje.
-- =============================================================
START TRANSACTION;

UPDATE reservation
SET status = 'CANCELLED',
    notes = CONCAT(COALESCE(notes, ''), ' | anulowana na prośbę gościa')
WHERE reservation_id = 21
  AND status IN ('NEW', 'CONFIRMED');

SET @cancelled = ROW_COUNT();

DELETE FROM reservation_service
WHERE reservation_id = 21
  AND @cancelled = 1;

SELECT @cancelled AS reservations_cancelled, ROW_COUNT() AS services_removed;

COMMIT;

SELECT reservation_id, status, notes
FROM reservation
WHERE reservation_id = 21;


-- =============================================================
-- Sekwencja 6: usunięcie gościa bez rezerwacji (RODO / czyszczenie bazy)
-- Logika: usuwamy osobę (Sophie Dubois) tylko wtedy, gdy nie ma żadnej
-- rezerwacji. Dzięki ON DELETE CASCADE razem z osobą znikają jej wiersze
-- w guest i guest_phone. Gościa z rezerwacjami nie da się usunąć
-- (ON DELETE RESTRICT na reservation.guest_id) – patrz przykład poniżej.
-- =============================================================
START TRANSACTION;

SELECT COUNT(*) AS phones_before
FROM guest_phone gp
JOIN person p ON p.person_id = gp.person_id
WHERE p.email = 'sophie.dubois@example.com';

DELETE FROM person
WHERE email = 'sophie.dubois@example.com'
  AND NOT EXISTS (SELECT 1 FROM reservation r WHERE r.guest_id = person.person_id);

SELECT ROW_COUNT() AS persons_deleted;

COMMIT;

SELECT (SELECT COUNT(*) FROM person WHERE email = 'sophie.dubois@example.com') AS person_rows,
       (SELECT COUNT(*) FROM guest WHERE document_number = '19AB12345')      AS guest_rows,
       (SELECT COUNT(*) FROM guest_phone WHERE phone = '+33 6 12 34 56 78')   AS phone_rows;

-- Przykład operacji, która MUSI się nie udać (zakomentowana, bo przerwałaby skrypt):
--   DELETE FROM person WHERE email = 'jan.kowalski@example.com';
--   -> ERROR 1451 (23000): Cannot delete or update a parent row: a foreign key constraint fails
--      (reservation.fk_reservation_guest). Gość ma rezerwacje, więc baza chroni dane.


-- =============================================================
-- Sekwencja 7: rezygnacja z usługi
-- Logika: gość z rezerwacji nr 19 rezygnuje z masażu. Usuwamy pozycję
-- zamówienia po nazwie usługi (bez znajomości kluczy). Ceny w pozostałych
-- pozycjach pozostają bez zmian.
-- =============================================================
START TRANSACTION;

DELETE rs
FROM reservation_service rs
JOIN service s ON s.service_id = rs.service_id
WHERE rs.reservation_id = 19
  AND s.name = 'Masaż relaksacyjny';

SELECT ROW_COUNT() AS service_lines_removed;

COMMIT;

SELECT s.name AS service, rs.service_date, rs.quantity, rs.unit_price
FROM reservation_service rs
JOIN service s ON s.service_id = rs.service_id
WHERE rs.reservation_id = 19;


-- =============================================================
-- Sekwencja 8: odejście pracownika
-- Logika: szef kuchni (Leszek Górski) odchodzi z pracy. Jego podwładni
-- przechodzą pod jego przełożonego (zastępcę dyrektora), a on sam dostaje
-- is_active = FALSE (nie usuwamy go, bo zostają dane historyczne).
-- =============================================================
START TRANSACTION;

UPDATE employee sub
SET sub.supervisor_id = (
        SELECT boss.supervisor_id
        FROM employee boss
        JOIN person bp ON bp.person_id = boss.person_id
        WHERE bp.email = 'leszek.gorski@hotel.example')
WHERE sub.supervisor_id = (SELECT person_id FROM person WHERE email = 'leszek.gorski@hotel.example');

SELECT ROW_COUNT() AS subordinates_reassigned;

UPDATE employee
SET is_active = FALSE
WHERE person_id = (SELECT person_id FROM person WHERE email = 'leszek.gorski@hotel.example');

COMMIT;

SELECT CONCAT(p.first_name, ' ', p.last_name) AS employee, e.is_active,
       CONCAT(sp.first_name, ' ', sp.last_name) AS supervisor
FROM employee e
JOIN person p ON p.person_id = e.person_id
LEFT JOIN person sp ON sp.person_id = e.supervisor_id
WHERE p.email IN ('leszek.gorski@hotel.example', 'monika.rutkowska@hotel.example')
ORDER BY p.last_name;
