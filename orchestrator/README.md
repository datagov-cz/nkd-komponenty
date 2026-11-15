# Orchestrátor

Tato komponenta zajišťuje:
- synchronizaci pipelines a templates z Git repositáře do LinkedPipes:ETL,
- spouštění pipelines v LinkedPipes:ETL,
- přípravu dat před spuštěním LinkedPipes:ETL.

## Konfigurace

Obsah `.env` souboru:
```ini
# URL frontendu LinkedPipes:ETL, použito pro spouštění pipelines.
LP_ETL_FRONTEND_URL=localhost:8080
# URL komponenty storage LinkedPipes:ETL, použito pro načtení synchronizovaných dat.
LP_ETL_STORAGE_URL=localhost:8083
# Git repositář a větev jako zdroj pipelines a templates.
LP_ETL_STORAGE_REPOSITORY=https://github.com/datagov-cz/nkd.git
LP_ETL_STORAGE_REPOSITORY_BRANCH=main
```

Všechny proměnné jsou povinné, bez nich se kontejner nespustí.
Úlohám spouštěným Cronem jsou předány pouze proměnné prostředí s prefixem `LP_ETL_`.

Spouštění úloh zajišťuje Cron, jehož konfigurace je v souboru `/etc/cron.d/lp-etl-crontab`.
Soubor v obrazu je prázdný a je třeba ho nahradit vlastním pomocí volume nebo ConfigMap, jinak se kontejner nespustí.
Soubor musí obsahovat alespoň jednu úlohu.
Každý řádek musí obsahovat uživatele `nkod`, pod kterým se úloha spustí.
Příklad:

```
# Synchronizace by měla proběhnout před každým spuštěním pipeline.
50 16 * * * nkod /opt/orchestrator/synchronize-storage.sh
# Denní spuštění pipeline.
00 17 * * * nkod /opt/orchestrator/execute-pipeline.sh "https://example.org/etl/resources/pipelines/0000000000000"
```

## Datová úložiště

Synchronizované pipelines a templates jsou ukládány do `/data/lp-etl/storage/`.
Soubory jsou pouze přidávány nebo přepisovány, pipelines a templates odstraněné z repositáře je třeba z LinkedPipes:ETL odstranit ručně.

Komponenta dále předpokládá přístup do `/data/public/`, kde při startu připraví soubory potřebné pro pipelines.

Úlohy běží pod uživatelem `5987:5987`, pro kterého je třeba nastavit práva v datových úložištích.

## Logování

Výstup úloh spouštěných Cronem je přesměrován na standardní výstup kontejneru.
Při ručním spuštění z terminálu je výstup vypsán do terminálu.

## Porty

Tento obraz nevystavuje žádné porty.

## Vstupní body

- `/opt/orchestrator/synchronize-storage.sh`
  Stáhne pipelines a templates z Git repositáře, zkopíruje je do úložiště a vyvolá jejich načtení v LinkedPipes:ETL.
- `/opt/orchestrator/execute-pipeline.sh {pipeline URL}`
  Vytvoří nové spuštění pipeline s daným URL.

## Poznámky pro vývoj

- Kontejner se ukončí, pokud skončí Cron nebo přesměrování logů, a je tedy restartován.
