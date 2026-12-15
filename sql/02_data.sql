-- =============================================================
-- 02_data.sql  –  dane testowe (MariaDB)
-- "Dzisiaj" w danych = 2026-12-15
--
-- Przypadki brzegowe zaplanowane pod zapytania:
--  * goście bez rezerwacji: 14, 15, 16                (LEFT JOIN, NOT EXISTS, NOT IN)
--  * pokoje nigdy niezarezerwowane: 5, 11, 13, 16     (LEFT JOIN ... IS NULL)
--  * typy pokoi bez żadnego pokoju: 8, 12, 13, 15
--  * usługi nigdy niezamówione: 7 (Sauna), 8 (Basen), 11 (Rower)
--  * stanowiska bez pracownika: 11, 14, 15
--  * pracownicy (employee) z przełożonymi (związek unarny), 17 = dyrektor (bez przełożonego)
--  * faktura 14 opłacona częściowo, faktura 16 nieopłacona, faktura 5 i 11 opłacone w ratach
--  * zaliczki (płatności bez faktury): 5, 18, 19, 20
--  * rezerwacje z kilkoma pokojami: 3 i 11
--  * rezerwacja anulowana (17), zameldowane (18, 19), potwierdzona (20), nowa (21)
--  * brak nakładających się terminów w tym samym pokoju (aktywne rezerwacje)
-- =============================================================

SET NAMES utf8mb4;

