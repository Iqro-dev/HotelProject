#!/usr/bin/env bash
# Tworzy etykiety, milestone'y i issues na GitHubie na podstawie specyfikacji projektu.
# Wymagania: zainstalowany GitHub CLI (https://cli.github.com) i wykonane `gh auth login`.
# Uruchom w katalogu repozytorium (z ustawionym remote origin):  bash scripts/create-issues.sh
# UWAGA: skrypt nie sprawdza duplikatow - uruchom go tylko raz.
set -euo pipefail

# ---------- Etykiety (--force = aktualizuj, jesli istnieje) ----------
gh label create sql        --color 1D76DB --description "Baza danych i SQL"        --force
gh label create backend    --color 5319E7 --description "NestJS"                   --force
gh label create frontend   --color 0E8A16 --description "Next.js"                  --force
gh label create reports    --color D93F0B --description "Raporty"                  --force
gh label create docs       --color 0075CA --description "Dokumentacja"             --force
gh label create diagrams   --color FBCA04 --description "Diagramy ER / relacyjny"  --force

# ---------- Milestone'y ----------
for m in "1. Model i schemat" "2. SQL" "3. Aplikacja" "4. Raporty" "5. Dokumentacja i oddanie"; do
  gh api repos/{owner}/{repo}/milestones -f title="$m" >/dev/null
done

# issue "tytul" "etykiety (po przecinku)" "milestone" "tresc"
issue() {
  gh issue create --title "$1" --label "$2" --milestone "$3" --body "$4"
}

M1="1. Model i schemat"
M2="2. SQL"
M3="3. Aplikacja"
M4="4. Raporty"
M5="5. Dokumentacja i oddanie"

# ---------- 1. Model i schemat ----------
issue "Diagram ER - notacja Chena" "diagrams,docs" "$M1" \
'Diagram w notacji Chena (wersja z wykladu).
- [ ] min. 10 encji polaczonych zwiazkami
- [ ] atrybut wielowartosciowy
- [ ] hierarchia encji
- [ ] udzial obowiazkowy i opcjonalny
- [ ] zwiazek unarny
- [ ] zwiazek z atrybutami
Podstawa: docs/model-er.md'

issue "Diagram ER - notacja Barkera" "diagrams,docs" "$M1" \
'Ten sam model w notacji Barkera (wersja z wykladu). Te same wymagane elementy co w diagramie Chena.'

issue "Diagram ER - notacja UML" "diagrams,docs" "$M1" \
'Ten sam model w notacji UML (wersja z wykladu). Te same wymagane elementy co w diagramie Chena.'

issue "Diagram modelu relacyjnego + opis konwersji ER -> relacyjny" "diagrams,docs" "$M1" \
'- [ ] diagram wynikowego modelu relacyjnego
- [ ] opis kluczowych krokow konwersji (hierarchia, atrybut wielowartosciowy, M:N, zwiazek unarny, 1:0..1)'

# ---------- 2. SQL ----------
issue "Dane testowe (02_data.sql)" "sql" "$M2" \
'- [ ] min. 15 wierszy w KAZDEJ tabeli (takze reservation_room, reservation_service, guest_phone)
- [ ] dane dobrane pod zapytania: goscie bez rezerwacji, pokoje bez rezerwacji, pracownicy z przelozonymi, rozne statusy i metody platnosci
- [ ] baza wstaje od zera: docker compose down -v && docker compose up -d'

issue "Sekwencje zapytan: dopisywanie danych (min. 5)" "sql" "$M2" \
'Sekwencje odpowiadajace zadaniom biznesowym, np.:
- [ ] rejestracja goscia (person + guest + guest_phone)
- [ ] zatrudnienie pracownika (person + employee)
- [ ] utworzenie rezerwacji z pokojem
- [ ] dodanie uslugi do rezerwacji
- [ ] zarejestrowanie platnosci i wystawienie faktury
Plik: sql/queries/. Kazda sekwencja z opisem logiki i przykladowym wynikiem.'

issue "Sekwencje zapytan: modyfikacja i usuwanie danych (min. 5)" "sql" "$M2" \
'- [ ] zameldowanie goscia (zmiana statusow rezerwacji i pokoju)
- [ ] wymeldowanie
- [ ] anulowanie rezerwacji
- [ ] zmiana terminu / pokoju
- [ ] usuniecie nieaktywnego goscia wraz z powiazanymi danymi
Kazda sekwencja z opisem logiki i przykladowym wynikiem.'

issue "Zapytania pobierajace dane (min. 10)" "sql" "$M2" \
'Musza lacznie uzyc: zlaczen wewnetrznych i zewnetrznych, GROUP BY, ORDER BY, HAVING, podzapytania skorelowanego i nieskorelowanego, IN, ANY, ALL, EXISTS, LIKE.
- [ ] zapytania 1-5
- [ ] zapytania 6-10
Kazde z opisem logiki biznesowej i przykladowym wynikiem.'

issue "Procedura skladowana nr 1" "sql" "$M2" \
'Musi zawierac: petle po wyniku zapytania (kursor), IF, obsluge wyjatkow (HANDLER), wlasny wyjatek (SIGNAL), zwracanie kilku wierszy/kolumn.
- [ ] kod
- [ ] opis dzialania
- [ ] przykladowe wywolanie z wynikiem'

issue "Procedura skladowana nr 2" "sql" "$M2" \
'Jak w procedurze nr 1 (lacznie obie procedury musza pokryc wszystkie wymagane konstrukcje).
- [ ] kod
- [ ] opis dzialania
- [ ] przykladowe wywolanie z wynikiem'

