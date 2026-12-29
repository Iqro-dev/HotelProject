-- =============================================================
-- 03_select_queries.sql  –  zapytania pobierające dane (min. 10)
--
-- Uruchamiać na bazie po załadowaniu 01_schema.sql i 02_data.sql.
-- Plik ma charakter wyłącznie odczytowy (SELECT) – nie modyfikuje danych.
--
-- Pokrycie wymaganych konstrukcji ze specyfikacji (issue #8):
--   * złączenia wewnętrzne (INNER JOIN):        zap. 1, 2, 3, 4, 5, 6, 8, 9, 10, 11, 12
--   * złączenia zewnętrzne (LEFT / RIGHT JOIN): zap. 1, 2, 3, 4, 5
--   * GROUP BY:                                 zap. 1, 3, 5, 6
--   * ORDER BY:                                 zap. 1–12
--   * HAVING:                                   zap. 3, 5
--   * podzapytanie nieskorelowane:              zap. 6, 8, 9
--   * podzapytanie skorelowane:                 zap. 7, 10, 11, 12
--   * IN:                                       zap. 6, 12
--   * ANY:                                      zap. 9
--   * ALL:                                      zap. 8
--   * EXISTS (oraz NOT EXISTS):                 zap. 7, 11, 12
--   * LIKE:                                     zap. 4, 9
--
-- Uruchomienie z terminala:
--   docker compose exec -T db mariadb -uhotel_user -photel_pass hotel < sql/queries/03_select_queries.sql
-- =============================================================

SET NAMES utf8mb4;

-- =============================================================
-- Zapytanie 1: Liczba rezerwacji i dane kontaktowe wszystkich gości
-- Logika biznesowa: zestawienie wszystkich zarejestrowanych gości
-- (także tych bez żadnej rezerwacji) wraz z liczbą rezerwacji
-- oraz listą numerów telefonów. Przydatne w CRM i programie lojalnościowym.
-- Konstrukcje: INNER JOIN, LEFT JOIN, GROUP BY, ORDER BY, COUNT(DISTINCT), GROUP_CONCAT
-- =============================================================
SELECT p.person_id,
       CONCAT(p.first_name, ' ', p.last_name) AS guest_name,
       p.email,
       g.is_vip,
       COUNT(DISTINCT r.reservation_id) AS reservation_count,
       GROUP_CONCAT(DISTINCT gp.phone ORDER BY gp.phone SEPARATOR ', ') AS phones
FROM guest g
INNER JOIN person p ON p.person_id = g.person_id
LEFT JOIN reservation r ON r.guest_id = g.person_id
LEFT JOIN guest_phone gp ON gp.person_id = g.person_id
GROUP BY p.person_id, p.first_name, p.last_name, p.email, g.is_vip
ORDER BY reservation_count DESC, p.last_name, p.first_name;
-- Przykładowy wynik (16 wierszy): goście z 2 rezerwacjami (np. Jan Kowalski, 2 telefony),
-- 1 rezerwacją oraz 0 rezerwacji (Sophie Dubois, Paweł Jankowski, Ewa Kozłowska).


-- =============================================================
-- Zapytanie 2: Pokoje, które nigdy nie zostały zarezerwowane
-- Logika biznesowa: wykrywa pokoje bez historii w reservation_room,
-- co pozwala ocenić niewykorzystane zasoby hotelu (np. pokój dla osób
-- z niepełnosprawnościami lub pokój w remoncie).
-- Konstrukcje: INNER JOIN, LEFT JOIN ... IS NULL, ORDER BY
-- =============================================================
SELECT ro.room_id,
       ro.room_number,
       ro.floor_number,
       rt.name AS room_type,
       rt.price_per_night,
       ro.status
FROM room ro
INNER JOIN room_type rt ON rt.room_type_id = ro.room_type_id
LEFT JOIN reservation_room rr ON rr.room_id = ro.room_id
WHERE rr.reservation_id IS NULL
ORDER BY ro.floor_number, ro.room_number;
-- Przykładowy wynik (4 wiersze): pokoje 105 (AVAILABLE), 206 (CLEANING),
-- 302 (MAINTENANCE), 402 (AVAILABLE).


-- =============================================================
-- Zapytanie 3: Usługi dodatkowe, które nigdy nie zostały zamówione
-- Logika biznesowa: analiza oferty usług dodatkowych – identyfikacja
-- pozycji bez żadnego zamówienia, aby zdecydować o promocji lub wycofaniu.
-- Konstrukcje: RIGHT JOIN (złączenie zewnętrzne), WHERE ... IS NULL, ORDER BY
-- =============================================================
SELECT s.service_id,
       s.name AS service_name,
       s.price,
       s.description
FROM reservation_service rs
RIGHT JOIN service s ON s.service_id = rs.service_id
WHERE rs.reservation_id IS NULL
ORDER BY s.price DESC, s.name;
-- Przykładowy wynik (4 wiersze): Obiad (75.00), Sauna (60.00),
-- Wynajem roweru (50.00), Basen (30.00).


-- =============================================================
-- Zapytanie 4: Pracownicy działu recepcji i ich przełożeni (związek unarny)
-- Logika biznesowa: lista pracowników na stanowiskach zawierających
-- w nazwie frazę "recepcj" wraz z danymi bezpośredniego przełożonego.
-- Konstrukcje: INNER JOIN, LEFT JOIN (self-join na employee), LIKE, ORDER BY
-- =============================================================
SELECT CONCAT(p.first_name, ' ', p.last_name) AS employee_name,
       jp.name AS position_name,
       e.salary,
       e.is_active,
       COALESCE(CONCAT(sp.first_name, ' ', sp.last_name), 'Brak przełożonego') AS supervisor_name
FROM employee e
INNER JOIN person p ON p.person_id = e.person_id
INNER JOIN job_position jp ON jp.position_id = e.position_id
LEFT JOIN employee sup ON sup.person_id = e.supervisor_id
LEFT JOIN person sp ON sp.person_id = sup.person_id
WHERE jp.name LIKE '%recepcj%'
ORDER BY e.salary DESC, p.last_name;
-- Przykładowy wynik (4 wiersze): Cezary Pawlak (przeł. Barbara Kaczmarek),
-- Dorota Michalska, Edyta Król, Filip Wieczorek (przeł. Cezary Pawlak).


-- =============================================================
-- Zapytanie 5: Nieopłacone lub częściowo opłacone faktury
-- Logika biznesowa: raport kontrolny dla działu księgowości – zwraca
-- faktury, dla których suma płatności do danej rezerwacji (łącznie z
-- zaliczkami bez podpiętego invoice_id) jest mniejsza od kwoty brutto
-- faktury oraz wylicza kwotę pozostałą do zapłaty.
-- Konstrukcje: INNER JOIN, LEFT JOIN, GROUP BY, HAVING, ORDER BY
-- =============================================================
SELECT i.invoice_number,
       i.issue_date,
       CONCAT(p.first_name, ' ', p.last_name) AS guest_name,
       i.net_amount,
       ROUND(i.net_amount * (1 + i.vat_rate / 100), 2) AS gross_amount,
       COALESCE(SUM(pay.amount), 0.00) AS paid_amount,
       ROUND(i.net_amount * (1 + i.vat_rate / 100), 2) - COALESCE(SUM(pay.amount), 0.00) AS amount_due
FROM invoice i
INNER JOIN reservation r ON r.reservation_id = i.reservation_id
INNER JOIN person p ON p.person_id = r.guest_id
LEFT JOIN payment pay ON pay.reservation_id = i.reservation_id
GROUP BY i.invoice_id, i.invoice_number, i.issue_date, p.first_name, p.last_name, i.net_amount, i.vat_rate
HAVING ROUND(i.net_amount * (1 + i.vat_rate / 100), 2) - COALESCE(SUM(pay.amount), 0.00) > 0
ORDER BY i.issue_date, amount_due DESC;
-- Przykładowy wynik (2 wiersze): FV/2026/014 (brutto 1566.00, zapł. 1000.00, do zapłaty 566.00),
-- FV/2026/016 (brutto 1231.20, zapł. 0.00, do zapłaty 1231.20).


-- =============================================================
-- Zapytanie 6: Przychód ze zrealizowanych noclegów wg typu pokoju
-- Logika biznesowa: podsumowanie sprzedaży noclegów (z wyłączeniem
-- rezerwacji anulowanych) pogrupowane wg typu pokoju. Pokazuje wyłącznie
-- typy, które wygenerowały powyżej 2000 zł przychodu.
-- Konstrukcje: INNER JOIN, GROUP BY, HAVING, ORDER BY, podzapytanie z IN (niezależne)
-- =============================================================
SELECT rt.name AS room_type,
       COUNT(*) AS bookings_count,
       SUM(DATEDIFF(rr.date_to, rr.date_from)) AS total_nights,
       SUM(DATEDIFF(rr.date_to, rr.date_from) * rr.price_per_night) AS room_revenue
FROM reservation_room rr
INNER JOIN room ro ON ro.room_id = rr.room_id
INNER JOIN room_type rt ON rt.room_type_id = ro.room_type_id
WHERE rr.reservation_id IN (
    SELECT r.reservation_id
    FROM reservation r
    WHERE r.status <> 'CANCELLED'
)
GROUP BY rt.room_type_id, rt.name
HAVING room_revenue > 2000.00
ORDER BY room_revenue DESC;
-- Przykładowy wynik (6 wierszy): Suite (8830.00), Deluxe Double (6960.00),
-- Superior Double (5190.00), Junior Suite (4900.00), Standard Twin (2080.00), Standard Double (2060.00).


-- =============================================================
-- Zapytanie 7: Goście bez żadnej rezerwacji (segment do kampanii marketingowej)
-- Logika biznesowa: znajduje gości zarejestrowanych w systemie, którzy
-- nie złożyli jeszcze ani jednej rezerwacji (np. wysyłka kodu rabatowego).
-- Konstrukcje: INNER JOIN, podzapytanie skorelowane, NOT EXISTS, ORDER BY
-- =============================================================
SELECT g.person_id,
       CONCAT(p.first_name, ' ', p.last_name) AS guest_name,
       p.email,
       p.city,
       g.nationality,
       g.registration_date
FROM guest g
INNER JOIN person p ON p.person_id = g.person_id
WHERE NOT EXISTS (
    SELECT 1
    FROM reservation r
    WHERE r.guest_id = g.person_id
)
ORDER BY g.registration_date DESC, p.last_name;
-- Przykładowy wynik (3 wiersze): Sophie Dubois (2026-11-12),
-- Paweł Jankowski (2026-10-05), Ewa Kozłowska (2026-09-10).


-- =============================================================
-- Zapytanie 8: Pracownicy zarabiający więcej niż wszystkie pokojowe
-- Logika biznesowa: porównanie płacowe – zwraca aktywnych pracowników,
-- których wynagrodzenie przewyższa pensję każdej osoby na stanowisku
-- 'Pokojowa'.
-- Konstrukcje: INNER JOIN, podzapytanie nieskorelowane, ALL, ORDER BY
-- =============================================================
SELECT CONCAT(p.first_name, ' ', p.last_name) AS employee_name,
       jp.name AS position_name,
       e.salary
FROM employee e
INNER JOIN person p ON p.person_id = e.person_id
INNER JOIN job_position jp ON jp.position_id = e.position_id
WHERE e.is_active = TRUE
  AND e.salary > ALL (
      SELECT e2.salary
      FROM employee e2
      INNER JOIN job_position jp2 ON jp2.position_id = e2.position_id
      WHERE jp2.name = 'Pokojowa'
  )
ORDER BY e.salary DESC, p.last_name;
-- Przykładowy wynik (11 wierszy): od Adama Malinowskiego (16000.00)
-- do Moniki Rutkowskiej (4300.00); max pensja pokojowej to 4200.00.


-- =============================================================
-- Zapytanie 9: Typy pokoi tańsze niż dowolny apartament / suite
-- Logika biznesowa: zestawienie standardowych typów pokoi, których cena
-- katalogowa jest niższa od przynajmniej jednego typu z kategorii
-- 'Suite' lub 'Apartament'. Przydatne do budowania oferty budżetowej.
-- Konstrukcje: podzapytanie nieskorelowane, ANY, LIKE, ORDER BY
-- =============================================================
SELECT rt.room_type_id,
       rt.name AS room_type,
       rt.capacity,
       rt.price_per_night
FROM room_type rt
WHERE rt.name NOT LIKE '%Suite%'
  AND rt.name NOT LIKE '%Apartament%'
  AND rt.price_per_night < ANY (
      SELECT rt2.price_per_night
      FROM room_type rt2
      WHERE rt2.name LIKE '%Suite%'
         OR rt2.name LIKE '%Apartament%'
  )
ORDER BY rt.price_per_night ASC;
-- Przykładowy wynik (10 wierszy): od Ekonomiczny (150.00)
-- do Rodzinny 4-osobowy (420.00) – wszystkie tańsze niż max Suite/Apartament.


-- =============================================================
-- Zapytanie 10: Pracownicy zarabiający powyżej średniej na swoim stanowisku
-- Logika biznesowa: analiza wewnętrzna wynagrodzeń – wskazuje osoby,
-- których pensja przekracza średnią pensję wszystkich pracowników
-- zajmujących to samo stanowisko.
-- Konstrukcje: INNER JOIN, podzapytanie skorelowane, ORDER BY
-- =============================================================
SELECT CONCAT(p.first_name, ' ', p.last_name) AS employee_name,
       jp.name AS position_name,
       e.salary,
       (
           SELECT ROUND(AVG(e2.salary), 2)
           FROM employee e2
           WHERE e2.position_id = e.position_id
       ) AS position_avg_salary
FROM employee e
INNER JOIN person p ON p.person_id = e.person_id
INNER JOIN job_position jp ON jp.position_id = e.position_id
WHERE e.salary > (
    SELECT AVG(e2.salary)
    FROM employee e2
    WHERE e2.position_id = e.position_id
)
ORDER BY jp.name, e.salary DESC;
-- Przykładowy wynik (2 wiersze): Halina Wróbel (Pokojowa, 4200.00 > śr. 4100.00),
-- Edyta Król (Recepcjonista, 4800.00 > śr. 4700.00).


-- =============================================================
-- Zapytanie 11: Powracający goście (zakończony pobyt i rezerwacja w toku/przyszłości)
-- Logika biznesowa: wyszukuje lojalnych gości, którzy mają jednocześnie
-- przynajmniej jedną zakończoną rezerwację (COMPLETED) oraz przynajmniej
-- jedną bieżącą lub nadchodzącą (NEW, CONFIRMED, CHECKED_IN).
-- Konstrukcje: INNER JOIN, podzapytanie skorelowane, EXISTS, ORDER BY
-- =============================================================
SELECT g.person_id,
       CONCAT(p.first_name, ' ', p.last_name) AS guest_name,
       p.email,
       g.is_vip
FROM guest g
INNER JOIN person p ON p.person_id = g.person_id
WHERE EXISTS (
    SELECT 1
    FROM reservation r1
    WHERE r1.guest_id = g.person_id
      AND r1.status = 'COMPLETED'
)
  AND EXISTS (
    SELECT 1
    FROM reservation r2
    WHERE r2.guest_id = g.person_id
      AND r2.status IN ('NEW', 'CONFIRMED', 'CHECKED_IN')
)
ORDER BY g.is_vip DESC, p.last_name;
-- Przykładowy wynik (4 wiersze): Hans Müller (VIP), Olga Petrova,
-- John Smith, Tomasz Zieliński.


-- =============================================================
-- Zapytanie 12: Wolne pokoje do rezerwacji w okresie sylwestrowym (2026-12-29 – 2027-01-02)
-- Logika biznesowa: realne zapytanie wyszukiwarki dostępności pokoi.
-- Zwraca pokoje, które nie są w remoncie (MAINTENANCE) i nie mają żadnej
-- nakładającej się, nieanulowanej rezerwacji w zadanym przedziale dat.
-- Konstrukcje: INNER JOIN, podzapytanie skorelowane, NOT EXISTS, IN, ORDER BY
-- =============================================================
SELECT ro.room_id,
       ro.room_number,
       ro.floor_number,
       rt.name AS room_type,
       rt.capacity,
       rt.price_per_night,
       ro.status
FROM room ro
INNER JOIN room_type rt ON rt.room_type_id = ro.room_type_id
WHERE ro.status <> 'MAINTENANCE'
  AND NOT EXISTS (
      SELECT 1
      FROM reservation_room rr
      INNER JOIN reservation r ON r.reservation_id = rr.reservation_id
      WHERE rr.room_id = ro.room_id
        AND r.status IN ('NEW', 'CONFIRMED', 'CHECKED_IN')
        AND rr.date_from < '2027-01-02'
        AND rr.date_to   > '2026-12-29'
  )
ORDER BY rt.price_per_night ASC, ro.room_number;
-- Przykładowy wynik (13 wierszy): wszystkie pokoje poza 204 (NEW), 301 (CONFIRMED)
-- oraz 302 (MAINTENANCE).
