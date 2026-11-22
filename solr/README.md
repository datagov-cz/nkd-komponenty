# Solr databáze

Solr v samostatném (user-managed) režimu s jádry pro vyhledávání.
Každé jádro odpovídá jednomu adresáři v `template/`.

## Konfigurace

Tato komponenta nevyžaduje žádnou konfiguraci.

Obraz nastavuje:

- `SOLR_MODULES=analysis-extras`, modul je potřebný pro `ICUCollationField` použité pro řazení v češtině a angličtině.
- `SOLR_ENABLE_STREAM_BODY` a `SOLR_ENABLE_REMOTE_STREAMING`, viz `50-allow-http-requests.sh`.
  Solr tak načítá data z URL uvedené v požadavku, proto musí být dostupný pouze uvnitř clusteru.

## Datová úložiště

Data jsou uložena do adresáře `/var/solr/data` pro uživatele `8983:8983`.
Adresář `/var/solr` je v obrazu deklarován jako volume.

## Logování

Používá se výchozí [konfigurace logování](https://solr.apache.org/guide/solr/latest/deployment-guide/configuring-logging.html) Solr.
Logy jsou zapisovány na standardní výstup a do adresáře `/var/solr/logs` s rotací po 10 souborech o maximální velikosti 32 MB.

## Porty

- 8983

## Vstupní body

Skripty v `/docker-entrypoint-initdb.d/` spouští obraz Solr automaticky před startem serveru.

- `20-sync-core.sh`
  Vytvoří chybějící jádra z `/opt/template`.
  Šablony obsahují `core.sha256` s hashem svého obsahu, který při sestavení obrazu spočítá `hash_template.sh`.
  Pokud se hash v jádře liší od hashe šablony, je konfigurace jádra nahrazena šablonou a data jsou ponechána.

- `50-allow-http-requests.sh`
  Povolí načítání dat z HTTP požadavků, viz Konfigurace.

## Poznámky pro vývoj

- [Solr’s Configuration Files](https://solr.apache.org/guide/solr/latest/configuration-guide/configuration-files.html#solrs-configuration-files).
- Změna schématu se projeví jen pro nově indexované dokumenty.
- Jádra `application`, `dataset` a `suggestion` používají `conf/stopwords.txt` při indexaci i dotazu a `conf/synonyms.txt` při dotazu.
  Soubory jsou zatím prázdné, stop slova a synonyma se doplňují do nich.
- Vlastní `log4j2.xml` musí být mimo `/var/solr`, jinak jej volume skryje, cestu lze nastavit proměnnou `LOG4J_PROPS`.
- Od verze 10 Solr ve výchozím stavu startuje v režimu SolrCloud, pro zachování současného režimu bude nutné použít `--user-managed`.