-- -------------------------------------------------------------
-- person (1-16 goście, 17-31 pracownicy)
-- -------------------------------------------------------------
INSERT INTO person (person_id, first_name, last_name, email, birth_date, postal_code, city, street, country) VALUES
( 1, 'Jan',        'Kowalski',      'jan.kowalski@example.com',        '1985-03-12', '00-950',    'Warszawa',  'ul. Marszałkowska 10',            'Polska'),
( 2, 'Anna',       'Nowak',         'anna.nowak@example.com',          '1990-07-25', '31-042',    'Kraków',    'ul. Floriańska 5',                'Polska'),
( 3, 'Piotr',      'Wiśniewski',    'piotr.wisniewski@example.com',    '1978-11-02', '80-001',    'Gdańsk',    'ul. Długa 22',                    'Polska'),
( 4, 'Katarzyna',  'Wójcik',        'katarzyna.wojcik@example.com',    '1992-01-18', '50-100',    'Wrocław',   'ul. Świdnicka 8',                 'Polska'),
( 5, 'Michał',     'Kamiński',      'michal.kaminski@example.com',     '1983-05-30', '60-101',    'Poznań',    'ul. Półwiejska 15',               'Polska'),
( 6, 'Agnieszka',  'Lewandowska',   'agnieszka.lewandowska@example.com','1988-09-09','90-001',    'Łódź',      'ul. Piotrkowska 100',             'Polska'),
( 7, 'Tomasz',     'Zieliński',     'tomasz.zielinski@example.com',    '1975-12-21', '85-001',    'Bydgoszcz', 'ul. Gdańska 33',                  'Polska'),
( 8, 'Magdalena',  'Szymańska',     'magdalena.szymanska@example.com', '1995-04-14', '87-100',    'Toruń',     'ul. Szeroka 4',                   'Polska'),
( 9, 'John',       'Smith',         'john.smith@example.com',          '1980-06-06', 'SW1A 1AA',  'Londyn',    '10 Downing Road',                 'Wielka Brytania'),
(10, 'María',      'García',        'maria.garcia@example.com',        '1987-02-28', '28013',     'Madryt',    'Calle Mayor 7',                   'Hiszpania'),
(11, 'Hans',       'Müller',        'hans.mueller@example.com',        '1972-10-10', '10115',     'Berlin',    'Invalidenstrasse 12',             'Niemcy'),
(12, 'Olga',       'Petrova',       'olga.petrova@example.com',        '1991-08-19', '01001',     'Kijów',     'vul. Khreshchatyk 20',            'Ukraina'),
(13, 'Marek',      'Dąbrowski',     'marek.dabrowski@example.com',     '1969-03-03', '70-001',    'Szczecin',  'ul. Jasne Błonia 2',              'Polska'),
(14, 'Ewa',        'Kozłowska',     'ewa.kozlowska@example.com',       '1993-06-22', '20-001',    'Lublin',    'ul. Krakowskie Przedmieście 9',   'Polska'),
(15, 'Paweł',      'Jankowski',     'pawel.jankowski@example.com',     '1981-09-15', '40-001',    'Katowice',  'ul. Mariacka 1',                  'Polska'),
(16, 'Sophie',     'Dubois',        'sophie.dubois@example.com',       '1989-12-05', '75001',     'Paryż',     'Rue de Rivoli 14',                'Francja'),
(17, 'Adam',       'Malinowski',    'adam.malinowski@hotel.example',   '1971-02-14', '85-010',    'Bydgoszcz', 'ul. Dworcowa 12',                 'Polska'),
(18, 'Barbara',    'Kaczmarek',     'barbara.kaczmarek@hotel.example', '1976-08-03', '85-020',    'Bydgoszcz', 'ul. Focha 7',                     'Polska'),
(19, 'Cezary',     'Pawlak',        'cezary.pawlak@hotel.example',     '1980-04-27', '85-030',    'Bydgoszcz', 'ul. Jagiellońska 15',             'Polska'),
(20, 'Dorota',     'Michalska',     'dorota.michalska@hotel.example',  '1986-11-11', '85-040',    'Bydgoszcz', 'ul. Toruńska 3',                  'Polska'),
(21, 'Edyta',      'Król',          'edyta.krol@hotel.example',        '1994-01-30', '87-100',    'Toruń',     'ul. Mickiewicza 21',              'Polska'),
(22, 'Filip',      'Wieczorek',     'filip.wieczorek@hotel.example',   '1997-06-09', '85-050',    'Bydgoszcz', 'ul. Gdańska 101',                 'Polska'),
(23, 'Grażyna',    'Jabłońska',     'grazyna.jablonska@hotel.example', '1974-09-19', '85-060',    'Bydgoszcz', 'ul. Kujawska 8',                  'Polska'),
(24, 'Halina',     'Wróbel',        'halina.wrobel@hotel.example',     '1982-03-23', '85-070',    'Bydgoszcz', 'ul. Chodkiewicza 14',             'Polska'),
(25, 'Irena',      'Majewska',      'irena.majewska@hotel.example',    '1979-12-12', '85-080',    'Bydgoszcz', 'ul. Zamoyskiego 5',               'Polska'),
(26, 'Joanna',     'Olszewska',     'joanna.olszewska@hotel.example',  '1998-05-17', '85-090',    'Bydgoszcz', 'ul. Grunwaldzka 30',              'Polska'),
(27, 'Krzysztof',  'Stępień',       'krzysztof.stepien@hotel.example', '1977-07-01', '85-100',    'Bydgoszcz', 'ul. Fordońska 44',                'Polska'),
(28, 'Leszek',     'Górski',        'leszek.gorski@hotel.example',     '1973-10-26', '85-110',    'Bydgoszcz', 'ul. Nakielska 9',                 'Polska'),
(29, 'Monika',     'Rutkowska',     'monika.rutkowska@hotel.example',  '1996-02-08', '85-120',    'Bydgoszcz', 'ul. Kołobrzeska 2',               'Polska'),
(30, 'Natalia',    'Sikora',        'natalia.sikora@hotel.example',    '1984-08-29', '85-130',    'Bydgoszcz', 'ul. Wojska Polskiego 18',         'Polska'),
(31, 'Oskar',      'Baran',         'oskar.baran@hotel.example',       '1990-04-04', '85-140',    'Bydgoszcz', 'ul. Szubińska 6',                 'Polska');

-- -------------------------------------------------------------
-- guest
-- -------------------------------------------------------------
INSERT INTO guest (person_id, document_number, nationality, is_vip, registration_date) VALUES
( 1, 'ABC123456',  'polska',      TRUE,  '2026-01-05'),
( 2, 'ABD234567',  'polska',      FALSE, '2026-01-20'),
( 3, 'ABE345678',  'polska',      FALSE, '2026-02-02'),
( 4, 'ABF456789',  'polska',      FALSE, '2026-03-01'),
( 5, 'ABG567890',  'polska',      FALSE, '2026-03-15'),
( 6, 'ABH678901',  'polska',      TRUE,  '2026-04-10'),
( 7, 'ABJ789012',  'polska',      FALSE, '2026-05-02'),
( 8, 'ABK890123',  'polska',      FALSE, '2026-05-20'),
( 9, '531234789',  'brytyjska',   FALSE, '2026-06-10'),
(10, 'PAA987654',  'hiszpańska',  FALSE, '2026-06-25'),
(11, 'C01X00T47',  'niemiecka',   TRUE,  '2026-07-20'),
(12, 'FK123987',   'ukraińska',   FALSE, '2026-08-14'),
(13, 'ABL901234',  'polska',      FALSE, '2026-09-01'),
(14, 'ABM012345',  'polska',      FALSE, '2026-09-10'),
(15, 'ABN123450',  'polska',      FALSE, '2026-10-05'),
(16, '19AB12345',  'francuska',   FALSE, '2026-11-12');

