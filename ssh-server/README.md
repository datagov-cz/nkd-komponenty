# SSH Server

Tato komponenta slouží pro zpřístupnění lokálního souborového systému skrze SSH.
Pro přihlášení je třeba použít uživatele `sshuser` a SSH klíč, přihlášení heslem ani přihlášení jiných uživatelů není povoleno.

Klíč serveru (host key) ani veřejné klíče uživatelů nejsou součástí obrazu, je třeba je připojit jako soubory.

## Konfigurace

Obsah `.env` souboru:
```ini
# UID a GID uživatele sshuser, musí být číslo.
USER=
```

Proměnná je povinná, bez ní se kontejner nespustí.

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

### Klíče uživatelů

Veřejné klíče s povoleným přístupem musí být připojeny jako soubor `/run/secrets/ssh-server/authorized_keys`, jeden klíč na řádek.
Bez tohoto souboru se kontejner nespustí.
Dvojici klíčů si uživatel vygeneruje příkazem:
```shell
ssh-keygen -t ed25519 -f nkd_ssh_key
```

Do souboru `authorized_keys` patří obsah `nkd_ssh_key.pub`, privátní klíč `nkd_ssh_key` zůstává u uživatele.
Soubor je načten při startu, po přidání nebo odebrání klíče je třeba kontejner restartovat.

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
  Vytvoří uživatele `sshuser`, nainstaluje klíč serveru a klíče uživatelů a spustí SSH server.

## Poznámky pro vývoj
