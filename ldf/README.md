# Linked Data Fragments

Komponenta Národního katalogu dat zpřístupňující Linked Data Fragments (LDF) server.
Hlavní proces spouští [@ldf/server](https://github.com/LinkedDataFragments/Server.js) jako podproces a poskytuje kontrolní HTTP rozhraní pro jeho restart.
Pokud LDF server skončí, ukončí se i hlavní proces s nenulovým kódem, kontejner je proto třeba spouštět s politikou restartu.

## Konfigurace

Obsah `.env` souboru:
```ini
# Port pro LDF server.
LDF_PORT=3000
# Počet pracovních procesů LDF serveru.
LDF_WORKERS=4
# Základní URL LDF serveru, nesmí končit znakem '/'.
LDF_BASE_URL=
# URL SPARQL endpointu.
LDF_SPARQL=
# Čas v milisekundách, po který se čeká na ukončení LDF serveru při restartu nebo zastavení.
LDF_RESTART_TIMEOUT=60000
# Port kontrolního HTTP rozhraní.
PORT=5000
# Přístupový token pro restart.
# Pokud je prázdný, restart není chráněn a při startu je zalogováno varování.
RELOAD_TOKEN=
```

## Datová úložiště

Komponenta předpokládá existenci souboru `/data/nkod.hdt`.
Knihovna hdt k němu vytváří index `/data/nkod.hdt.index.v1-1`, který je při restartu smazán.
Pro smazání indexu musí mít uživatel `1000` právo zápisu do adresáře `/data`.

## Logování

Standardní výstup, včetně výstupu LDF serveru.

## Porty

- `LDF_PORT` (výchozí 3000) - LDF server.
- `PORT` (výchozí 5000) - kontrolní HTTP rozhraní, nemá být dostupné zvenku.

## Vstupní body

- `GET /api/reload?token={RELOAD_TOKEN}` na kontrolním rozhraní.
  Ukončí LDF server, smaže index a server znovu spustí.
  Používá GET, protože LinkedPipes:ETL nepracuje dobře s POST.
  Při chybném tokenu vrací 401.
  Pokud LDF server neskončí do `LDF_RESTART_TIMEOUT`, ukončí se celá aplikace a restart je ponechán na Dockeru.

## Poznámky pro vývoj

- Soubor `configuration.json` je při startu vytvořen z `configuration.template.json` nahrazením zástupných symbolů `{LDF_*}` hodnotami proměnných prostředí stejného jména.