-- -------------------------------------------------------------
-- guest_phone (atrybut wielowartościowy)
-- -------------------------------------------------------------
INSERT INTO guest_phone (person_id, phone) VALUES
( 1, '+48 601 100 200'),
( 1, '+48 22 555 01 01'),
( 2, '+48 602 200 300'),
( 3, '+48 603 300 400'),
( 4, '+48 604 400 500'),
( 5, '+48 605 500 600'),
( 5, '+48 61 222 33 44'),
( 6, '+48 606 600 700'),
( 6, '+48 42 666 77 88'),
( 7, '+48 607 700 800'),
( 8, '+48 608 800 900'),
( 9, '+44 7700 900123'),
(10, '+34 600 111 222'),
(11, '+49 151 2345 6789'),
(11, '+49 30 1234 5678'),
(12, '+380 50 123 4567'),
(13, '+48 609 900 100'),
(14, '+48 610 100 110'),
(15, '+48 611 110 120'),
(16, '+33 6 12 34 56 78');

-- -------------------------------------------------------------
-- job_position
-- -------------------------------------------------------------
INSERT INTO job_position (position_id, name, min_salary, max_salary) VALUES
( 1, 'Dyrektor hotelu',              12000.00, 20000.00),
( 2, 'Zastępca dyrektora',            9000.00, 14000.00),
( 3, 'Kierownik recepcji',            6500.00,  9000.00),
( 4, 'Recepcjonista',                 4200.00,  5800.00),
( 5, 'Starszy recepcjonista',         5000.00,  6500.00),
( 6, 'Kierownik pokojowych',          5500.00,  7500.00),
( 7, 'Pokojowa',                      3800.00,  4800.00),
( 8, 'Konserwator',                   4200.00,  5500.00),
( 9, 'Kucharz',                       4800.00,  7000.00),
(10, 'Kelner',                        3800.00,  5000.00),
(11, 'Barman',                        4000.00,  5200.00),
(12, 'Ochroniarz',                    4300.00,  5500.00),
(13, 'Księgowy',                      6000.00,  8500.00),
(14, 'Specjalista ds. marketingu',    5500.00,  8000.00),
(15, 'Masażysta',                     4500.00,  6500.00);

-- -------------------------------------------------------------
-- employee (przełożeni mają niższe id niż podwładni)
-- -------------------------------------------------------------
INSERT INTO employee (person_id, position_id, supervisor_id, hire_date, salary, is_active) VALUES
(17,  1, NULL, '2015-03-01', 16000.00, TRUE),
(18,  2, 17,   '2016-06-15', 11500.00, TRUE),
(19,  3, 18,   '2017-09-01',  7800.00, TRUE),
(20,  5, 19,   '2018-02-10',  5800.00, TRUE),
(21,  4, 19,   '2020-05-04',  4800.00, TRUE),
(22,  4, 19,   '2022-01-17',  4600.00, TRUE),
(23,  6, 18,   '2016-11-21',  6500.00, TRUE),
(24,  7, 23,   '2019-03-11',  4200.00, TRUE),
(25,  7, 23,   '2021-07-05',  4100.00, TRUE),
(26,  7, 23,   '2023-04-03',  4000.00, TRUE),
(27,  8, 18,   '2018-08-20',  4900.00, TRUE),
(28,  9, 18,   '2017-04-12',  6200.00, TRUE),
(29, 10, 28,   '2021-10-01',  4300.00, TRUE),
(30, 13, 18,   '2019-01-14',  7200.00, TRUE),
(31, 12, 18,   '2022-09-12',  4700.00, FALSE);

