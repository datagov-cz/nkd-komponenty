# SSH Server

Tato komponenta slouží pro zpřístupnění lokálního souborového systému skrze SSH.
Pro přihlášení je třeba použít uživatele `sshuser` a heslo, přihlášení jiných uživatelů není povoleno.

Klíče serveru jsou generovány při sestavení obrazu, a jsou tedy stejné pro všechny kontejnery.

## Konfigurace

Obsah `.env` souboru:
```ini
# UID a GID uživatele sshuser, musí být číslo.
USER=
# Heslo uživatele sshuser.
PASSWORD=
```

Obě proměnné jsou povinné, bez nich se kontejner nespustí.
Konfigurace SSH serveru je v adresáři `./sshd_config.d`.

## Datová úložiště

Komponenta sama neukládá data.

## Logování

Standardní chybový výstup.

## Porty

- 22

## Vstupní body

- `/opt/openssh-server/entrypoint.sh`
  Vytvoří uživatele `sshuser`, nastaví heslo a spustí SSH server.

## Poznámky pro vývoj
