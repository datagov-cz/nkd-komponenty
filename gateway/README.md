# Gateway

## Konfigurace

Obsah `.env` souboru:
```ini
# Front Door ID profilu Azure Front Door, viz stránka Overview profilu.
AFD_ID=
#
OFN_PORTAL_DOMAIN_NAME=ofn.gov.cz
DATA_PORTAL_DOMAIN_NAME=data.gov.cz
# DNS resolver server.
RESOLVER=
```

Všechny proměnné jsou povinné.
Pokud některá chybí, kontejner se nespustí (`/docker-entrypoint.d/05-check-environment.sh`).

## Datová úložiště

V souborovém systému se očekává existence souborů certifikátů:
- `/opt/ssl/ofn/tls.crt`
- `/opt/ssl/ofn/tls.key`
- `/opt/ssl/data/tls.crt`
- `/opt/ssl/data/tls.key`

## Logování

## Porty

## Vstupní body

## Poznámky pro vývoj

### Azure Front Door

Gateway je dostupná pouze přes Azure Front Door.
Front Door přidává ke každému požadavku, včetně health probe, hlavičku `X-Azure-FDID` s ID profilu.
Požadavky bez této hlavičky, nebo s jinou hodnotou než `AFD_ID`, gateway odmítne s kódem 403.
Kontrola je v `nginx/templates/front-door.conf.template` a v obou veřejných `server` blocích.
Health probe Front Door musí používat HTTPS, gateway HTTP neposlouchá.