-- -------------------------------------------------------------
-- room_type
-- -------------------------------------------------------------
INSERT INTO room_type (room_type_id, name, capacity, price_per_night, description) VALUES
( 1, 'Standard Single',            1,  180.00, 'Pokój jednoosobowy z łóżkiem pojedynczym'),
( 2, 'Standard Double',            2,  250.00, 'Pokój z łóżkiem małżeńskim'),
( 3, 'Standard Twin',              2,  260.00, 'Pokój z dwoma łóżkami pojedynczymi'),
( 4, 'Superior Double',            2,  320.00, 'Powiększony pokój z balkonem'),
( 5, 'Deluxe Double',              2,  400.00, 'Pokój o podwyższonym standardzie z widokiem na rzekę'),
( 6, 'Junior Suite',               3,  480.00, 'Apartament z oddzielną strefą wypoczynkową'),
( 7, 'Suite',                      3,  620.00, 'Apartament z salonem i sypialnią'),
( 8, 'Executive Suite',            4,  780.00, 'Apartament biznesowy z gabinetem'),
( 9, 'Rodzinny 3-osobowy',         3,  340.00, 'Pokój rodzinny z łóżkiem piętrowym'),
(10, 'Rodzinny 4-osobowy',         4,  420.00, 'Dwie sypialnie połączone drzwiami'),
(11, 'Apartament',                 4,  900.00, 'Apartament z aneksem kuchennym'),
(12, 'Apartament Prezydencki',     4, 1500.00, 'Najwyższy standard, taras, prywatne SPA'),
(13, 'Studio',                     2,  290.00, 'Pokój z aneksem kuchennym'),
(14, 'Pokój dostępny',             2,  270.00, 'Pokój przystosowany dla osób z niepełnosprawnościami'),
(15, 'Ekonomiczny',                2,  150.00, 'Mały pokój bez okna, opcja budżetowa');

-- -------------------------------------------------------------
-- room
-- -------------------------------------------------------------
INSERT INTO room (room_id, room_number, floor_number, room_type_id, status) VALUES
( 1, '101', 1,  1, 'AVAILABLE'),
( 2, '102', 1,  1, 'OCCUPIED'),
( 3, '103', 1,  2, 'AVAILABLE'),
( 4, '104', 1,  2, 'AVAILABLE'),
( 5, '105', 1, 14, 'AVAILABLE'),
( 6, '201', 2,  3, 'AVAILABLE'),
( 7, '202', 2,  3, 'AVAILABLE'),
( 8, '203', 2,  4, 'AVAILABLE'),
( 9, '204', 2,  4, 'AVAILABLE'),
(10, '205', 2,  9, 'AVAILABLE'),
(11, '206', 2, 10, 'CLEANING'),
(12, '301', 3,  5, 'AVAILABLE'),
(13, '302', 3,  5, 'MAINTENANCE'),
(14, '303', 3,  6, 'AVAILABLE'),
(15, '401', 4,  7, 'OCCUPIED'),
(16, '402', 4, 11, 'AVAILABLE');

-- -------------------------------------------------------------
-- service
-- -------------------------------------------------------------
INSERT INTO service (service_id, name, price, description) VALUES
( 1, 'Śniadanie',            55.00, 'Śniadanie w formie bufetu, cena za osobę'),
( 2, 'Obiad',                75.00, 'Obiad dwudaniowy, cena za osobę'),
( 3, 'Kolacja',              90.00, 'Kolacja trzydaniowa, cena za osobę'),
( 4, 'Parking',              40.00, 'Miejsce na parkingu strzeżonym, cena za dobę'),
( 5, 'Wejście do SPA',      120.00, 'Całodzienny dostęp do strefy SPA'),
( 6, 'Masaż relaksacyjny',  220.00, 'Masaż 60 minut'),
( 7, 'Sauna',                60.00, 'Sauna fińska, 1 godzina'),
( 8, 'Basen',                30.00, 'Wejście na basen, 2 godziny'),
( 9, 'Transfer lotniskowy', 150.00, 'Przejazd z lub na lotnisko'),
(10, 'Pranie',               45.00, 'Pranie i prasowanie, za komplet'),
(11, 'Wynajem roweru',       50.00, 'Rower miejski na cały dzień'),
(12, 'Późne wymeldowanie',  100.00, 'Wymeldowanie do godziny 16:00'),
(13, 'Dodatkowe łóżko',      80.00, 'Dostawka, cena za dobę'),
(14, 'Pakiet romantyczny',  250.00, 'Szampan, kwiaty i kolacja przy świecach'),
(15, 'Minibar',              35.00, 'Pakiet napojów z minibaru');

