# Fix plan for components

This plan comes from a read-only review of the `develop` branch.
Work through one component per step.
Each step ends with an updated README and a successful local image build.
Components are ordered by severity.

Checkbox legend:
- `[ ]` to do.
- `(decide)` marks a choice to make before the change.
- `(verify)` marks a suspected issue to confirm before fixing.

## 1. ldf

Bugs:
- [x] Reload can leave the server down.
  In `server.mjs:126` the close handler sets `state.reloading = true`; it should set `state.terminated = true`.
  When the child exits before the `unlink` callback runs, nothing restarts it and later reloads are ignored.
- [x] Exit with a non-zero code when the child dies from a signal.
  `process.exit(code)` with `code === null` exits 0, so an OOM kill is not restarted by an `on-failure` policy.
- [x] Warn on start when `RELOAD_TOKEN` is empty, so reload is unprotected (behaviour kept as is).
- [x] README: document that an empty `RELOAD_TOKEN` means reload has no authentication.
- [x] Handle SIGTERM and SIGINT in the main process: stop the child, then exit.
  Node as PID 1 ignores SIGTERM without a handler, so `docker stop` waits for SIGKILL.
- [x] Log the `unlink` error instead of always printing "has been removed".
- [x] Clean up `value == null || undefined` in `replaceTemplates`.

Repository:
- [x] Track `ldf/.dockerignore`.
  The local `.gitignore` rule `.*` hides it, so CI builds run without it.
  (decide) Force-add it, or adjust the ignore rule.

README:
- [x] Document the control API `GET /api/reload?token=...` and that reload deletes `/data/nkod.hdt.index.v1-1`.
- [x] List the ports explicitly: `LDF_PORT` (default 3000) and `PORT` (default 5000).
- [x] Document `LDF_RESTART_TIMEOUT` (milliseconds, default 60000) and that the application exits when ldf-server does not stop in time.
- [x] Write the `.env` comments in one language.

## 2. ssh-server

- [ ] Stop baking SSH host keys into the image.
  Remove the keys at build time and generate them on start with `ssh-keygen -A`, or mount them from a volume.
  (decide) Generated per container, or persisted in a volume so clients keep a stable fingerprint.
  (deferred) Proposal: keys in `/etc/ssh/host-keys` via `sshd_config.d/host-keys.conf`, provided in K8S by a Secret with `defaultMode: 0400`.
  The entrypoint generates temporary keys with a warning only when the directory is empty.
- [x] Fix the `PermitRootLogin` sed.
  The pattern matches inside the commented line, so the result stays commented.
  Prefer a drop-in file in `/etc/ssh/sshd_config.d/` over sed.
- [x] Move the base image from `ubuntu:25.10` (end of life) to `ubuntu:26.10`, install without recommends and clean apt lists.
- [x] Make the entrypoint safe on container restart: skip `userdel`, `addgroup` and `useradd` when already done.
  Also checks `USER` and `PASSWORD` and starts sshd with `exec`.
- [ ] (verify) `/run/sshd` exists when `sshd -D` starts.
- [ ] README: describe what to mount and where, for example the home directory of `sshuser`.

## 3. orchestrator

- [ ] Fix `synchronize-storage.sh` so one failure does not block all later runs.
  Use a fresh temporary directory (`mktemp -d`) with a `trap` cleanup.
- [ ] Make synchronization replace the storage content, so pipelines deleted upstream are removed.
- [ ] Create `/data/lp-etl/storage/` in `initialize-volumes.sh`.
- [ ] Use `curl -f` in both scripts so HTTP errors fail the job.
- [ ] Quote `$STORAGE_REPOSITORY_BRANCH` and `$STORAGE_REPOSITORY`.
- [ ] URL-encode the pipeline argument in `execute-pipeline.sh`.
- [ ] Install the crontab only once.
  (decide) Keep `/etc/cron.d/` (system format with user field) and drop the `crontab` call, or the reverse.
- [ ] Stop appending to `/etc/environment` on every restart.
- [ ] Send cron job output somewhere visible, for example the container's stdout.
- [ ] Update the pinned base image `ubuntu:noble-20250529`.

README:
- [ ] Rename `synchronize-lp-etl.sh` to `synchronize-storage.sh`.
- [ ] Replace "Spouštění adaptérů" (copied from adapter) with pipeline execution.
- [ ] Explain that the image crontab is empty and how to supply one, including its format.
- [ ] Fill in Logging and Ports.

## 4. adapter

- [ ] Install the crontab only once (same choice as orchestrator).
  Today the root crontab tries to run `nkd` as a command every two hours.
