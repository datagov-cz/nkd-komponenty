# Solr databáze

Solr v samostatném (user-managed) režimu s jádry pro vyhledávání.
Každé jádro odpovídá jednomu adresáři v `template/`.

Obraz má dva vstupní body a je určen pro běh ve dvou kontejnerech nad sdíleným adresářem `/security`.
Init kontejner (`opt/nkd/nkd-entrypoint-init.sh`) vytvoří `/security/security.json` s uživateli a oprávněními a poté skončí.
Hlavní kontejner (`opt/nkd/nkd-entrypoint.sh`, výchozí vstupní bod) spouští Solr; pokud soubor neexistuje, skončí s chybou.

## Konfigurace

Obsah `.env` souboru, hodnoty se předávají pouze init kontejneru:
```ini
# Uživatel pro čtení, používají katalog a formuláře.
SOLR_READER_USER=
SOLR_READER_PASSWORD=
# Uživatel pro čtení a zápis, používá LP-ETL.
SOLR_WRITER_USER=
SOLR_WRITER_PASSWORD=
```

Všechny hodnoty jsou povinné, bez nich init kontejner skončí s chybou.
Jména uživatelů se musí lišit a mohou obsahovat pouze písmena bez diakritiky, číslice, `.`, `_` a `-`.
Hesla mohou obsahovat pouze tisknutelné ASCII znaky a nesmí být shodná se jménem uživatele.
Změna se projeví po novém spuštění init kontejneru a restartu hlavního kontejneru.

Obraz nastavuje:

- `SOLR_MODULES=analysis-extras`, modul je potřebný pro `ICUCollationField` použité pro řazení v češtině a angličtině.
- `SOLR_ENABLE_STREAM_BODY=true`.
- `-Ddisable.configEdit=true`, přidáno do `SOLR_OPTS`.

## Zabezpečení

Solr používá [Basic Authentication](https://solr.apache.org/guide/solr/latest/deployment-guide/basic-authentication-plugin.html).

| Operace                                    | Bez přihlášení | Čtení | Zápis |
|--------------------------------------------|----------------|-------|-------|
| Kontrola stavu (`/solr/admin/info/health`) |            ano |   ano |   ano |
| Dotazy (`/select`, `/query`)               |             ne |   ano |   ano |
| Zápis a mazání dokumentů (`/update`)       |             ne |    ne |   ano |
| Správa jader, konfigurace, ostatní API     |             ne |    ne |    ne |

Správa není dostupná žádnému uživateli, jádra a jejich konfigurace jsou součástí obrazu.
Pro kontrolu stavu kontejneru je nutné použít `/solr/admin/info/health`, například `/solr/admin/info/system` není dostupné.
Hlavní kontejner hesla nedostává, `security.json` obsahuje pouze jejich hashe.
Hesla jsou přenášena bez šifrování, port 8983 nesmí být dostupný z veřejné sítě.

## Datová úložiště

Data jsou uložena do adresáře `/var/solr/data` pro uživatele `8983:8983`.
Adresář `/var/solr` je v obrazu deklarován jako volume.

Adresář `/security` obsahuje `security.json` a sdílí jej init a hlavní kontejner.
Není potřeba jej uchovávat, v Kubernetes stačí `emptyDir`.
Hlavní kontejner jej má mít připojený pouze pro čtení.

## Logování

Používá se výchozí [konfigurace logování](https://solr.apache.org/guide/solr/latest/deployment-guide/configuring-logging.html) Solr.
Logy jsou zapisovány na standardní výstup a do adresáře `/var/solr/logs` s rotací po 10 souborech o maximální velikosti 32 MB.

## Porty

- 8983

## Vstupní body

- `opt/nkd/nkd-entrypoint-init.sh` - init kontejner: vytvoří `/security/security.json` a skončí.
- `opt/nkd/nkd-entrypoint.sh` - hlavní kontejner (výchozí): vytvoří odkaz `/var/solr/data/security.json` na `/security/security.json`, pak spustí Solr.

Skripty v `/docker-entrypoint-initdb.d/` spouští obraz Solr automaticky před startem serveru.

- `20-sync-core.sh`
  Vytvoří chybějící jádra z `/opt/template`.
  Šablony obsahují `core.sha256` s hashem svého obsahu, který při sestavení obrazu spočítá `hash_template.sh`.
  Pokud se hash v jádře liší od hashe šablony, je konfigurace jádra nahrazena šablonou a data jsou ponechána.

- `50-allow-http-requests.sh`

- `60-disable-config-edit.sh`

## Poznámky pro vývoj

- [Solr’s Configuration Files](https://solr.apache.org/guide/solr/latest/configuration-guide/configuration-files.html#solrs-configuration-files).
- Změna schématu se projeví jen pro nově indexované dokumenty.
- Jádra `application`, `dataset` a `suggestion` používají `conf/stopwords.txt` při indexaci i dotazu a `conf/synonyms.txt` při dotazu.
  Soubory jsou zatím prázdné, stop slova a synonyma se doplňují do nich.
- Vlastní `log4j2.xml` musí být mimo `/var/solr`, jinak jej volume skryje, cestu lze nastavit proměnnou `LOG4J_PROPS`.
- Od verze 10 Solr ve výchozím stavu startuje v režimu SolrCloud, pro zachování současného režimu bude nutné použít `--user-managed`.
