-- =============================================================
-- 07_trigger_2_demo.sql  –  dowód działania wyzwalacza nr 2 (issue #12)
-- Wyzwalacz: trg_cleaning_done_room_au (AFTER UPDATE ON cleaning)
--
-- Demonstracja w transakcji zakończonej ROLLBACK, aby baza wróciła
-- do stanu początkowego po sprawdzeniu stanu PRZED i PO.
--
-- Uruchomienie z terminala:
--   docker compose exec -T db mariadb -uhotel_user -photel_pass --table hotel < sql/queries/07_trigger_2_demo.sql
-- =============================================================

SET NAMES utf8mb4;

-- =============================================================
-- Scenariusz 1 (pokój 206, room_id=11, status CLEANING):
-- 1. Dodajemy dwa zadania sprzątania dla pokoju 206.
-- 2. Kończymy pierwsze zadanie -> pokój NADAL ma status CLEANING (zostało 1 zadanie).
-- 3. Kończymy drugie zadanie   -> wyzwalacz automatycznie zmienia status na AVAILABLE.
-- =============================================================
START TRANSACTION;

INSERT INTO cleaning (room_id, employee_id, cleaning_date, status, notes)
VALUES (11, 24, CURRENT_DATE, 'IN_PROGRESS', 'Sprzątanie główne (demo)'),
       (11, 25, CURRENT_DATE, 'SCHEDULED',   'Kontrola łazienki (demo)');

SET @task_1 = LAST_INSERT_ID();
SET @task_2 = @task_1 + 1;

-- Stan PRZED zakończeniem zadań
SELECT 'BEFORE' AS stage, room_id, room_number, status
FROM room WHERE room_id = 11;

-- Zakończenie pierwszego zadania (drugie wciąż otwarte -> status nadal CLEANING)
UPDATE cleaning SET status = 'DONE' WHERE cleaning_id = @task_1;

SELECT 'AFTER_FIRST_TASK' AS stage, room_id, room_number, status
FROM room WHERE room_id = 11;

-- Zakończenie drugiego zadania (brak otwartych zadań -> status zmienia się na AVAILABLE)
UPDATE cleaning SET status = 'DONE' WHERE cleaning_id = @task_2;

SELECT 'AFTER_SECOND_TASK' AS stage, room_id, room_number, status
FROM room WHERE room_id = 11;

ROLLBACK;

-- =============================================================
-- Scenariusz 2 (ochrona innych statusów – pokój 102, room_id=2, status OCCUPIED):
-- Zakończenie bieżącego sprzątania w trakcie pobytu (cleaning_id=15)
-- nie zmienia statusu pokoju z OCCUPIED na AVAILABLE.
-- =============================================================
START TRANSACTION;

SELECT 'BEFORE_OCCUPIED' AS stage, room_id, room_number, status
FROM room WHERE room_id = 2;

UPDATE cleaning SET status = 'DONE' WHERE cleaning_id = 15;

SELECT 'AFTER_OCCUPIED' AS stage, room_id, room_number, status
FROM room WHERE room_id = 2;

ROLLBACK;
