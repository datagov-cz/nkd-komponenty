# SSH Server

Tato komponenta slouží pro zpřístupnění lokálního souborového systému skrze SSH.
Pro přihlášení je třeba použít uživatele `sshuser` a heslo, přihlášení jiných uživatelů není povoleno.

Klíč serveru (host key) není součástí obrazu, je třeba jej připojit jako soubor.

## Konfigurace

Obsah `.env` souboru:
```ini
# UID a GID uživatele sshuser, musí být číslo.
USER=
# Heslo uživatele sshuser.
PASSWORD=
```

Obě proměnné jsou povinné, bez nich se kontejner nespustí.

### Klíč serveru

Privátní klíč serveru typu Ed25519, bez hesla, musí být připojen jako soubor `/run/secrets/ssh-server/ssh_host_ed25519_key`.
Bez tohoto souboru se kontejner nespustí.
Klíč lze vygenerovat příkazem:
```shell
ssh-keygen -t ed25519 -N "" -C "nkd-ssh-server" -f ssh_host_ed25519_key
```

Klíč je načten při startu, po jeho změně je třeba kontejner restartovat.
Každé nasazení by mělo mít klíč, který se mezi restarty nemění, jinak klienti hlásí změnu identity serveru.
Otisk klíče pro ověření na straně klienta lze získat příkazem `ssh-keygen -lf ssh_host_ed25519_key.pub`.

### SSH server

Konfigurace SSH serveru je v adresáři `./sshd_config.d`.

## Datová úložiště

Komponenta sama neukládá data.

## Logování

Standardní chybový výstup.

## Porty

- 22

## Vstupní body

- `/opt/openssh-server/entrypoint.sh`
  Vytvoří uživatele `sshuser`, nastaví heslo, nainstaluje klíč serveru a spustí SSH server.

## Poznámky pro vývoj
