# Virtuoso databáze

Tento obraz je založený na [Virtuoso Open Source 7](https://hub.docker.com/r/openlink/virtuoso-opensource-7/), změny proti základnímu obrazu jsou následují.
- Při vytvoření databáze je instalován [Faceted Browsing Service](https://vos.openlinksw.com/owiki/wiki/VOS/VirtuosoFacetsWebService) plugin.
- Při vytvoření databáze je zapnut fulltextový index pro všechny literály v RDF datech, viz `initdb.d/55-enable-fulltext-index.sql`.
- Nastavení ze `/opt/nkd/settings.ini` a proměnné `VIRT_*` jsou aplikovány při každém startu.
- Uživatel `virtuoso` má UID a GID `1001` jako ve verzích do 7.2.16.

## Konfigurace

Obsah `.env` souboru:
```ini
# Heslo pro "dba" uživatele, použito pouze při vytvoření databáze.
DBA_PASSWORD=
# Heslo pro "dav" uživatele, použito pouze při vytvoření databáze.
DAV_PASSWORD=
# Přenastavení hodnot z konfigurace.
# https://hub.docker.com/r/openlink/virtuoso-opensource-7/#updating-virtuosoini-via-environment-settings
VIRT_PARAMETERS_NUMBEROFBUFFERS=
VIRT_PARAMETERS_MAXDIRTYBUFFERS=
```

Konfigurace je uložena v `/database/virtuoso.ini`.
Při vytvoření databáze vzniká z ukázkové konfigurace základního obrazu.
Při každém startu jsou do ní zapsány hodnoty v tomto pořadí:
1. `/opt/nkd/settings.ini` z obrazu, například `MaxConstructTriples = 1000000` potřebné pro dotazy ohledně datové kvality.
2. Proměnné prostředí `VIRT_{SEKCE}_{KLÍČ}`, které tak mají přednost před `/opt/nkd/settings.ini`.

Ostatní ruční úpravy `/database/virtuoso.ini` zůstávají zachovány.

## Datová úložiště

Data jsou uložena do adresáře `/database` pro uživatele `1001:1001`.

## Logování

Logy jsou zapisovány do `/database`.

## Porty

- 1111 - ODBC 2 / JDBC / ADO.Net / OLE-DB / ISQL data server
- 8890 - HTTP

## Vstupní body

## Poznámky pro vývoj

### Normalizace znaků s diakritikou

Použití `XAnyNormalization = 3` umožňuje fulltextové hledání `zluty` najde i `žlutý`.
Databáze vytvořená bez tohoto nastavení dostane nastavení při startu, ale existující fulltextový index zůstane v původní podobě.
Hledání pak nenajde dříve indexované hodnoty s diakritikou, dokud správce index nepřestaví.
Index lze přestavět v `isql` následujícími příkazy:
```sql
DELETE FROM DB.DBA.RDF_OBJ_RO_FLAGS_WORDS;
DELETE FROM DB.DBA.VTLOG_DB_DBA_RDF_OBJ;
INSERT INTO DB.DBA.VTLOG_DB_DBA_RDF_OBJ (VTLOG_RO_ID, SNAPTIME, DMLTYPE)
  SELECT RO_ID, curdatetime (), 'I' FROM DB.DBA.RDF_OBJ WHERE bit_and (RO_FLAGS, 1);
DB.DBA.VT_INC_INDEX_DB_DBA_RDF_OBJ ();
checkpoint;
```