issue "Wyzwalacz nr 1" "sql" "$M2" \
'- [ ] kod
- [ ] opis scenariusza
- [ ] dowod dzialania (stan przed i po)'

issue "Wyzwalacz nr 2" "sql" "$M2" \
'- [ ] kod
- [ ] opis scenariusza
- [ ] dowod dzialania (stan przed i po)
Lacznie wyzwalacze + procedury musza pokryc: petla po wyniku zapytania, IF, obsluga wyjatkow, wlasne wyjatki.'

# ---------- 3. Aplikacja ----------
issue "Backend: konfiguracja NestJS + serwis bazodanowy (mysql2)" "backend" "$M3" \
'- [ ] projekt NestJS
- [ ] serwis bazodanowy na mysql2 (surowe zapytania, BEZ ORM i synchronize)
- [ ] konfiguracja z .env
- [ ] wywolywanie procedur przez CALL'

issue "Backend: endpointy API dla min. 6 tabel" "backend" "$M3" \
'- [ ] przegladanie i wyszukiwanie z kryteriami
- [ ] dodawanie
- [ ] usuwanie
- [ ] wykorzystanie min. 5 sekwencji zapytan z punktu 4 specyfikacji'

issue "Frontend: konfiguracja Next.js + layout" "frontend" "$M3" \
'- [ ] projekt Next.js
- [ ] nawigacja miedzy widokami
- [ ] klient API'

issue "Frontend: widok master-detail" "frontend" "$M3" \
'Co najmniej jeden widok pokazujacy jednoczesnie kilka wierszy (np. rezerwacje) i powiazane z aktywnym wierszem rekordy (pokoje, uslugi, platnosci).'

issue "Frontend: wyszukiwanie z kryteriami" "frontend" "$M3" \
'- [ ] filtry (np. daty, status, typ pokoju, nazwisko goscia)
- [ ] wyniki bez wyswietlania kluczy glownych i obcych'

issue "Frontend: dodawanie i usuwanie danych" "frontend" "$M3" \
'- [ ] formularze dodawania
- [ ] usuwanie z potwierdzeniem
- [ ] ukrycie kluczy przed uzytkownikiem (nazwy zamiast ID, listy rozwijane dla relacji)
- [ ] obsluga bledow z wyzwalaczy i procedur (komunikaty dla uzytkownika)'

# ---------- 4. Raporty ----------
issue "Wybor narzedzia raportowego (konsultacja z prowadzacym)" "reports" "$M4" \
'Specyfikacja wymaga narzedzia do raportowania (JasperReports, FastReport itp.).
- [ ] zapytac prowadzacego, czy pdfmake / HTML + Puppeteer jest akceptowalne
- [ ] jesli nie: JasperReports wywolywany z NestJS (jar -> PDF)
- [ ] dzialajacy "hello world" raport'

issue "Raport 1: z grupowaniem" "reports" "$M4" \
'- [ ] podzial elementow wydruku na podkategorie (np. przychody wg typu pokoju i miesiaca)
- [ ] min. 2 argumenty ustawiane z poziomu aplikacji'

issue "Raport 2: z wykresem" "reports" "$M4" \
'- [ ] wykres (np. oblozenie pokoi w czasie)
- [ ] min. 2 argumenty ustawiane z poziomu aplikacji'

issue "Raport 3: w formie formularza" "reports" "$M4" \
'- [ ] np. faktura lub potwierdzenie rezerwacji
- [ ] min. 2 argumenty ustawiane z poziomu aplikacji'

issue "Raport 4: dowolny" "reports" "$M4" \
'- [ ] np. harmonogram sprzatania wg pracownika
- [ ] min. 2 argumenty ustawiane z poziomu aplikacji'

issue "Integracja raportow z aplikacja" "reports,backend,frontend" "$M4" \
'- [ ] endpoint generujacy raport
- [ ] formularz parametrow we frontendzie
- [ ] podglad / pobieranie PDF'

# ---------- 5. Dokumentacja i oddanie ----------
issue "Dokumentacja: rozszerzona specyfikacja problemu (pkt 6a)" "docs" "$M5" 'Opis, co system hotelowy ma robic.'
issue "Dokumentacja: opis modeli ER, zalozen i warunkow (pkt 6b)" "docs" "$M5" 'Trzy modele z opisem wzajemnych powiazan i zalozen, dla ktorych model jest prawidlowy.'
issue "Dokumentacja: wydruki zawartosci tabel (pkt 6d)" "docs" "$M5" 'Zawartosc wszystkich tabel (np. screeny z Adminera).'
issue "Dokumentacja: opisy zapytan i sekwencji (pkt 6e)" "docs" "$M5" 'Kod SQL, opis logiki biznesowej i przykladowe odpowiedzi.'
issue "Dokumentacja: procedury i wyzwalacze (pkt 6f)" "docs" "$M5" 'Kod, opis dzialania, przykladowe wywolanie z odpowiedzia; dla wyzwalaczy scenariusz i dowod dzialania.'
issue "Dokumentacja: integracja raportow i screeny aplikacji (pkt 6g, 6h)" "docs" "$M5" 'Opis integracji narzedzia raportowego z kluczowymi fragmentami kodu oraz zrzuty ekranu interfejsu.'
issue "Spakowanie projektu do oddania (pkt 6i)" "docs" "$M5" \
'- [ ] dokumentacja (pdf/docx)
- [ ] kod SQL (schemat, dane, zapytania, procedury, wyzwalacze)
- [ ] kody zrodlowe aplikacji
- [ ] wszystko w jednej paczce'

echo "Gotowe. Zobacz: gh issue list"
