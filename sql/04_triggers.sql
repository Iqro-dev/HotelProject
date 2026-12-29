-- =============================================================
-- 04_triggers.sql  –  wyzwalacze (MariaDB)
-- Wykonywane automatycznie przy pierwszym starcie kontenera
-- (po 01_schema.sql, 02_data.sql i 03_procedures.sql).
--
-- Zawartość:
--   1. trg_reservation_room_guard_bi (issue #11) – blokuje rezerwację pokoju
--                                                  w remoncie, kolizję terminów
--                                                  oraz przekroczenie pojemności
--   2. trg_cleaning_done_room_au     (issue #12) – po zakończeniu ostatniego
--                                                  sprzątania automatycznie
--                                                  zmienia status pokoju na AVAILABLE
-- =============================================================

SET NAMES utf8mb4;

DELIMITER //

-- =============================================================
-- Wyzwalacz 1: trg_reservation_room_guard_bi
-- Tabela i moment: BEFORE INSERT ON reservation_room
-- Scenariusz biznesowy: chroni integralność grafiku rezerwacji przy
-- dopisywaniu pokoju do rezerwacji. Niezależnie od tego, czy zapis
-- pochodzi z aplikacji klienckiej, skryptu SQL czy panelu Adminer:
--   1. blokuje przypisanie pokoju wyłączonego do remontu (MAINTENANCE),
--   2. sprawdza, czy liczba gości nie przekracza pojemności typu pokoju,
--   3. blokuje nakładanie się terminów z inną, nieanulowaną rezerwacją.
--
-- Konstrukcje (issue #11):
--   * instrukcja warunkowa IF
--   * własny wyjątek (SIGNAL SQLSTATE '45000')
-- =============================================================
DROP TRIGGER IF EXISTS trg_reservation_room_guard_bi //

CREATE TRIGGER trg_reservation_room_guard_bi
BEFORE INSERT ON reservation_room
FOR EACH ROW
BEGIN
    DECLARE v_room_status   VARCHAR(20);
    DECLARE v_capacity      TINYINT UNSIGNED;
    DECLARE v_conflict_cnt  INT UNSIGNED DEFAULT 0;

    SELECT ro.status, rt.capacity
    INTO v_room_status, v_capacity
    FROM room ro
    INNER JOIN room_type rt ON rt.room_type_id = ro.room_type_id
    WHERE ro.room_id = NEW.room_id;

    -- 1. Blokada pokoju wyłączonego z użytku (remont)
    IF v_room_status = 'MAINTENANCE' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Nie można zarezerwować pokoju będącego w remoncie (MAINTENANCE).';
    END IF;

    -- 2. Walidacja maksymalnej liczby gości dla danego typu pokoju
    IF NEW.guest_count > v_capacity THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Liczba gości przekracza pojemność wybranego typu pokoju.';
    END IF;

    -- 3. Blokada kolizji terminów z istniejącą nieanulowaną rezerwacją
    SELECT COUNT(*)
    INTO v_conflict_cnt
    FROM reservation_room rr
    INNER JOIN reservation r ON r.reservation_id = rr.reservation_id
    WHERE rr.room_id = NEW.room_id
      AND r.status <> 'CANCELLED'
      AND rr.date_from < NEW.date_to
      AND rr.date_to   > NEW.date_from;

    IF v_conflict_cnt > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Wybrany pokój ma już kolidującą rezerwację w tym terminie.';
    END IF;
END //

-- =============================================================
-- Wyzwalacz 2: trg_cleaning_done_room_au
-- Tabela i moment: AFTER UPDATE ON cleaning
-- Scenariusz biznesowy: gdy pokojowa oznacza zadanie sprzątania jako
-- zakończone (DONE), wyzwalacz sprawdza, czy dla tego pokoju nie
-- pozostały inne niezakończone zadania sprzątania. Jeśli nie, a pokój
-- ma aktualnie status CLEANING, automatycznie udostępnia go recepcji
-- (zmiana statusu na AVAILABLE).
-- Pokoje o statusie OCCUPIED lub MAINTENANCE nie są zmieniane.
--
-- Konstrukcje (issue #12):
--   * instrukcja warunkowa IF
--   * automatyczna synchronizacja stanu między tabelami (cleaning -> room)
-- =============================================================
DROP TRIGGER IF EXISTS trg_cleaning_done_room_au //

CREATE TRIGGER trg_cleaning_done_room_au
AFTER UPDATE ON cleaning
FOR EACH ROW
BEGIN
    DECLARE v_pending_tasks INT UNSIGNED DEFAULT 0;

    IF NEW.status = 'DONE' AND OLD.status <> 'DONE' THEN
        SELECT COUNT(*)
        INTO v_pending_tasks
        FROM cleaning
        WHERE room_id = NEW.room_id
          AND status <> 'DONE';

        IF v_pending_tasks = 0 THEN
            UPDATE room
            SET status = 'AVAILABLE'
            WHERE room_id = NEW.room_id
              AND status = 'CLEANING';
        END IF;
    END IF;
END //

DELIMITER ;
