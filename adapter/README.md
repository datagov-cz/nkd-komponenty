# Adaptér na externí služby

Tato komponenta obsahuje následující adaptéry na externí služby:
- ms-adaptér -
  [Adaptér pro přístup ke službám skrze Microsoft Graph API](https://github.com/datagov-cz/ms-adapter/) je spouštěný ve dvou režimech.
  V prvním režimu stahuje seznamy (registrované aplikace, návrhy datových sad, povolené poskytovatele), ve druhém obsah adresáře (obrázky k aplikacím).
- isds-adaptér -
  [Adaptér pro stažení datových zpráv](https://github.com/datagov-cz/isds-adapter/).

## Konfigurace

Spouštění adaptérů zajišťuje Cron, jehož konfigurace je v souboru `./crontab`.
Adaptéry se spouští každé dvě hodiny, rotace logů probíhá první den v měsíci.

Konfigurace isds-adaptéru je uložena v `/opt/isds-adapter/configuration.properties`, zdrojový soubor je `./isds-adapter/configuration.properties`.
Přihlašovací údaje a URL jsou do konfigurace doplněny z proměnných prostředí `ISDS_*`.
Při každém spuštění jsou staženy zprávy za posledních 24 hodin s anotací pomocí (`ISDS_ANNOTATION_FILTER`), výchozí hodnota je `nkod` nebo `nkd`.
Pro HTTPS spojení isds-adaptér používá výchozí certifikáty Javy, žádné další certifikáty nejsou potřeba.

Obsah `.env` souboru:
```ini
# Konfigurace pro ms-adaptér popsaná v jeho dokumentaci.
MS_APPLICATION=
MS_TENANT=
MS_SECRET=

# Odpovídá argumentu "site" jak je popsán v dokumentaci k ms-adaptéru.
# Jedná se o stránku/skupiny s registracemi aplikací.
MS_SITE=

# Odpovídá argumentu "list" jak je popsán v dokumentaci k ms-adaptéru.
# Jedná se o list s registracemi aplikací.
MS_APPLICATIONS_LIST=

# Odpovídá argumentu "path" jak je popsán v dokumentaci k ms-adaptéru.
# Jedná se o cestu oddělenou pomocí znaku `/`.
# První část cesty je jméno knihovny, následují jména adresářů.
# Cesta vede do adresáře obrázků pro aplikace.
MS_APPLICATIONS_PATH=

# Odpovídá argumentu "list" jak je popsán v dokumentaci k ms-adaptéru.
# Jedná se o list s návrhy datových sad k otevření.
MS_SUGGESTIONS_LIST=

# Odpovídá argumentu "list" jak je popsán v dokumentaci k ms-adaptéru.
# Jedná se o list s poskytovateli.
MS_ALLOWED_PUBLISHERS_LIST=

# Konfigurace isds-adaptéru popsaná v jeho dokumentaci.
ISDS_LOGIN=
ISDS_PASSWORD=
ISDS_URL=
# Nepovinné, přepíše filtr anotací z konfigurace (výchozí "nkod, nkd").
ISDS_ANNOTATION_FILTER=
```

Všechny proměnné kromě `ISDS_ANNOTATION_FILTER` jsou povinné, bez nich se kontejner nespustí.

## Datová úložiště

Veškerá data jsou uložena v adresáři `/data/` následujícím způsobem:
- `/data/applications/content.trig` -
  Seznam registrovaných aplikací.
- `/data/applications-images/` -
  Obrázky k registrovaným aplikacím.
- `/data/suggestions/content.trig` -
  Seznam návrhů na zveřejnění datových sad.
- `/data/allowed-publishers/content.trig` -
  Seznam povolených poskytovatelů.
- `/data/registrations/messages/` a `/data/registrations/attachments/` -
  Datové zprávy a jejich přílohy, nastaveno v konfiguraci isds-adaptéru.
- `/data/registration-manager/messages/` a `/data/registration-manager/attachments/` -
  Adresáře pro komponentu nkd-registration-manager, která sdílí toto úložiště.
- `/data/log/` -
  Logy, viz níže.

Adresáře jsou vytvořeny při startu kontejneru.
Aplikace běží pod uživatelem `5987:5987`, pro kterého je třeba nastavit práva v datovém úložišti.

## Logování

Výstup každého adaptéru je zapisován do vlastního souboru v adresáři `/data/log/`, jeden JSON objekt na řádek.
Logy jsou rotovány skriptem `rotate-logs.sh` první den v měsíci, starší logy jsou komprimovány a ponecháno je posledních 12 (přibližně rok historie).
Výstup samotné rotace je zapisován do `/data/log/rotate-logs.log`, který se nerotuje.

## Porty

Tento image nevystavuje žádné porty.

## Vstupní body

- `/opt/adapter/applications-list.sh`
  Stáhne seznam aplikací.
- `/opt/adapter/applications-image.sh`
  Stáhne obrázky pro aplikace.
- `/opt/adapter/suggestions-list.sh`
  Stáhne seznam navržených datových sad pro zveřejnění.
- `/opt/adapter/allowed-publishers-list.sh`
  Stáhne seznam povolených poskytovatelů.
- `/opt/adapter/registrations.sh`
  Stáhne zprávy z ISDS.
- `/opt/adapter/rotate-logs.sh`
  Provede rotaci logů.

## Poznámky pro vývoj

- Úlohám spouštěným Cronem jsou předány pouze proměnné prostředí s prefixem `MS_` nebo `ISDS_` a proměnná `JAVA_HOME`.
  Při přidání nové proměnné s jiným jménem je třeba upravit filtr v `adapter-entrypoint.sh`.
