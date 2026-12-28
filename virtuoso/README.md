# Virtuoso databáze

Tento obraz je založený na [Virtuoso Open Source 7](https://hub.docker.com/r/openlink/virtuoso-opensource-7/), změny proti základnímu obrazu jsou následují.
- Při vytvoření databáze je instalován [Faceted Browsing Service](https://vos.openlinksw.com/owiki/wiki/VOS/VirtuosoFacetsWebService) plugin.
- Při vytvoření databáze je zapnut fulltextový index pro všechny literály v RDF datech, viz `initdb.d/55-enable-fulltext-index.sql`.
- Nastavení ze `/opt/nkd/settings.ini` a proměnné `VIRT_*` jsou aplikovány při každém startu.
- Nepoužívané HTTP endpointy s právy `dba` (`/conductor`, `/admin`, `/doc`, `/install`) jsou při každém startu odstraněny, viz `startup.d/50-harden-vhosts.sql`.
- Endpointy `/sparql-auth` a `/sparql-graph-crud-auth` zůstávají dostupné a vyžadují přihlášení (HTTP Digest).
- Uživatel `virtuoso` má UID a GID `1001` jako ve verzích do 7.2.16.

Obraz má dva vstupní body a je určen pro běh ve dvou kontejnerech nad sdíleným adresářem `/database`.
Init kontejner (`opt/nkd/nkd-entrypoint-init.sh`) databázi vytvoří, pokud ještě neexistuje, nastaví hesla, pokud se změnila, a poté skončí.
Hlavní kontejner (`opt/nkd/nkd-entrypoint.sh`, výchozí vstupní bod) databázi už jen spouští; pokud neexistuje nebo její vytvoření nebylo dokončeno, skončí s chybou.

## Konfigurace

Obsah `.env` souboru:
```ini
# Heslo pro "dba" uživatele, povinné při vytvoření databáze.
DBA_PASSWORD=
# Heslo pro "dav" uživatele, při vytvoření databáze se bez něj použije DBA_PASSWORD.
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
Pokud `/database/virtuoso.ini` není zapisovatelný, nastavení se neaplikují a v logu je varování `virtuoso.ini is not writable`.

## Datová úložiště

Data jsou uložena do adresáře `/database` pro uživatele `1001:1001`.

## Logování

Logy jsou zapisovány do `/database`.

## Porty

- 1111 - ODBC 2 / JDBC / ADO.Net / OLE-DB / ISQL data server
- 8890 - HTTP

## Vstupní body

- `opt/nkd/nkd-entrypoint-init.sh` - init kontejner: vytvoří databázi, pokud neexistuje, nastaví změněná hesla a skončí.
- `opt/nkd/nkd-entrypoint.sh` - hlavní kontejner (výchozí): aplikuje `settings.ini`, `VIRT_*` a `/startup.d/*.sql`, pak spustí server.

V Kubernetes se stejný obraz použije dvakrát.
Jako `initContainers` s příkazem `["/opt/nkd/nkd-entrypoint-init.sh"]`.
Jako hlavní kontejner s výchozím vstupním bodem.
Oba kontejnery sdílejí svazek `/database`.

## Migrace

### Z verze 7.2.16 na 7.2.17 (2026-12-13)

Následující kroky se provádí jednou pro každé existující nasazení.
Databáze vytvořené starším obrazem mají `/database/virtuoso.ini` pouze pro čtení, takže se nastavení neaplikují.
Soubor je potřeba zpřístupnit pro zápis `chmod 600 /database/virtuoso.ini` a pod restartovat.

```powershell
kubectl exec -n <namespace> <pod> -- chmod 600 /database/virtuoso.ini
```

## Poznámky pro vývoj

### Normalizace znaků s diakritikou

Použití `XAnyNormalization = 3` umožňuje, aby fulltextové hledání `zluty` našlo i `žlutý`.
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

### Změna hesel

Hesla `dba` a `dav` se změní úpravou `DBA_PASSWORD` a `DAV_PASSWORD` a restartem kontejneru, původní heslo není potřeba.
Hesla lze zadat i souborem pomocí `DBA_PASSWORD_FILE` a `DAV_PASSWORD_FILE`.
Init kontejner hesla zapíše, pokud se liší od naposledy zapsaných, jejichž otisky jsou v `/database/.nkd-passwords`.
Pokud soubor s otisky neexistuje, například u databáze ze starší verze obrazu, hesla se zapíší při prvním startu.
Pokud `DAV_PASSWORD` není nastaveno, heslo `dav` existující databáze se nemění.

Heslo změněné přímo ve Virtuosu init kontejner nepozná.
Hlavní kontejner pak do logu zapíše `DBA_PASSWORD does not match the database` a neprovede `/startup.d/*.sql`.
Náprava je smazat `/database/.nkd-passwords` a restartovat pod.

### Přerušené vytvoření databáze

Po dobu vytváření databáze existuje soubor `/database/.nkd-init-in-progress`.
Pokud je vytvoření přerušeno nebo selže, soubor zůstane a hlavní kontejner se odmítne spustit.
Init kontejner při dalším spuštění nedokončenou databázi smaže a vytvoří znovu.
Databáze nedokončené starší verzí obrazu tento soubor nemají, a proto nejsou rozpoznány.
