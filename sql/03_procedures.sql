-- =============================================================
-- 03_procedures.sql  –  procedury składowane (MariaDB)
-- Wykonywane automatycznie przy pierwszym starcie kontenera
-- (po 01_schema.sql i 02_data.sql).
--
-- Zawartość:
--   1. sp_issue_invoice  (issue #9)  – wystawienie faktury z rabatem VIP
--                                      i podpięciem zaliczek
-- =============================================================

SET NAMES utf8mb4;

DELIMITER //

-- =============================================================
-- Procedura 1: sp_issue_invoice
-- Cel biznesowy: wystawia fakturę VAT dla wskazanej rezerwacji na
-- podstawie wszystkich zarezerwowanych pokoi oraz zamówionych usług.
-- Dla gości VIP nalicza 10% rabatu na noclegi. Automatycznie podpina
-- wcześniejsze zaliczki (płatności bez przypisanego invoice_id) oraz
-- zwraca szczegółowe zestawienie pozycji na fakturze.
--
-- Wymagane konstrukcje (issue #9):
--   * kursor i pętla po wyniku zapytania (CURSOR + LOOP + LEAVE)
--   * instrukcja warunkowa IF / ELSEIF / ELSE
--   * obsługa wyjątków (EXIT HANDLER FOR SQLEXCEPTION, CONTINUE HANDLER FOR NOT FOUND)
--   * własne wyjątki (SIGNAL SQLSTATE '45000')
--   * zwracanie wielu wierszy i kolumn (SELECT z tabeli tymczasowej)
-- =============================================================
DROP PROCEDURE IF EXISTS sp_issue_invoice //

CREATE PROCEDURE sp_issue_invoice(
    IN p_reservation_id INT UNSIGNED,
    IN p_issue_date     DATE,
    IN p_vat_rate       DECIMAL(5,2)
)
BEGIN
    DECLARE v_status        VARCHAR(20)   DEFAULT NULL;
    DECLARE v_is_vip        BOOLEAN       DEFAULT FALSE;
    DECLARE v_existing_inv  INT UNSIGNED  DEFAULT 0;
    DECLARE v_room_count    INT UNSIGNED  DEFAULT 0;
    DECLARE v_issue_date    DATE;
    DECLARE v_next_seq      INT UNSIGNED  DEFAULT 1;
    DECLARE v_inv_number    VARCHAR(30);
    DECLARE v_invoice_id    INT UNSIGNED;
    DECLARE v_total_net     DECIMAL(10,2) DEFAULT 0.00;
    DECLARE v_total_gross   DECIMAL(10,2) DEFAULT 0.00;
    DECLARE v_paid_linked   DECIMAL(10,2) DEFAULT 0.00;

    -- Zmienne dla kursora
    DECLARE v_done          TINYINT       DEFAULT 0;
    DECLARE v_item_type     VARCHAR(10);
    DECLARE v_description   VARCHAR(200);
    DECLARE v_qty           INT UNSIGNED;
    DECLARE v_unit_price    DECIMAL(8,2);
    DECLARE v_line_raw      DECIMAL(10,2);
    DECLARE v_discount      DECIMAL(10,2);
    DECLARE v_line_net      DECIMAL(10,2);

    -- Kursor łączący pozycje noclegowe oraz zamówione usługi dodatkowe
    DECLARE cur_items CURSOR FOR
        SELECT 'ROOM' AS item_type,
               CONCAT('Pokój ', ro.room_number, ' (', rt.name, ') ',
                      DATE_FORMAT(rr.date_from, '%Y-%m-%d'), ' – ',
                      DATE_FORMAT(rr.date_to, '%Y-%m-%d')) AS description,
               DATEDIFF(rr.date_to, rr.date_from) AS qty,
               rr.price_per_night AS unit_price
        FROM reservation_room rr
        INNER JOIN room ro ON ro.room_id = rr.room_id
        INNER JOIN room_type rt ON rt.room_type_id = ro.room_type_id
        WHERE rr.reservation_id = p_reservation_id

        UNION ALL

        SELECT 'SERVICE' AS item_type,
               CONCAT(s.name, ' (', DATE_FORMAT(rs.service_date, '%Y-%m-%d'), ')') AS description,
               rs.quantity AS qty,
               rs.unit_price AS unit_price
        FROM reservation_service rs
        INNER JOIN service s ON s.service_id = rs.service_id
        WHERE rs.reservation_id = p_reservation_id;

    -- Obsługa zakończenia kursora / braku wierszy
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    -- Obsługa błędów SQL: wycofanie transakcji i przekazanie wyjątku wyżej
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    -- 1. Walidacja parametrów wejściowych
    SET v_issue_date = COALESCE(p_issue_date, CURRENT_DATE);

    IF p_vat_rate IS NULL OR p_vat_rate < 0 OR p_vat_rate > 100 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Nieprawidłowa stawka VAT (dozwolony zakres: 0–100).';
    END IF;

    -- 2. Sprawdzenie rezerwacji i flagi VIP gościa
    SET v_done = 0;
    SELECT r.status, g.is_vip
    INTO v_status, v_is_vip
    FROM reservation r
    INNER JOIN guest g ON g.person_id = r.guest_id
    WHERE r.reservation_id = p_reservation_id;

    IF v_done = 1 OR v_status IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Rezerwacja o podanym identyfikatorze nie istnieje.';
    END IF;

    IF v_status = 'CANCELLED' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Nie można wystawić faktury dla anulowanej rezerwacji.';
    END IF;

    SELECT COUNT(*) INTO v_existing_inv
    FROM invoice
    WHERE reservation_id = p_reservation_id;

    IF v_existing_inv > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Faktura dla tej rezerwacji została już wystawiona.';
    END IF;

    SELECT COUNT(*) INTO v_room_count
    FROM reservation_room
    WHERE reservation_id = p_reservation_id;

    IF v_room_count = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Rezerwacja nie ma przypisanego żadnego pokoju.';
    END IF;

    -- 3. Tabela tymczasowa na pozycje faktury (tworzona przed START TRANSACTION)
    DROP TEMPORARY TABLE IF EXISTS tmp_invoice_lines;
    CREATE TEMPORARY TABLE tmp_invoice_lines (
        line_no        INT UNSIGNED  NOT NULL AUTO_INCREMENT PRIMARY KEY,
        item_type      VARCHAR(10)   NOT NULL,
        description    VARCHAR(200)  NOT NULL,
        quantity       INT UNSIGNED  NOT NULL,
        unit_price     DECIMAL(8,2)  NOT NULL,
        discount_net   DECIMAL(10,2) NOT NULL,
        line_net       DECIMAL(10,2) NOT NULL
    );

    -- 4. Transakcja: przejście kursorem, zapis faktury, podpięcie zaliczek
    START TRANSACTION;

    SET v_done = 0;
    OPEN cur_items;

    items_loop: LOOP
        FETCH cur_items INTO v_item_type, v_description, v_qty, v_unit_price;
        IF v_done = 1 THEN
            LEAVE items_loop;
        END IF;

        SET v_line_raw = ROUND(v_qty * v_unit_price, 2);

        -- Rabat lojalnościowy 10% na noclegi dla gości VIP
        IF v_item_type = 'ROOM' AND v_is_vip = TRUE THEN
            SET v_discount = ROUND(v_line_raw * 0.10, 2);
        ELSE
            SET v_discount = 0.00;
        END IF;

        SET v_line_net = v_line_raw - v_discount;
        SET v_total_net = v_total_net + v_line_net;

        INSERT INTO tmp_invoice_lines (item_type, description, quantity, unit_price, discount_net, line_net)
        VALUES (v_item_type, v_description, v_qty, v_unit_price, v_discount, v_line_net);
    END LOOP;

    CLOSE cur_items;

    -- Wygenerowanie kolejnego numeru faktury dla roku wystawienia
    SELECT COALESCE(MAX(CAST(SUBSTRING_INDEX(invoice_number, '/', -1) AS UNSIGNED)), 0) + 1
    INTO v_next_seq
    FROM invoice
    WHERE invoice_number LIKE CONCAT('FV/', YEAR(v_issue_date), '/%');

    SET v_inv_number = CONCAT('FV/', YEAR(v_issue_date), '/', LPAD(v_next_seq, 3, '0'));

    INSERT INTO invoice (reservation_id, invoice_number, issue_date, net_amount, vat_rate)
    VALUES (p_reservation_id, v_inv_number, v_issue_date, v_total_net, p_vat_rate);

    SET v_invoice_id = LAST_INSERT_ID();

    -- Podpięcie wcześniejszych zaliczek (bez przypisanego invoice_id)
    UPDATE payment
    SET invoice_id = v_invoice_id
    WHERE reservation_id = p_reservation_id
      AND invoice_id IS NULL;

    SELECT COALESCE(SUM(amount), 0.00) INTO v_paid_linked
    FROM payment
    WHERE invoice_id = v_invoice_id;

    SET v_total_gross = ROUND(v_total_net * (1 + p_vat_rate / 100), 2);

    COMMIT;

    -- 5. Zwrócenie wielu wierszy i kolumn: pozycje + podsumowanie faktury
    SELECT v_inv_number AS invoice_number,
           v_issue_date AS issue_date,
           v_is_vip AS is_vip_guest,
           l.line_no,
           l.item_type,
           l.description,
           l.quantity,
           l.unit_price,
           l.discount_net,
           l.line_net,
           v_total_net AS invoice_net_total,
           p_vat_rate AS vat_rate,
           v_total_gross AS invoice_gross_total,
           v_paid_linked AS linked_payments,
           v_total_gross - v_paid_linked AS remaining_to_pay
    FROM tmp_invoice_lines l
    ORDER BY l.line_no;

    DROP TEMPORARY TABLE IF EXISTS tmp_invoice_lines;
END //

DELIMITER ;
