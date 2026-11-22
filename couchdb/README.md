# CouchDB databáze

CouchDB v režimu jednoho uzlu, založená na oficiálním obrazu [couchdb](https://hub.docker.com/_/couchdb).

## Konfigurace

Obsah `.env` souboru:
```ini
# Uživatelské jméno pro plný/administrátorský přístup.
COUCHDB_USER=
# Heslo
COUCHDB_PASSWORD=
```

Přihlašovací údaje zapisuje vstupní bod základního obrazu do `/opt/couchdb/etc/local.d/docker.ini`.

Obraz přidává `etc/local.d/50-single-node.ini` s nastavením `single_node = true`.
CouchDB tak běží jako jeden uzel a při startu vytvoří systémové databáze `_users` a `_replicator`, pokud neexistují.

## Datová úložiště

Data jsou uložena do adresáře `/opt/couchdb/data` pro uživatele `5984:5984`.

## Logování

Logy jsou zapisovány na standardní výstup.

## Porty

- 5984

## Vstupní body

## Poznámky pro vývoj

- Fauxton je dostupný na `http://localhost:5984/_utils/`.
- Další [konfigurace](https://docs.couchdb.org/en/stable/config/intro.html#configuration-files) se přidává jako soubor `.ini` do `etc/local.d/`.
  Soubory se načítají v abecedním pořadí, pozdější přepisují dřívější.