-- -------------------------------------------------------------
-- reservation
-- -------------------------------------------------------------
INSERT INTO reservation (reservation_id, guest_id, receptionist_id, created_at, status, notes) VALUES
( 1,  1, 20,   '2026-01-05 10:12:00', 'COMPLETED',  'Rocznica ślubu'),
( 2,  2, 21,   '2026-01-20 14:30:00', 'COMPLETED',  NULL),
( 3,  3, 21,   '2026-02-02 09:05:00', 'COMPLETED',  'Rodzina z dziećmi, prośba o łóżeczko'),
( 4,  4, NULL, '2026-03-01 21:40:00', 'COMPLETED',  'Rezerwacja online'),
( 5,  5, 22,   '2026-03-15 11:00:00', 'COMPLETED',  'Pobyt służbowy'),
( 6,  6, 20,   '2026-04-10 16:20:00', 'COMPLETED',  'Gość VIP, powitalny szampan'),
( 7,  7, 21,   '2026-05-02 08:45:00', 'COMPLETED',  NULL),
( 8,  8, NULL, '2026-05-20 19:15:00', 'COMPLETED',  'Rezerwacja online'),
( 9,  9, 22,   '2026-06-10 13:10:00', 'COMPLETED',  'Urlop letni'),
(10, 10, 20,   '2026-06-25 10:00:00', 'COMPLETED',  NULL),
(11, 11, 20,   '2026-07-20 12:30:00', 'COMPLETED',  'Gość VIP, dwa pokoje'),
(12, 12, 21,   '2026-08-14 15:50:00', 'COMPLETED',  NULL),
(13, 13, 22,   '2026-09-01 09:20:00', 'COMPLETED',  'Pobyt służbowy'),
(14,  1, 20,   '2026-09-25 17:05:00', 'COMPLETED',  'Stały gość'),
(15,  2, NULL, '2026-10-10 20:10:00', 'COMPLETED',  'Rezerwacja online'),
(16,  6, 20,   '2026-11-05 11:35:00', 'COMPLETED',  'Gość VIP'),
(17,  4, 21,   '2026-11-20 18:00:00', 'CANCELLED',   'Anulowana przez gościa'),
(18,  7, 22,   '2026-12-01 10:25:00', 'CHECKED_IN', 'Pobyt służbowy'),
(19, 11, 20,   '2026-11-28 12:00:00', 'CHECKED_IN', 'Gość VIP'),
(20,  9, 21,   '2026-12-05 14:45:00', 'CONFIRMED','Sylwester'),
(21, 12, NULL, '2026-12-10 22:05:00', 'NEW',        'Rezerwacja online, oczekuje na potwierdzenie');

-- -------------------------------------------------------------
-- reservation_room (związek M:N z atrybutami)
-- -------------------------------------------------------------
INSERT INTO reservation_room (reservation_id, room_id, date_from, date_to, price_per_night, guest_count) VALUES
( 1, 12, '2026-01-10', '2026-01-13', 400.00, 2),
( 2,  3, '2026-01-25', '2026-01-28', 250.00, 2),
( 3, 10, '2026-02-14', '2026-02-18', 340.00, 3),
( 3,  6, '2026-02-14', '2026-02-18', 260.00, 2),
( 4,  8, '2026-03-12', '2026-03-14', 320.00, 2),
( 5, 14, '2026-03-28', '2026-04-02', 480.00, 3),
( 6, 15, '2026-04-24', '2026-04-27', 620.00, 2),
( 7,  1, '2026-05-09', '2026-05-11', 180.00, 1),
( 8,  4, '2026-06-05', '2026-06-08', 270.00, 2),
( 9,  9, '2026-07-01', '2026-07-08', 350.00, 2),
(10, 12, '2026-07-15', '2026-07-19', 420.00, 2),
(11, 15, '2026-08-07', '2026-08-12', 650.00, 2),
(11, 14, '2026-08-07', '2026-08-12', 500.00, 2),
(12,  7, '2026-09-04', '2026-09-06', 260.00, 2),
(13,  3, '2026-09-18', '2026-09-20', 250.00, 1),
(14, 12, '2026-10-09', '2026-10-12', 400.00, 2),
(15,  6, '2026-10-23', '2026-10-25', 260.00, 2),
(16,  8, '2026-11-20', '2026-11-23', 320.00, 2),
(17, 15, '2026-12-20', '2026-12-23', 620.00, 2),
(18,  2, '2026-12-13', '2026-12-17', 180.00, 1),
(19, 15, '2026-12-12', '2026-12-18', 620.00, 2),
(20, 12, '2026-12-28', '2027-01-03', 480.00, 2),
(21,  9, '2026-12-30', '2027-01-02', 380.00, 2);

