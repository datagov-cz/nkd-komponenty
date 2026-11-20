# Gateway

Vstupní brána pro portály `DATA_PORTAL_DOMAIN_NAME` a `OFN_PORTAL_DOMAIN_NAME`, postavená na nginx.
Gateway běží za Azure Front Door a předává požadavky dalším komponentám v clusteru.

## Konfigurace

Obsah `.env` souboru:
```ini
# Front Door ID profilu Azure Front Door.
AFD_ID=
# Doména datového portálu.
DATA_PORTAL_DOMAIN_NAME=data.gov.cz
# Doména portálu OFN.
OFN_PORTAL_DOMAIN_NAME=ofn.gov.cz
# DNS resolver server.
RESOLVER=kube-dns.kube-system.svc.cluster.local
```

Všechny proměnné jsou povinné, absence povinné proměnné zabrání spuštění.

## Datová úložiště

V souborovém systému se očekává poskytnutí souborů certifikátů:
- `/opt/ssl/ofn/tls.crt`
- `/opt/ssl/ofn/tls.key`
- `/opt/ssl/data/tls.crt`
- `/opt/ssl/data/tls.key`

Certifikáty musí být od veřejně důvěryhodné certifikační autority a obsahovat celý řetězec, jinak je Azure Front Door odmítne.

Cache odpovědí je v `/var/cache/nginx/global_cache/`.

## Logování

Access log se zapisuje na standardní výstup jako JSON.
Error log se zapisuje na standardní chybový výstup.

Pole `client_ip` obsahuje IP adresu klienta z hlavičky `X-Azure-SocketIP`.
Pole `request_id` se předává komponentám v hlavičce `X-Request-ID`.
Pole `afd_ref` obsahuje `X-Azure-Ref`, podle kterého lze požadavek najít v logu Azure Front Door.

## Porty

- `443`: HTTPS (HTTP/2) pro oba portály, portál se vybírá podle `server_name`.

## Vstupní body

## Poznámky pro vývoj

Při přidání nové proměnné prostředí do šablon v `nginx/templates/` je nutné ji doplnit do `entrypoint.d/05-check-environment.sh` a do sekce Konfigurace.
Šablony zpracovává `envsubst` při startu kontejneru, nevyplněná proměnná by v konfiguraci zůstala prázdná.
