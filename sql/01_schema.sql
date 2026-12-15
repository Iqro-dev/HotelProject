-- =============================================================
-- 01_schema.sql  –  Hotel (MariaDB)
-- Schemat wynikowy po konwersji modelu ER -> relacyjny
-- Konwencja: identyfikatory (tabele, kolumny, ograniczenia) po angielsku,
--            dane w tabelach po polsku.
-- =============================================================

SET NAMES utf8mb4;

-- Kolejność usuwania: od tabel zależnych do niezależnych
DROP TABLE IF EXISTS cleaning;
DROP TABLE IF EXISTS payment;
DROP TABLE IF EXISTS invoice;
DROP TABLE IF EXISTS reservation_service;
DROP TABLE IF EXISTS reservation_room;
DROP TABLE IF EXISTS reservation;
DROP TABLE IF EXISTS service;
DROP TABLE IF EXISTS room;
DROP TABLE IF EXISTS room_type;
DROP TABLE IF EXISTS guest_phone;
DROP TABLE IF EXISTS guest;
DROP TABLE IF EXISTS employee;
DROP TABLE IF EXISTS job_position;
DROP TABLE IF EXISTS person;

-- -------------------------------------------------------------
-- Hierarchia: PERSON -> GUEST | EMPLOYEE
-- -------------------------------------------------------------
CREATE TABLE person (
    person_id      INT UNSIGNED  NOT NULL AUTO_INCREMENT,
    first_name     VARCHAR(50)   NOT NULL,
    last_name      VARCHAR(80)   NOT NULL,
    email          VARCHAR(120)  NOT NULL,
    birth_date     DATE          NOT NULL,
    postal_code    VARCHAR(10)   NULL,
    city           VARCHAR(80)   NULL,
    street         VARCHAR(120)  NULL,
    country        VARCHAR(60)   NOT NULL DEFAULT 'Polska',
    PRIMARY KEY (person_id),
    UNIQUE KEY uq_person_email (email)
) ENGINE=InnoDB;