-- -------------------------------------------------------------
-- reservation_service (związek M:N z atrybutami)
-- -------------------------------------------------------------
INSERT INTO reservation_service (reservation_id, service_id, service_date, quantity, unit_price) VALUES
( 1,  1, '2026-01-11', 2,  55.00),
( 1,  6, '2026-01-12', 1, 220.00),
( 2,  1, '2026-01-26', 2,  55.00),
( 2,  4, '2026-01-25', 3,  40.00),
( 3,  3, '2026-02-15', 5,  90.00),
( 3, 13, '2026-02-14', 4,  80.00),
( 4,  9, '2026-03-12', 1, 150.00),
( 5,  5, '2026-03-30', 3, 120.00),
( 5, 14, '2026-03-28', 1, 250.00),
( 6, 14, '2026-04-24', 1, 250.00),
( 6,  6, '2026-04-25', 2, 220.00),
( 6, 12, '2026-04-27', 1, 100.00),
( 7,  1, '2026-05-10', 1,  55.00),
( 8,  4, '2026-06-05', 3,  40.00),
( 9,  1, '2026-07-02', 2,  55.00),
( 9,  9, '2026-07-01', 1, 150.00),
( 9, 10, '2026-07-05', 1,  45.00),
(10,  5, '2026-07-16', 2, 120.00),
(10, 15, '2026-07-17', 3,  35.00),
(11,  6, '2026-08-08', 2, 220.00),
(11,  3, '2026-08-09', 4,  90.00),
(11,  9, '2026-08-07', 1, 150.00),
(11, 12, '2026-08-12', 2, 100.00),
(12,  1, '2026-09-05', 2,  55.00),
(14, 14, '2026-10-09', 1, 250.00),
(15,  4, '2026-10-23', 2,  40.00),
(16,  1, '2026-11-21', 2,  55.00),
(16, 15, '2026-11-22', 2,  35.00),
(18,  1, '2026-12-14', 1,  55.00),
(18,  4, '2026-12-13', 4,  40.00),
(19,  6, '2026-12-14', 2, 220.00),
(19,  3, '2026-12-15', 2,  90.00),
(20, 14, '2026-12-28', 1, 250.00);

-- -------------------------------------------------------------
-- invoice (net_amount = pokoje + usługi danej rezerwacji)
-- -------------------------------------------------------------
INSERT INTO invoice (invoice_id, reservation_id, invoice_number, issue_date, net_amount, vat_rate) VALUES
( 1,  1, 'FV/2026/001', '2026-01-13', 1530.00, 8.00),
( 2,  2, 'FV/2026/002', '2026-01-28',  980.00, 8.00),
( 3,  3, 'FV/2026/003', '2026-02-18', 3170.00, 8.00),
( 4,  4, 'FV/2026/004', '2026-03-14',  790.00, 8.00),
( 5,  5, 'FV/2026/005', '2026-04-02', 3010.00, 8.00),
( 6,  6, 'FV/2026/006', '2026-04-27', 2650.00, 8.00),
( 7,  7, 'FV/2026/007', '2026-05-11',  415.00, 8.00),
( 8,  8, 'FV/2026/008', '2026-06-08',  930.00, 8.00),
( 9,  9, 'FV/2026/009', '2026-07-08', 2755.00, 8.00),
(10, 10, 'FV/2026/010', '2026-07-19', 2025.00, 8.00),
(11, 11, 'FV/2026/011', '2026-08-12', 6900.00, 8.00),
(12, 12, 'FV/2026/012', '2026-09-06',  630.00, 8.00),
(13, 13, 'FV/2026/013', '2026-09-20',  500.00, 8.00),
(14, 14, 'FV/2026/014', '2026-10-12', 1450.00, 8.00),
(15, 15, 'FV/2026/015', '2026-10-25',  600.00, 8.00),
(16, 16, 'FV/2026/016', '2026-11-23', 1140.00, 8.00);

