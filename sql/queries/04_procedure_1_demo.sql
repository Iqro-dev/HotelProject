-- =============================================================
-- 04_procedure_1_demo.sql  –  przykłady użycia sp_issue_invoice (issue #9)
--
-- Uruchamiać na świeżej bazie po 01_schema.sql, 02_data.sql i 03_procedures.sql:
--   docker compose exec -T db mariadb -uhotel_user -photel_pass --table hotel < sql/queries/04_procedure_1_demo.sql
--
-- Uwaga: wywołanie nr 1 i nr 2 zapisują faktury w tabeli invoice oraz
-- aktualizują payment.invoice_id dla podpiętych zaliczek.
-- =============================================================

SET NAMES utf8mb4;

-- =============================================================
-- Scenariusz 1: wystawienie faktury dla gościa standardowego (rezerwacja nr 18)
-- Rezerwacja 18: Tomasz Zieliński (nie-VIP), pokój 102 (4 noce x 180 = 720.00),
-- usługi: Śniadanie (1 x 55.00), Parking (4 x 40.00). Zaliczka #20: 300.00.
-- Oczekiwany wynik: FV/2026/017, netto 935.00, brutto 1009.80, zaliczka 300.00,
-- do zapłaty 709.80, brak rabatu VIP.
-- =============================================================
CALL sp_issue_invoice(18, '2026-12-17', 8.00);

-- =============================================================
-- Scenariusz 2: wystawienie faktury dla gościa VIP (rezerwacja nr 19)
-- Rezerwacja 19: Hans Müller (VIP -> 10% rabatu na nocleg),
-- pokój 401 (6 nocy x 620 = 3720.00, rabat 372.00 -> 3348.00),
-- usługi: Masaż relaksacyjny (2 x 220.00), Kolacja (2 x 90.00) -> 620.00.
-- Zaliczka #19: 1000.00.
-- Oczekiwany wynik: FV/2026/018, netto 3968.00, brutto 4285.44, do zapłaty 3285.44.
-- =============================================================
CALL sp_issue_invoice(19, '2026-12-18', 8.00);

-- =============================================================
-- Przypadki błędów (zakomentowane, aby nie przerywały skryptu wsadowego):
--
-- 1) Faktura już istnieje:
--    CALL sp_issue_invoice(1, '2026-12-18', 8.00);
--    -> ERROR 1644 (45000): Faktura dla tej rezerwacji została już wystawiona.
--
-- 2) Rezerwacja anulowana:
--    CALL sp_issue_invoice(17, '2026-12-18', 8.00);
--    -> ERROR 1644 (45000): Nie można wystawić faktury dla anulowanej rezerwacji.
--
-- 3) Rezerwacja nie istnieje:
--    CALL sp_issue_invoice(9999, '2026-12-18', 8.00);
--    -> ERROR 1644 (45000): Rezerwacja o podanym identyfikatorze nie istnieje.
--
-- 4) Nieprawidłowa stawka VAT:
--    CALL sp_issue_invoice(20, '2026-12-18', 150.00);
--    -> ERROR 1644 (45000): Nieprawidłowa stawka VAT (dozwolony zakres: 0–100).
-- =============================================================