CREATE TABLE guest (
    person_id          INT UNSIGNED NOT NULL,
    document_number    VARCHAR(30)  NOT NULL,
    nationality        VARCHAR(50)  NOT NULL DEFAULT 'polska',
    is_vip             BOOLEAN      NOT NULL DEFAULT FALSE,
    registration_date  DATE         NOT NULL DEFAULT (CURRENT_DATE),
    PRIMARY KEY (person_id),
    UNIQUE KEY uq_guest_document (document_number),
    CONSTRAINT fk_guest_person FOREIGN KEY (person_id)
        REFERENCES person (person_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Atrybut wielowartościowy: numer telefonu gościa
CREATE TABLE guest_phone (
    person_id  INT UNSIGNED NOT NULL,
    phone      VARCHAR(20)  NOT NULL,
    PRIMARY KEY (person_id, phone),
    CONSTRAINT fk_guest_phone_guest FOREIGN KEY (person_id)
        REFERENCES guest (person_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE job_position (
    position_id  INT UNSIGNED  NOT NULL AUTO_INCREMENT,
    name         VARCHAR(60)   NOT NULL,
    min_salary   DECIMAL(8,2)  NOT NULL,
    max_salary   DECIMAL(8,2)  NOT NULL,
    PRIMARY KEY (position_id),
    UNIQUE KEY uq_job_position_name (name),
    CONSTRAINT ck_job_position_salary CHECK (min_salary > 0 AND max_salary >= min_salary)
) ENGINE=InnoDB;

CREATE TABLE employee (
    person_id        INT UNSIGNED  NOT NULL,
    position_id      INT UNSIGNED  NOT NULL,
    supervisor_id    INT UNSIGNED  NULL,           -- związek unarny
    hire_date        DATE          NOT NULL,
    salary           DECIMAL(8,2)  NOT NULL,
    is_active        BOOLEAN       NOT NULL DEFAULT TRUE,
    PRIMARY KEY (person_id),
    CONSTRAINT fk_employee_person FOREIGN KEY (person_id)
        REFERENCES person (person_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_employee_position FOREIGN KEY (position_id)
        REFERENCES job_position (position_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_employee_supervisor FOREIGN KEY (supervisor_id)
        REFERENCES employee (person_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CONSTRAINT ck_employee_salary CHECK (salary > 0)
) ENGINE=InnoDB;

-- -------------------------------------------------------------
-- Pokoje
-- -------------------------------------------------------------
CREATE TABLE room_type (
    room_type_id     INT UNSIGNED  NOT NULL AUTO_INCREMENT,
    name             VARCHAR(50)   NOT NULL,
    capacity         TINYINT UNSIGNED NOT NULL,
    price_per_night  DECIMAL(8,2)  NOT NULL,
    description      VARCHAR(255)  NULL,
    PRIMARY KEY (room_type_id),
    UNIQUE KEY uq_room_type_name (name),
    CONSTRAINT ck_room_type_capacity CHECK (capacity > 0),
    CONSTRAINT ck_room_type_price CHECK (price_per_night > 0)
) ENGINE=InnoDB;

CREATE TABLE room (
    room_id       INT UNSIGNED  NOT NULL AUTO_INCREMENT,
    room_number   VARCHAR(10)   NOT NULL,
    floor_number  TINYINT       NOT NULL,
    room_type_id  INT UNSIGNED  NOT NULL,
    status        ENUM('AVAILABLE','OCCUPIED','CLEANING','MAINTENANCE') NOT NULL DEFAULT 'AVAILABLE',
    PRIMARY KEY (room_id),
    UNIQUE KEY uq_room_number (room_number),
    CONSTRAINT fk_room_room_type FOREIGN KEY (room_type_id)
        REFERENCES room_type (room_type_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- -------------------------------------------------------------
-- Rezerwacje
-- -------------------------------------------------------------
CREATE TABLE reservation (
    reservation_id   INT UNSIGNED NOT NULL AUTO_INCREMENT,
    guest_id         INT UNSIGNED NOT NULL,
    receptionist_id  INT UNSIGNED NULL,
    created_at       DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    status           ENUM('NEW','CONFIRMED','CHECKED_IN','COMPLETED','CANCELLED')
                     NOT NULL DEFAULT 'NEW',
    notes            VARCHAR(255) NULL,
    PRIMARY KEY (reservation_id),
    KEY idx_reservation_guest (guest_id),
    CONSTRAINT fk_reservation_guest FOREIGN KEY (guest_id)
        REFERENCES guest (person_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_reservation_receptionist FOREIGN KEY (receptionist_id)
        REFERENCES employee (person_id) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Związek M:N Reservation–Room z atrybutami
CREATE TABLE reservation_room (
    reservation_id   INT UNSIGNED  NOT NULL,
    room_id          INT UNSIGNED  NOT NULL,
    date_from        DATE          NOT NULL,
    date_to          DATE          NOT NULL,
    price_per_night  DECIMAL(8,2)  NOT NULL,
    guest_count      TINYINT UNSIGNED NOT NULL DEFAULT 1,
    PRIMARY KEY (reservation_id, room_id),
    KEY idx_reservation_room_dates (room_id, date_from, date_to),
    CONSTRAINT fk_reservation_room_reservation FOREIGN KEY (reservation_id)
        REFERENCES reservation (reservation_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_reservation_room_room FOREIGN KEY (room_id)
        REFERENCES room (room_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT ck_reservation_room_dates CHECK (date_to > date_from),
    CONSTRAINT ck_reservation_room_price CHECK (price_per_night > 0),
    CONSTRAINT ck_reservation_room_guests CHECK (guest_count > 0)
) ENGINE=InnoDB;

-- -------------------------------------------------------------
-- Usługi dodatkowe
-- -------------------------------------------------------------
CREATE TABLE service (
    service_id   INT UNSIGNED  NOT NULL AUTO_INCREMENT,
    name         VARCHAR(80)   NOT NULL,
    price        DECIMAL(8,2)  NOT NULL,
    description  VARCHAR(255)  NULL,
    PRIMARY KEY (service_id),
    UNIQUE KEY uq_service_name (name),
    CONSTRAINT ck_service_price CHECK (price >= 0)
) ENGINE=InnoDB;

-- Związek M:N Reservation–Service z atrybutami
CREATE TABLE reservation_service (
    reservation_id  INT UNSIGNED  NOT NULL,
    service_id      INT UNSIGNED  NOT NULL,
    service_date    DATE          NOT NULL,
    quantity        SMALLINT UNSIGNED NOT NULL DEFAULT 1,
    unit_price      DECIMAL(8,2)  NOT NULL,
    PRIMARY KEY (reservation_id, service_id, service_date),
    CONSTRAINT fk_reservation_service_reservation FOREIGN KEY (reservation_id)
        REFERENCES reservation (reservation_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_reservation_service_service FOREIGN KEY (service_id)
        REFERENCES service (service_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT ck_reservation_service_quantity CHECK (quantity > 0),
    CONSTRAINT ck_reservation_service_price CHECK (unit_price >= 0)
) ENGINE=InnoDB;

-- -------------------------------------------------------------
-- Rozliczenia
-- -------------------------------------------------------------
CREATE TABLE invoice (
    invoice_id      INT UNSIGNED  NOT NULL AUTO_INCREMENT,
    reservation_id  INT UNSIGNED  NOT NULL,
    invoice_number  VARCHAR(30)   NOT NULL,
    issue_date      DATE          NOT NULL,
    net_amount      DECIMAL(10,2) NOT NULL,
    vat_rate        DECIMAL(4,2)  NOT NULL DEFAULT 8.00,
    PRIMARY KEY (invoice_id),
    UNIQUE KEY uq_invoice_number (invoice_number),
    UNIQUE KEY uq_invoice_reservation (reservation_id),   -- związek 1 : 0..1
    CONSTRAINT fk_invoice_reservation FOREIGN KEY (reservation_id)
        REFERENCES reservation (reservation_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT ck_invoice_amount CHECK (net_amount >= 0),
    CONSTRAINT ck_invoice_vat CHECK (vat_rate >= 0)
) ENGINE=InnoDB;

CREATE TABLE payment (
    payment_id      INT UNSIGNED  NOT NULL AUTO_INCREMENT,
    reservation_id  INT UNSIGNED  NOT NULL,
    invoice_id      INT UNSIGNED  NULL,
    amount          DECIMAL(10,2) NOT NULL,
    paid_at         DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    method          ENUM('CASH','CARD','TRANSFER','BLIK') NOT NULL,
    PRIMARY KEY (payment_id),
    KEY idx_payment_reservation (reservation_id),
    CONSTRAINT fk_payment_reservation FOREIGN KEY (reservation_id)
        REFERENCES reservation (reservation_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_payment_invoice FOREIGN KEY (invoice_id)
        REFERENCES invoice (invoice_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CONSTRAINT ck_payment_amount CHECK (amount > 0)
) ENGINE=InnoDB;

-- -------------------------------------------------------------
-- Sprzątanie
-- -------------------------------------------------------------
CREATE TABLE cleaning (
    cleaning_id    INT UNSIGNED  NOT NULL AUTO_INCREMENT,
    room_id        INT UNSIGNED  NOT NULL,
    employee_id    INT UNSIGNED  NOT NULL,
    cleaning_date  DATE          NOT NULL,
    status         ENUM('SCHEDULED','IN_PROGRESS','DONE') NOT NULL DEFAULT 'SCHEDULED',
    notes          VARCHAR(255)  NULL,
    PRIMARY KEY (cleaning_id),
    KEY idx_cleaning_room (room_id),
    KEY idx_cleaning_employee (employee_id),
    CONSTRAINT fk_cleaning_room FOREIGN KEY (room_id)
        REFERENCES room (room_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_cleaning_employee FOREIGN KEY (employee_id)
        REFERENCES employee (person_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;
