-- =============================================================
-- 06_trigger_1_demo.sql  –  dowód działania wyzwalacza nr 1 (issue #11)
-- Wyzwalacz: trg_reservation_room_guard_bi (BEFORE INSERT ON reservation_room)
--
-- Testuje na świeżej bazie po 01_schema.sql, 02_data.sql, 03_procedures.sql i 04_triggers.sql.
-- Wiersz poprawny jest wstawiany w transakcji zakończonej ROLLBACK,
-- dzięki czemu baza wraca do stanu początkowego.
-- =============================================================

SET NAMES utf8mb4;

-- Stan PRZED testem: liczba przypisań dla rezerwacji nr 21 (pokój 204, 2026-12-30 – 2027-01-02)
SELECT rr.reservation_id, ro.room_number, rr.date_from, rr.date_to, rr.guest_count
FROM reservation_room rr
INNER JOIN room ro ON ro.room_id = rr.room_id
WHERE rr.reservation_id = 21;

-- Test pozytywny: dopisanie wolnego pokoju 105 (room_id=5, AVAILABLE, capacity=2)
-- w wolnym terminie 2027-01-10 – 2027-01-12 dla 2 gości
START TRANSACTION;
INSERT INTO reservation_room (reservation_id, room_id, date_from, date_to, price_per_night, guest_count)
VALUES (21, 5, '2027-01-10', '2027-01-12', 270.00, 2);

-- Stan PO poprawnym wstawieniu (powinny być 2 wiersze: pokoje 204 i 105)
SELECT rr.reservation_id, ro.room_number, rr.date_from, rr.date_to, rr.guest_count
FROM reservation_room rr
INNER JOIN room ro ON ro.room_id = rr.room_id
WHERE rr.reservation_id = 21
ORDER BY ro.room_number;
ROLLBACK;

-- Testy negatywne (zakomentowane, aby nie przerywały skryptu wsadowego):
--
-- 1) Pokój w remoncie (room_id=13, pokój 302, status=MAINTENANCE):
--    INSERT INTO reservation_room (reservation_id, room_id, date_from, date_to, price_per_night, guest_count)
--    VALUES (21, 13, '2027-02-01', '2027-02-03', 400.00, 2);
--    -> ERROR 1644 (45000): Nie można zarezerwować pokoju będącego w remoncie (MAINTENANCE).
--
-- 2) Przekroczona pojemność pokoju (room_id=1, pokój 101, Standard Single, capacity=1):
--    INSERT INTO reservation_room (reservation_id, room_id, date_from, date_to, price_per_night, guest_count)
--    VALUES (21, 1, '2027-02-01', '2027-02-03', 180.00, 3);
--    -> ERROR 1644 (45000): Liczba gości przekracza pojemność wybranego typu pokoju.
--
-- 3) Kolizja terminów (room_id=12, pokój 301 jest już zajęty przez rezerwację 20: 2026-12-28 – 2027-01-03):
--    INSERT INTO reservation_room (reservation_id, room_id, date_from, date_to, price_per_night, guest_count)
--    VALUES (21, 12, '2026-12-30', '2027-01-02', 480.00, 2);
--    -> ERROR 1644 (45000): Wybrany pokój ma już kolidującą rezerwację w tym terminie.
