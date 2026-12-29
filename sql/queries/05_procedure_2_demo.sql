-- =============================================================
-- 05_procedure_2_demo.sql  –  przykłady użycia sp_room_occupancy_report (issue #10)
--
-- Uruchamiać na bazie po załadowaniu 01_schema.sql, 02_data.sql i 03_procedures.sql:
--   docker compose exec -T db mariadb -uhotel_user -photel_pass --table hotel < sql/queries/05_procedure_2_demo.sql
--
-- Procedura ma charakter wyłącznie odczytowy – nie modyfikuje danych w tabelach.
-- =============================================================

SET NAMES utf8mb4;

-- =============================================================
-- Scenariusz 1: raport grudniowy (2026-12-01 – 2027-01-01, 31 dni)
-- Oczekiwany wynik: 16 wierszy (wszystkie pokoje) z wyliczonym
-- obłożeniem i przychodem w grudniu (pokoje 401, 102, 301, 204 mają
-- noce w grudniu; pokój 302 ma status 'Wyłączony z użytku').
-- =============================================================
CALL sp_room_occupancy_report('2026-12-01', '2027-01-01');

-- =============================================================
-- Scenariusz 2: raport kwartalny Q3 (2026-07-01 – 2026-10-01, 92 dni)
-- =============================================================
CALL sp_room_occupancy_report('2026-07-01', '2026-10-01');

-- =============================================================
-- Przypadki błędów (zakomentowane, aby nie przerywały skryptu wsadowego):
--
-- 1) Data końcowa <= początkowej:
--    CALL sp_room_occupancy_report('2026-12-10', '2026-12-01');
--    -> ERROR 1644 (45000): Data końcowa musi być późniejsza niż data początkowa.
--
-- 2) Wartość NULL:
--    CALL sp_room_occupancy_report(NULL, '2026-12-31');
--    -> ERROR 1644 (45000): Daty początkowa i końcowa nie mogą być puste (NULL).
--
-- 3) Zakres dłuższy niż 366 dni:
--    CALL sp_room_occupancy_report('2025-01-01', '2026-12-31');
--    -> ERROR 1644 (45000): Maksymalna długość raportowanego okresu wynosi 366 dni.
-- =============================================================
