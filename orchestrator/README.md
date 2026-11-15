# Orchestrátor
Tato komponenta zajišťuje:
- synchronizace LinkedPipes:ETL
- spouštění pipeline v LinkedPipes:ETL
- přípravu dat před spuštěním LinkedPipes:ETL

## Vstupní body
Komponenta definuje následující akce:
- `/opt/orchestrator/execute-pipeline.sh`
- `/opt/orchestrator/synchronize-lp-etl.sh`

## Konfigurace
Spouštění adaptérů je zajištěné Cronu jehož konfigurace je v souboru `/etc/cron.d/lp-etl-crontab`.

Obsah `.env` souboru:
```ini
# Konfigurace přístupu k LinkedPipes:ETL.
LP_ETL_FRONTEND_URL=
LP_ETL_STORAGE_URL=

# Git repositář jako zdroj pipelines a templates.
LP_ETL_STORAGE_REPOSITORY_BRANCH=
LP_ETL_STORAGE_REPOSITORY=
```

## Datová úložiště
Stažená definice jsou uloženy do `/data/lp-etl/storage/`.
Komponenta dále předpokládá přístup do `/data/public/`.

## Logování

## Porty