- [ ] Remove the duplicate entrypoint COPY in `Dockerfile` (lines 30 and 39), including the trailing slash variant.
- [ ] Stop appending to `/etc/environment` on every restart.
- [ ] (decide) Keep or remove the unused `/data/registration-manager/` directories in `initialize-volumes.sh`.
- [ ] (verify) isds-adapter reads `ISDS_URL`, `ISDS_LOGIN` and `ISDS_PASSWORD`, since `configuration.properties` leaves them empty.

README (rewrite the storage section):
- [ ] Correct the data paths to `/data/applications/`, `/data/applications-images/`, `/data/suggestions/`, `/data/allowed-publishers/content.trig` and `/data/registrations/{messages,attachments}`.
- [ ] Rename the entry point `isds.sh` to `registrations.sh`.
- [ ] Fix the certificates paragraph: the config uses `/opt/isds-adapter/certificates` and the repo has no `./certificates`.
- [ ] Remove the duplicated ms-adapter mode sentence.
- [ ] Fix the `MS_SUGGESTIONS_LIST` comment, which was copied from the applications list.
- [ ] (verify) Logs are JSON.

## 5. gateway

Routing:
- [ ] Make the `/slovníky/sparql-auth` and `/slovníky/sparql-graph-crud-auth` 404 blocks win over the `zdroj|slovník` regex.
  Use `^~`, or move them into regex locations placed before it.
- [ ] Fix the double slash for `/assets/design-system` in both templates.
  Use `location /assets/design-system/`, or adjust the `proxy_pass` URI.
- [ ] URL-encode `redirect-url` in `@caais_login_redirect`.
- [ ] Use `$DATA_PORTAL_DOMAIN_NAME` instead of hard-coded `data.gov.cz` in the `/fct` `sub_filter`.
- [ ] Add `proxy_set_header Accept-Encoding "";` where `sub_filter` is used.
- [ ] (verify) Encoding of `$uri` in the `/zdroj` `proxy_pass` query, for paths with spaces or `&`.

TLS and QUIC:
- [ ] (decide) Keep HTTP/3: add `reuseport` to one QUIC listener and send `Alt-Svc`, or drop the QUIC listeners.
- [ ] (decide) Remove `ssl_early_data on` from `nginx.conf`, or keep it consistent with the server block.
- [ ] Remove the duplicate `quic_retry`.
- [ ] (verify) OCSP stapling needs a resolver in the OFN server.

Operations:
- [ ] (decide) Resolve upstreams at runtime through variables in `proxy_pass`, so nginx starts without every upstream and follows IP changes.
- [ ] Replace `EXPOSE 80` with `443/tcp`, `443/udp` and `8080`.

README:
- [ ] Fill in Ports, Logging and Entry points.
- [ ] List the required upstream hostnames and the `/var/cache/nginx` cache.
- [ ] Note that port 8080 (status) must not be public.

## 6. jekyll

- [ ] Clone into `/data/website` when the directory exists but holds no git repository, for example an empty mounted volume or a failed first clone.
- [ ] Make sure `www-data` can write to `/data` when it is a mounted volume, at least for the lock file.
- [ ] (decide) Run `bundle exec jekyll build` with `BUNDLE_GEMFILE=/opt/jekyll/Gemfile`, so `Gemfile.lock` is enforced.
- [ ] (verify) A `'` in `GITHUB_SECRET` breaks `hooks.json`, because the `js` template escape produces `\'`.
- [ ] README: document the volume layout and ownership requirements.

## 7. virtuoso

- [ ] (decide) Restore `virtuoso.ini` in the Dockerfile with `VIRTUOSO_INI_FILE`, or delete the file.
  Commit 07913d6 removed its use, so the file is dead.
- [ ] README: fix the `MaxConstructTriples` claim to match the decision; the file says `1000000`, the README `100000`.
- [ ] README: document the full-text index rule from `55-enable-fulltext-index.sql`.
- [ ] README: fix the typo "dva" to "dav".

## 8. solr

- [ ] Avoid `set -euo pipefail` leaking into the parent shell, since `20-sync-core.sh` is sourced.
  Use a subshell, or set the options inside the function.
- [ ] Remove the unused `HASH_FILE` and `DATA_DIR`, and fix the `conf.sha256` comments to `core.sha256`.
- [ ] (verify) `log4j2.xml` in `/var/solr/` is not hidden when `/var/solr` is mounted as a volume.

README:
- [ ] List the cores and explain the template hash sync.
- [ ] Mention `SOLR_MODULES=analysis-extras` and that remote streaming is enabled, so Solr must stay internal.
- [ ] Update the stopwords and synonyms note, since three schemas already use them.

## 9. couchdb

- [ ] (verify) The entrypoint, running as `couchdb`, can write `local.d/docker.ini` next to the root-owned copied files.
- [ ] README: mention the `single_node` configuration.

## 10. Repository

- [ ] Root README: list the components with one line each, and describe image tagging (`main` gets date-sha, `develop` gets `latest`).
- [ ] (optional) Use consistent workflow names.
