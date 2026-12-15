# Hotel – projekt z Podstaw baz danych

Baza danych hotelu (MariaDB) + aplikacja kliencka (NestJS + Next.js).

## Uruchomienie bazy

```bash
cp .env.example .env
docker compose up -d
```

- MariaDB: `localhost:3306`
- Adminer (podgląd bazy): http://localhost:8080 (system: MySQL, serwer: `db`)

Skrypty z `sql/` (`01_schema.sql`, `02_data.sql`, ...) wykonują się automatycznie
**tylko przy pierwszym starcie** na pustym wolumenie. Po zmianach w SQL:

```bash
docker compose down -v && docker compose up -d
```

## Struktura

```
sql/            # skrypty inicjalizujące (wykonywane przez Dockera)
sql/queries/    # zapytania do dokumentacji (nie uruchamiane automatycznie)
backend/        # NestJS
frontend/       # Next.js
reports/        # szablony raportów
docs/           # diagramy, opis modelu, screeny
```

## Konwencja nazewnicza

Identyfikatory w kodzie (tabele, kolumny, ograniczenia, wartości `ENUM`, zmienne, funkcje) są po angielsku,
a dane w tabelach (imiona, miasta, nazwy usług i typów pokoi, uwagi) po polsku. Mapowanie encji na tabele: `docs/model-er.md`.
