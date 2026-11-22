# Národní Katalog Dat : Záchytný repositář komponent

Repositář obsahuje komponenty Národního katalogu dat, každá v samostatném adresáři s vlastním `README.md`.

## Komponenty

- [adapter](./adapter) - adaptéry na externí služby, například Microsoft Graph API.
- [couchdb](./couchdb) - databáze CouchDB v režimu jednoho uzlu.
- [gateway](./gateway) - vstupní brána portálů za Azure Front Door, postavená na nginx.
- [jekyll](./jekyll) - sestavení a servírování webových stránek z Git repositáře.
- [ldf](./ldf) - Linked Data Fragments server.
- [orchestrator](./orchestrator) - synchronizace a spouštění pipelines v LinkedPipes:ETL.
- [solr](./solr) - Solr s jádry pro vyhledávání.
- [ssh-server](./ssh-server) - přístup k souborovému systému přes SSH.
- [virtuoso](./virtuoso) - databáze Virtuoso pro RDF data.

## Docker obrazy

Obrazy sestavují GitHub Actions v `.github/workflows/`, pro každou komponentu jeden workflow.
Workflow se spustí při push do větve `main` nebo `develop`, který mění adresář komponenty nebo její workflow.
Obrazy jsou publikovány jako `ghcr.io/datagov-cz/nkd-{komponenta}`.

- `main` - tag `{RRRR-MM-DD}-{sha}`, například `2026-11-22-1a2b3c4`, pro produkční nasazení.
- `develop` - tag `latest`.