-- -------------------------------------------------------------
-- payment
-- -------------------------------------------------------------
INSERT INTO payment (payment_id, reservation_id, invoice_id, amount, paid_at, method) VALUES
( 1,  1,  1, 1652.40, '2026-01-13 11:05:00', 'CARD'),
( 2,  2,  2, 1058.40, '2026-01-28 10:20:00', 'CASH'),
( 3,  3,  3, 3423.60, '2026-02-18 12:00:00', 'TRANSFER'),
( 4,  4,  4,  853.20, '2026-03-14 09:45:00', 'BLIK'),
( 5,  5, NULL, 1500.00, '2026-03-20 15:30:00', 'TRANSFER'),
( 6,  5,  5, 1750.80, '2026-04-02 10:10:00', 'CARD'),
( 7,  6,  6, 2862.00, '2026-04-27 13:00:00', 'CARD'),
( 8,  7,  7,  448.20, '2026-05-11 08:50:00', 'CASH'),
( 9,  8,  8, 1004.40, '2026-06-08 11:30:00', 'BLIK'),
(10,  9,  9, 2975.40, '2026-07-08 12:15:00', 'TRANSFER'),
(11, 10, 10, 2187.00, '2026-07-19 10:40:00', 'CARD'),
(12, 11, 11, 5000.00, '2026-08-12 12:00:00', 'CARD'),
(13, 11, 11, 2452.00, '2026-08-20 09:00:00', 'TRANSFER'),
(14, 12, 12,  680.40, '2026-09-06 10:00:00', 'CARD'),
(15, 13, 13,  540.00, '2026-09-20 09:30:00', 'CASH'),
(16, 14, 14, 1000.00, '2026-10-12 11:45:00', 'CARD'),
(17, 15, 15,  648.00, '2026-10-25 10:25:00', 'BLIK'),
(18, 20, NULL,  500.00, '2026-12-06 16:00:00', 'TRANSFER'),
(19, 19, NULL, 1000.00, '2026-12-12 14:20:00', 'CARD'),
(20, 18, NULL,  300.00, '2026-12-13 15:05:00', 'CASH');

-- -------------------------------------------------------------
-- cleaning
-- -------------------------------------------------------------
INSERT INTO cleaning (cleaning_id, room_id, employee_id, cleaning_date, status, notes) VALUES
( 1, 12, 24, '2026-01-13', 'DONE',  NULL),
( 2,  3, 25, '2026-01-28', 'DONE',  NULL),
( 3, 10, 26, '2026-02-18', 'DONE',  'Dodatkowe łóżko do zdemontowania'),
( 4,  6, 26, '2026-02-18', 'DONE',  NULL),
( 5,  8, 24, '2026-03-14', 'DONE',  NULL),
( 6, 14, 25, '2026-04-02', 'DONE',  NULL),
( 7, 15, 24, '2026-04-27', 'DONE',  'Dokładne sprzątanie po gościu VIP'),
( 8,  1, 26, '2026-05-11', 'DONE',  NULL),
( 9,  9, 25, '2026-07-08', 'DONE',  'Pobyt tygodniowy, zmiana pościeli'),
(10, 12, 24, '2026-07-19', 'DONE',  NULL),
(11, 15, 23, '2026-08-12', 'DONE',  'Sprzątanie nadzorowane przez kierownika'),
(12,  7, 26, '2026-09-06', 'DONE',  NULL),
(13, 12, 25, '2026-10-12', 'DONE',  NULL),
(14,  8, 24, '2026-11-23', 'DONE',  NULL),
(15,  2, 25, '2026-12-15', 'IN_PROGRESS',   'Codzienne sprzątanie w trakcie pobytu'),
(16, 15, 26, '2026-12-15', 'SCHEDULED', 'Codzienne sprzątanie w trakcie pobytu'),
(17, 13, 24, '2026-12-16', 'SCHEDULED', 'Sprzątanie po remoncie łazienki');
