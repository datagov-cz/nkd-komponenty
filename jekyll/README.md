# Jekyll

Komponenta sestavuje webové stránky pomocí Jekyll a servíruje je pomocí nginx.
Pro update obsahu webových stránek, je třeba nastavit Github hook na adresu `/api/on-github-push-data`.
Hook musí mít content type `application/json`, secret odpovídající `GITHUB_SECRET` a událost `push`.

Požadavky z Github přijímá [webhook](https://github.com/adnanh/webhook) na který požadavky přeposílá nginx.
Webhook ověřuje podpis `X-Hub-Signature-256`, typ události, větev a repositář.
Konfigurace je v souboru `./webhook/hooks.json`.

## Vstupní body

- `/jekyll-entrypoint.sh`
  Výchozí vstupní bod, inicializuje data, sestaví stránky a spustí webhook a nginx.
  Pokud do adresářů v `/data` nemůže zapisovat uživatel `www-data`, ukončí se s chybou.

- `/opt/jekyll/update-content.sh`
  Provede synchronizaci a sestavení webových stránek.
  Je voláno při startu a v reakci na oprávněný požadavek na `/api/on-github-push-data`.
  Současně běží nejvýše jedno sestavení, další čekají na jeho dokončení.

## Konfigurace

Obsah `.env` souboru:
```ini
# Výchozí branch.
GITHUB_BRANCH=main
# Název repositáře ve tvaru {team}/{repository}
GITHUB_REPOSITORY=datagov-cz/data.gov.cz
# Secret z Github konfigurace.
GITHUB_SECRET=
# Port pro nginx server.
PORT=80
# Konfigurace k předání příkazu "jekyll build".
JEKYLL_BUILD_CONFIGURATION=
```

## Datová úložiště

- `/data/website`
  Git repositář se zdrojovými kódy webových stránek.
  Při prvním startu je inicializován, a to i v prázdném adresáři, obsah stáhne první sestavení.
  Pro urychlení spuštění je vhodné ho připojit jako volume.

- `/data/site/{čas}-{commit}`
  Sestavené stránky, ponechána jsou poslední dvě sestavení.
  Odkaz `/data/site/current` ukazuje na poslední úspěšné sestavení a je přepnut až po jeho dokončení.
  Neúspěšné sestavení je smazáno a stránky se dál servírují z předchozího sestavení.

- `/data/gems/{verze Ruby}`
  Gemy, které vyžaduje `Gemfile` repositáře webových stránek a které chybí v image.
  Adresáře pro jiné verze Ruby jsou při sestavení smazány.
  Adresář lze kdykoliv smazat, chybějící gemy se při dalším sestavení znovu nainstalují.

- `/data/update-content.lock`
  Zámek, který zajišťuje, že současně běží nejvýše jedno sestavení.

Data jsou vlastněna uživatelem `www-data` (uid a gid 33).
Do adresářů `/data`, `/data/site` a `/data/website` musí mít `www-data` právo zápisu, jinak se kontejner nespustí.
V Kubernetes toho lze dosáhnout nastavením `fsGroup: 33` v `securityContext`.
Soubory uvnitř `/data/website` musí také patřit uživateli `www-data`, jinak selže git.

## Logování

Standardní výstup, včetně výstupu sestavení.
Neúspěšné sestavení končí řádkem `Update failed, still serving: {sestavení}`.

## Porty

Komponenta poslouchá na následujících portech:
- `{PORT}` - HTTP server.

## Poznámky pro vývoj

Gemy z `jekyll/Gemfile` a `jekyll/Gemfile.lock` jsou předinstalované v image adresáři `/opt/gems`, aby sestavení bylo rychlé.
Před každým sestavením je do repositáře webových stránek zkopírován `jekyll/Gemfile.lock`, pokud ho repositář sám neverzuje.
Bundler tak použije verze gemů z image a doinstaluje jen ty, které v image chybí.
Doinstalované gemy jsou uloženy v `/data/gems`, k jejich instalaci je potřeba přístup na https://rubygems.org.
Pokud repositář webových stránek používá gemy, které v image chybí, je vhodné je přidat do `jekyll/Gemfile` a znovu sestavit image.
