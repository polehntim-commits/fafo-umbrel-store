# Changelog — fafo-erpnext

## 15.2.0: the scanner drop box is part of the app (2026-12-10, image still ships erpnext_mcp 0.466.0)

* New service `scan-sftp` in docker-compose.yml, from the SAME image as `server` (entrypoint /usr/local/bin/scan-sftp):
  SFTP on port 2222, one account `scanner` (password only), jailed to ${APP_DATA_DIR}/sites/scan_inbox, which
  erpnext_mcp's scan inbox sweeps every minute. Installs and updates with the app; no separate installer.
* State in ${APP_DATA_DIR}/scan-sftp (host keys, password hash). First start writes the password once to
  NEW-SCANNER-PASSWORD.txt there; delete scanner.hash and restart the app for a new one. The file names match the
  stand-alone installer's ~/scan-sftp/keys, so a box that ran it keeps its password and host key when they are copied.
* Relays, as data: ${APP_DATA_DIR}/scan-sftp/relays.conf lines `<2223-2225> <target>:<port>` pass a port through to
  another farm server's drop box over Tailscale (socat, TCP only; SSH, password and host key stay the target's).
  For a scanner on one site whose records live on a server at another site.
* Image: + openssh-server, openssl, socat (Debian); package host keys removed; user `scanner` (uid/gid 1000, locked
  until the service sets its hash). The `server` service never starts sshd.

## Base image v15.128.0: Frappe 15.130.0, ERPNext 15.128.0, HRMS 15.64.11 (2026-12, ships with erpnext_mcp 0.458.x)

The update the Desk announced on 2026-12-06. Meant to go out in the same build and deploy as erpnext_mcp 0.458.

| | was | now |
|---|---|---|
| Base image | `frappe/erpnext:v15.126.0@sha256:60d44e5e…` | `frappe/erpnext:v15.128.0@sha256:35e917f5…` (index digest, Docker Hub, pushed 2026-12-06) |
| Frappe | 15.127.1 | 15.130.0 (confirm in the build's version check) |
| ERPNext | 15.126.0 | 15.128.0 |
| HRMS | 15.64.9 | 15.64.11 |

What changes underneath erpnext_mcp (read from the upstream git history, v15.127.1..v15.130.0, v15.126.0..v15.128.0,
v15.64.9..v15.64.11):
* Frappe tightens permissions: submit / cancel / rename and whitelisted document methods check the STORED document;
  a list filter on a field above permlevel 0 needs read at that level; Prepared Reports open only for the user who
  made them (erpnext_mcp runs reports with ignore_prepared_report, so unaffected); `communication.email.make` refuses
  any non-System User, even from server code (mail_drafts._send runs as the approver; approvers and phone users are
  System Users); expressions in fetch_from / Notification / Webhook conditions may only read documents; DocType
  files are written only in developer mode; File URLs with `.` or empty path segments are refused.
* Frappe now requires Python 3.11+ (the image has 3.11.x) and fonttools >= 4.68.
* ERPNext applies Company User Permissions to nine doctypes that reach their company through a link (Activity Cost,
  Asset Maintenance Log, Asset Shift Allocation, Bank Guarantee, Packing Slip, Process Payment Reconciliation Log,
  Process Period Closing Voucher, Process Subscription, Project Update), and many more permission checks on
  whitelisted lookups (account details, company defaults, outstanding references, bank / cash account).
* HRMS: payroll advance recovery posts to the advance account; cancelled Salary Slips drop their unsent emails;
  expense claims use the plain bank/cash account lookup; shift sync uses yesterday's shift end.

Migrate runs data patches: Frappe 1 (`disable_default_website_signups`), ERPNext 5 (`restrict_customer_group_permissions`,
`restrict_employee_project_perms_to_select`, `recalculate_transferred_qty_of_work_orders_with_mixed_transfers`,
`encrypt_bank_plaid_access_token`, `drop_warehouse_serial_no_index_from_serial_and_batch_entry`), HRMS none. So, as
with v15.126.0, rolling back means the previous image AND the pre-upgrade database backup.

## Base image v15.126.0: Frappe 15.127.1, ERPNext 15.126.0, HRMS 15.64.9 (2026-11-22)

Security update, shipped together with erpnext_mcp 0.441.0 in one deploy (it superseded 0.440.0 the same day).

| | was | now |
|---|---|---|
| Base image | `frappe/erpnext:v15.123.0@sha256:ad1f5677…` | `frappe/erpnext:v15.126.0@sha256:60d44e5e…` |
| Frappe | 15.123.1 | 15.127.1 |
| ERPNext | 15.123.0 | 15.126.0 |
| HRMS | 15.64.5 | 15.64.9 |
| Python / Node | 3.11.17 / 22.23.3 | 3.11.18 / 22.23.5 |
| pypdf / Pillow (from Frappe) | 6.15.0 / 12.3.0 | 6.21.4 / 13.0.0 |

Fixes Frappe GHSA-vwqr-4mjv-ffrm (high 8.5, unauthorised email through Communication), the ERPNext advisories
fixed in 15.124.0–15.124.2 (worst: GHSA-64h3-xccr-q5jr 8.5, source documents through Payment Requests; two 7.7s
through print / portal views) and HRMS GHSA-m8m7-r43p-2jjf plus the API permission checks of 15.64.6–15.64.9.

Unlike 15.123, this migrate runs data patches (3 Frappe, ~25 ERPNext; HRMS none): Payment Schedule outstanding for
0 % terms, Material Request ordered / received qty, In Words print defaults, Address "Is Your Company Address"
permlevel, manufacturing and stock settings. Rolling back therefore means the previous image AND the pre-upgrade
database backup; the deploy file's ROLLBACK section has the commands.

Also pinned in the same layer: `shapely==2.2.0 h3==4.5.1 reportlab==5.1.0`. Unpinned, a base change re-ran the
layer and took whatever PyPI had (reportlab had already moved 4.x -> 5.1.0 in the 0.440.0 build).

Unchanged and re-checked: the `frappe` group fix and nvm `current` Node path still hold on this base; nginx
`stopasgroup` restart verified again.

Rehearsed on the Mac (test build with the private apps from local source; nothing on the servers), on the servers'
own path: a site at erpnext_mcp 0.437.0 on 15.123 upgraded to 0.441.0 on this image migrated in 33 s (28 upstream
patches + 2 of erpnext_mcp's; the bank hint field's Link -> Data patch works on 15.127.1); after `supervisorctl restart all` every program
RUNNING and Desk, ping, assets and the farmops health answered. erpnext_mcp's in-bench suite (0.440.0 and again 0.441.0):
no test fails on 15.127.1 that passed on 15.123.1 (315 tests; 9 failures / 41 errors are the scratch site's missing
company setup, 10 / 41 on the baseline). erpnext_mcp's standalone suite run INSIDE both images (real pypdf / Pillow / reportlab / segno): identical on
both bases (0.440.0: 19,507 tests; 0.441.0: 19,531) — the same 62 failing names (mostly test_governance_approvals / test_approval_links when run
in a full bench environment), so nothing attributable to the framework or the pypdf 6.21 / Pillow 13 change.

## Cached builds: the private apps are pinned by commit (2026-11-04)

Builds took 243–317 s because every one ran `--no-cache`. That flag was
there for a reason: the private apps' head was read by a `RUN` with a
secret mount, and BuildKit never keys a layer on a secret or a network
reply, so a cached build would have kept baking an old commit.

* Each private app's commit is now a required build arg —
  `ERPNEXT_MCP_SHA`, `FARM_I9_SHA`, `FARM_PRECISION_AG_SHA` (full 40-hex),
  read from GitHub by the deploy command right before the build. The arg
  is the cache key. The clone must land on exactly that commit, or the
  build fails (it also catches a push between "read the SHA" and "clone").
  The `/tmp/.<app>_head.json` build records are written from it.
* Layers are ordered slowest-and-stable first: apt, agriculture, hrms,
  the pip set, then one full `bench build --production` for those apps.
  farm_i9, farm_precision_ag and erpnext_mcp come last, followed by a
  small `bench build --apps erpnext_mcp,farm_i9,farm_precision_ag
  --production`. Frappe merges assets.json and relinks every app's assets,
  so this matches a full build. The private apps have no bundles or
  translations today.
* The standard build is cached and has no `--no-cache`. It runs on the
  existing `colima` (docker-driver) builder with `--provenance=false
  --sbom=false`, so the image lands in the daemon with no 7 GB tarball
  export and no attestation manifest. The clean rebuild (`--no-cache
  --pull`) stays as the monthly or base-image variant. The version gate
  before push is unchanged.
* The pip set (shapely, h3, reportlab) is unpinned and now cached. It
  picks up new releases on the clean rebuild, not on every build.

## farm_i9 and farm_precision_ag are private (2026-10-26)

Both repos went private, and the v0.341.0 build stopped at the
unauthenticated `ADD https://api.github.com/.../farm_precision_ag/commits/main`
(404). The version gate held, so nothing was pushed. Both apps now use the
erpnext_mcp recipe and the same BuildKit secret (`gh_token`). The token needs
Contents: Read-only on erpnext_mcp, farm_i9 and farm_precision_ag.

* The ADD cache-busters are replaced by an authenticated `curl` that keeps
  only the head sha (`/tmp/.<app>_head.json`).
* The clone is a plain `git clone ... --depth 1 --origin upstream`, with the
  token as a one-command `http.extraheader`. Remotes are reset to the plain
  URL, docs/tests are stripped, and the app is installed with
  `pip install -e --no-deps`, import-checked and added to `sites/apps.txt`.
* `bench get-app` is no longer used for these two apps. Its own install step
  had failed on every build, and the old `|| echo` hid it: each app's
  requirements.txt lists `frappe`, and uv cannot re-resolve Frappe's
  git-pinned pypika.
* No `|| echo` fallbacks. A failed clone, install or import fails the build.
  So does finding the token, raw or base64, under the app, `sites/` or
  `logs/`. A final check after erpnext_mcp also covers `/tmp`, `/root` and
  the git configs.
* `umbrel-app.yml` no longer links the two repos; they 404 for the public.
* The public agriculture and hrms fetches are unchanged.

Tested in `frappe/erpnext:v15.123.0`, with the two clone steps and the final
check copied verbatim from this Dockerfile, a fake token, and git pointed at
local copies:
* Both apps install and import, appear in apps.txt, keep the plain upstream
  URL and carry no extraheader.
* Three negative controls each fail the build: the token found in the tree,
  no secret passed, and GitHub refusing the clone.
* `docker build --check` is clean.

## Base image v15.123.0 (2026-10-18)

Security bump of the framework underneath every app in the image. No change
to the Umbrel app version or the compose file; the deploy is the usual image
pull + `bench migrate` + `supervisorctl restart all`.

| | was (OML, 2026-10-18) | now |
|---|---|---|
| Base image | `frappe/erpnext:v15.115.0` | `frappe/erpnext:v15.123.0@sha256:ad1f5677…` |
| Frappe | 15.113.4 | 15.123.1 |
| ERPNext | 15.115.0 | 15.123.0 |
| HRMS | 15.64.3 (version-15 HEAD at build time) | 15.64.5 (pinned tag, `HRMS_REF`) |
| Python / Node | 3.11.6 / 20.19.2 | 3.11.17 / 22.23.3 |

Closes the Frappe and ERPNext advisories published since 15.113.4 / 15.115.0,
including two criticals that are reachable by ANY logged-in account (every
FarmOps phone login is one): GHSA-9pp9-wgp9-3p3j (file-upload path traversal
to RCE, fixed 15.121.0) and GHSA-v38v-9h2p-hr8v (SQL injection to privilege
escalation, fixed ERPNext 15.121.0). None of the three apps adds a patch to
`patches.txt` across these ranges, so the migrate is schema sync only.

### Fixed — two things the new base image changed underneath us

* **No `frappe` group.** The v15.12x base images make the frappe user
  uid 1000 / gid 0(root) and drop the `frappe` group entirely, so every
  `chown frappe:frappe` (Dockerfile, entrypoint.sh, asset_floor.py) failed
  with "invalid group" — the asset-snapshot layer killed the build. The
  Dockerfile re-adds `frappe` at gid 1000, which is what every existing
  sites volume is already owned by.
* **Node moved 20.19.2 → 22.23.3.** supervisord.conf hard-coded the old
  node path, which left the realtime websocket FATAL with everything else
  healthy. It now runs nvm's `current` symlink, and the build fails if the
  base stops providing one.

### Fixed — `supervisorctl restart all` never restarted nginx (2026-10-18)

The base image's `nginx-entrypoint.sh` runs `nginx -g 'daemon off;'` without
`exec`, so supervisord's stop signal reached only the wrapper shell. After
every `supervisorctl restart all` (a step in every deploy) the old nginx master
survived holding :8080 and kept serving with its old config, while the
supervised `frontend` program crash-looped on "bind() to 0.0.0.0:8080 failed
(98: Address already in use)" every ~2 s, indefinitely. Same on the v15.115
image. `[program:frontend]` now has `stopasgroup=true` / `killasgroup=true`;
verified: two `restart all` cycles, frontend stays RUNNING, zero bind errors.
Found by the erp-backup kit's staged-upgrade test.

### Requires erpnext_mcp with the File-permission fix

Frappe 15.12x checks write permission on the parent document inside
`File.validate` (unless `flags.ignore_permissions`). erpnext_mcp's
`tools/files.py:insert_attachment` inserts without that flag after doing its
own parent check, so mobile attaches by users without Desk write on the
parent are refused. Build this image only with an erpnext_mcp that sets the
flag on that path.

### Rehearsed

Fresh site on the previous image → this image → `bench migrate` (exit 0,
~25 s on an empty site) → `supervisorctl restart all`: all nine programs
RUNNING, healthcheck healthy, Desk / assets / socket.io / farmops health 200,
and the bench suite for erpnext_mcp showed no new failures against the
previous image's baseline.

## 15.1.2

Self-healing for the two outages that hit a production Umbrel on 2026-07-26:
MariaDB grant host drift (500 on every request) and a stale asset manifest
(site renders as raw unstyled HTML). No schema change, no data migration.
Existing sites pick both fixes up on their next container restart.

---

### Fixed — asset manifest went stale after a container recreate

The site loaded but rendered as raw HTML with no CSS. Every existing defense
reported healthy throughout.

**Mechanism.** Compiled bundles do not live in the sites volume. They live in
the **image**, at `apps/<app>/<app>/public/dist/`, reached through per-app
symlinks:

```
sites/assets/erpnext -> /home/frappe/frappe-bench/apps/erpnext/erpnext/public
```

Frappe v15 content-hashes every bundle filename
(`erpnext.bundle.SLWNYXYQ.css`) and records the mapping in
`sites/assets/assets.json` — which **does** live in the bind-mounted volume,
and therefore survives a container recreate. So when the image is rebuilt,
`bench build` emits new hashes into the new image's `dist/` dirs while the
volume still holds the previous build's manifest. Every bundle URL in the
served HTML then points at a hash that no longer exists:

```
/assets/erpnext/dist/css/erpnext.bundle.SLWNYXYQ.css -> 404
```

**Why nothing caught it.** The asset canary — in both the entrypoint and the
watchdog — tested `assets.json` for presence and non-emptiness. A stale
manifest is present and non-empty. The per-app directory check that would
seem to help does not: `sites/assets/<app>` is a symlink into the image, so it
resolves fine even when every hash behind it is wrong.

**Two hypotheses investigated and ruled out**, both empirically:

- *Dockerfile app-bake ordering.* Already correct — the last `bench get-app`
  is at line 244, `bench build --production` at line 263, the snapshot copy at
  line 267.
- *Snapshot missing the new app's assets.* `agriculture`, `farm_i9`,
  `farm_precision_ag`, and `erpnext_mcp` ship **no** `public/` or `www/`
  directory. They have no frontend assets to build, so their absence from
  `sites/assets/` is correct and permanent — a per-app presence check would
  have been a false positive forever, and would still have missed this.

### Added — asset floor check (defense layer 1, widened)

New `build/asset_floor.py`, baked in as `/usr/local/bin/asset-floor` and
shared by the entrypoint and the watchdog. The check is now **referential
integrity, not presence**. A site passes when:

1. `assets.json` exists, is non-empty, and parses (subsumes the old canary).
2. Every `/assets/...` path it names resolves on disk — 46/46 on a healthy
   boot. `assets-rtl.json` too, when present.
3. Every app shipping `public/` or `www/` has its `sites/assets/` entry. Apps
   with no frontend assets are skipped rather than flagged.

Repair ladder, each step re-validated:

1. **Restore from the `/var/lib/frappe-assets/` snapshot** — a two-second
   `cp -a`. The snapshot came from the same image whose `dist/` dirs the
   manifest must match, so it is by construction the right one. It is
   validated *before* being trusted, so a broken snapshot can never overwrite
   a working tree.
2. **`bench build --production`** if the snapshot is missing or fails its own
   check. Rate-limited (`ASSET_BUILD_MIN_INTERVAL`, default 3600s) so a
   persistently broken tree cannot turn the 30s watchdog into a rebuild storm.
   On success the snapshot is re-taken, keeping the fast path available for
   the rest of the container's life.
3. Give up loudly with copy-pasteable manual repair steps.

The entrypoint runs it **twice** — before and after the app reconcile, since
`bench install-app` runs migrations that can touch the asset tree, and the
state that matters is the one supervisord is about to serve.

### Changed — asset watchdog now shares that checker

`asset_watchdog.sh` no longer implements its own canary test; it calls
`asset-floor` every 30s. It passes `--clear-cache`, which the entrypoint does
not need: Frappe caches the parsed manifest in Redis, so a mid-lifetime repair
does not take effect until that is dropped — this is exactly why the manual
fix needed `bench clear-cache` + `bench clear-website-cache`. At boot Redis
has not started yet and runs with persistence disabled, so the cache is
already empty. `--quiet-when-healthy` keeps the steady state silent.

### Notes

- `cp -a`, not `shutil.copytree` and not `cp -n`. `copytree(dirs_exist_ok=True,
  symlinks=True)` raises `FileExistsError` on every per-app symlink that
  already exists — measured: the restore aborted on all three and fell through
  to a full rebuild, turning a two-second repair into a five-to-ten-minute one.
  A no-clobber copy would leave the stale manifest in place and report success.
- A non-zero exit from `bench build --production` is reported but **not**
  treated as decisive. Observed in testing: it exited 1 on a translation
  complaint while still emitting a complete, correct tree. The ladder believes
  the post-build floor check instead.
- `HEALTHCHECK` was deliberately **not** extended to the floor check. It would
  report unhealthy for the entire 5-10 minutes a rebuild takes, and at
  30s × 3 retries Umbrel would restart the container mid-build every time.

---

### Added — `default_site` floor

The entrypoint now asserts `default_site` in `common_site_config.json` on every
boot, late on both boot paths (after the site is known to exist, so it can
never name a site `bench new-site` failed to create). The write is atomic —
temp file in the same directory, then `os.replace` — because a partial write to
`common_site_config.json` takes down the whole bench, not just this key.

**This is insurance, not a fix for anything currently broken**, and it is worth
being precise about what it does:

- It is **not** what serves HTTP. `supervisord.conf` already pins
  `FRAPPE_SITE_NAME_HEADER="frontend"`, so nginx sends
  `X-Frappe-Site-Name: frontend` on every proxied request and Frappe never
  consults the Host header or `default_site` for web traffic. Verified: with
  `Host: <tailnet-ip>`, `Host: umbrel.local:5300`, `Host: frontend` and
  `Host: totally-bogus.example`, `/api/method/ping` returns HTTP 200 in all
  four cases.
- `bench new-site --set-default` already writes it on first boot, so on a
  healthy install this block logs `default_site already 'frontend' — no change`
  and does nothing.
- What it protects is everything that does **not** go through nginx — `bench`
  invoked without `--site`, and tooling that resolves the site from the bench
  config — in the case where `common_site_config.json` is restored from a
  backup, hand-edited, or regenerated without the key.

A corrupt or unparseable `common_site_config.json` is reported and left
untouched rather than rewritten.

### Not a bug — `{"code": -32600, "message": "not found"}` from the MCP endpoint

Reported alongside the two outages above and investigated as a third. It is
neither a bug nor related to Host-header routing: it is `erpnext_mcp`'s
documented **ships-inert** behavior. `authorize()` raises
`AuthError("not found", http_status=404)` when the master switch is off or no
`auth_token` is configured, deliberately opaque so an unauthenticated prober
cannot tell "disabled" from "does not exist".

Reproduced exactly, and confirmed independent of the Host header — the same
`-32600 not found` comes back for `Host: <tailnet-ip>`, `Host: frontend` and
`Host: umbrel.local:5300` alike. After enabling the endpoint and generating a
token at `/app/erpnext-mcp-settings`, a full `initialize` handshake succeeds
over a bare-IP Host.

One gotcha worth knowing when connecting a client: present the token as
**`X-MCP-Token`**, not `Authorization: Bearer`. Frappe's own auth layer
inspects `Authorization` before any whitelisted method runs and routes a
`Bearer` value into its OAuth2 validator, so a correct token can arrive at the
MCP handler as nothing at all — observed here as a 401 from
`frappe.auth.validate_auth`, before `erpnext_mcp` ever sees the request.
`X-MCP-Token` is a header Frappe has no opinion about.

---

### Fixed — every request returned 500 after a container recreate

- Hit the same production Umbrel on 2026-07-26, right after the v0.4.0
  ERPNext MCP deploy, immediately before the asset outage above. The Frappe
  log showed:

  ```
  pymysql.err.OperationalError: (1045, "Access denied for user
  '_0123456789abcdef'@'10.21.0.24' (using password: YES)")
  ```

  This is **host** drift, not password drift — `sites/frontend/site_config.json`
  still held the correct `db_password`. `bench new-site` creates the site's
  MariaDB user pinned to whatever IP the server container happened to have at
  creation time (`'_0123456789abcdef'@'10.21.0.27'`). Docker allocates bridge
  IPs on a first-come basis, so any recreate — an app update, an Umbrel reboot,
  a compose edit — can bring the container up on a different address, and from
  that moment no grant matches the connecting host.

  Frappe ships no repair command for this; `bench set-mariadb-user-password`
  does not exist ("No such command"). The manual unblock was a hand-written
  `CREATE USER … @'%'` over `docker exec`, which had to be repeated after every
  recreate.

### Added

- **DB grant self-heal — defense layer 5.** New
  `build/db_grant_selfheal.py`, baked in as `/usr/local/bin/db-grant-selfheal`
  and invoked by `entrypoint.sh` on **every** boot, after MariaDB is up and
  before supervisord starts serving traffic. For each site under `sites/` it
  reads `db_name` / `db_user` / `db_password` from `site_config.json` and
  reconciles a host-independent grant using the root credentials compose
  already supplies (`DB_ROOT_PASS` = `${APP_SEED}`):

  ```sql
  CREATE USER IF NOT EXISTS `user`@'%' IDENTIFIED BY '<db_password>';
  ALTER  USER            `user`@'%' IDENTIFIED BY '<db_password>';
  GRANT ALL PRIVILEGES ON `db_name`.* TO `user`@'%';
  FLUSH PRIVILEGES;
  ```

  `@'%'` matches from any address, so the next IP reassignment is a non-event.
  The `ALTER USER` is not redundant: `CREATE USER IF NOT EXISTS` is a silent
  no-op when the row already exists, so it alone would not correct a password
  that has drifted away from `site_config.json`.

  It runs deliberately **before** the `.site-created` marker fast-path, since
  the drift only affects sites that already exist — on the first-boot path it
  would never fire for the case it was written for. First boot also gets a
  second pass right after `bench new-site`, so a brand-new site is pinned
  host-independent immediately rather than one restart later.

- **Per-site before/after login probe in the log.** The helper connects the way
  Frappe will, both before and after the regrant, and prints
  `already reachable` / `ACCESS DENIED (1045): …` / `HEALED` / `OK` per site —
  so `docker logs fafo-erpnext_server_1` shows whether anything was actually
  repaired rather than just that the code ran. Existing IP-pinned grant hosts
  are named explicitly when found.

- **`DB_GRANT_PRUNE_STALE=1`** (opt-in, off by default) drops the leftover
  IP-pinned user rows after a successful regrant. Off by default because those
  rows are inert and dropping them is the only irreversible thing the script
  could do; turn it on if `mysql.user` accumulates noise over many recreates.

- **`DB_SELFHEAL_ATTEMPTS`** (default 6) bounds the root-connection retry loop.
  Worst case adds ~80s to boot when the DB is genuinely unreachable, after
  which boot continues regardless.

### Notes on failure behavior

Every failure path is **loud and non-fatal** — the container always reaches
supervisord. A site with a broken grant still beats a container that will not
start.

- DB unreachable → retries `DB_SELFHEAL_ATTEMPTS` times, then logs the
  connection error and skips reconciliation.
- Wrong `DB_ROOT_PASS` → MySQL 1045 is reported immediately and **not**
  retried (it will not become right in 30s), naming `${APP_SEED}` as the
  source.
- Empty `DB_ROOT_PASS` → refuses to run, with the reason.
- Malformed `site_config.json` → names the file and the parse error, skips
  that site, and still heals the others.
- `db_name` / `db_user` outside `[A-Za-z0-9_$]` → refused rather than
  interpolated into DDL.
- Site whose database was never created → reported as MySQL 1049 after the
  regrant, since that is a genuinely broken state a human must resolve.

Written in Python against `pymysql` (already in the bench venv) rather than a
`mysql` heredoc so that passwords containing quotes or shell metacharacters are
escaped correctly, JSON parse errors are catchable and named, and 1045 can be
distinguished from "not up yet" — none of which a
`mysql … | grep -v Warning || true` pipeline can do.

## 15.1.1

First-boot credentials UX. No functional change to an existing site.

### Fixed

- **Umbrel credentials modal showed the literal string `$APP_PASSWORD`.**
  `umbrel-app.yml` used `defaultPassword: "$APP_PASSWORD"`, but umbreld
  does no variable substitution inside `umbrel-app.yml` — its manifest
  schema types that field as a plain optional string, so whatever is
  written there is displayed verbatim. `${APP_PASSWORD}` is only
  substituted in `docker-compose.yml`. Replaced with
  `deterministicPassword: true`, the field umbreld actually acts on: it
  derives and displays
  `HMAC-SHA256(<umbrel-seed>, "app-fafo-erpnext-seed-APP_PASSWORD")`,
  which is bit-for-bit the value `${APP_PASSWORD}` resolves to in our
  compose file and therefore exactly what lands in `ADMIN_PASS`. This is
  the mechanism every official Umbrel app with a login uses (pi-hole,
  nextcloud, photoprism, code-server, lndg, passky-server), supported
  since umbrelOS 0.4.8.

### Added

- **Credentials banner in the container log.** At the end of first boot
  the entrypoint prints a framed block with the URL, `Administrator`, and
  the actual password, plus recovery instructions. Visible forever via
  `docker logs fafo-erpnext_server_1`. This is the authoritative channel —
  it is emitted by the same shell invocation that ran
  `bench new-site --admin-password`, so it cannot drift from reality.
- **`sites/.admin-password-initial.txt`.** Fallback copy of the initial
  password, created mode `0600` (via `umask 077` in a subshell, so the
  file is never even momentarily world-readable) and owned by `frappe`.
  On the Umbrel host: `~/umbrel/app-data/fafo-erpnext/sites/`. Generated
  at runtime only; never committed to this repository.
- **Defensive Setup Wizard reset on first boot.** Clears
  `Installed Application.is_setup_complete` for `frappe` and `erpnext`
  (the flag Frappe v15's `frappe.is_setup_complete()` actually reads) plus
  the legacy `System Settings.setup_complete` mirror. `bench new-site`
  already leaves these at 0, so on a normal boot this is a no-op — it
  guards against a future bench/app release changing that default. Both
  writes soft-fail with a warning.

  Note: the prompt-suggested `bench set-config setup_complete 0` would
  have had no effect — there is no such `site_config.json` key in v15.
- **`fafo-erpnext/README.md`** with a "First-time login" section covering
  all four password channels, which one is authoritative and why, the
  `bench set-admin-password` fallback, and what the Setup Wizard does and
  does not do.
- **`fafo-erpnext/CHANGELOG.md`** (this file).
- SPDX-License-Identifier header on `build/entrypoint.sh`.

### Notes

- Every new entrypoint step is gated behind the existing
  `sites/.site-created` marker check. Upgrading an existing install does
  not re-create the site, reset a password, write the password file,
  print the banner, or touch Setup Wizard state.
- The ERPNext Setup Wizard's account step creates a *new* named `User`
  from the email/password entered; it does **not** re-key `Administrator`.
  `Administrator` keeps the boot password until changed explicitly. This
  is Frappe upstream behaviour, now documented in the README.

## 15.1.0

- Renamed the MariaDB sidecar `db` → `erpnext-db` to stop the network
  alias collision with `bankbridge-db` / `bucketlog-db` on the shared
  Umbrel Docker network. Host bind-mount path `${APP_DATA_DIR}/db` kept,
  so existing data survives the rename in place.
- `DB_HOST` now uses service-name DNS (`erpnext-db`) instead of the
  fully-qualified container name.
- Baked `polehntim/erpnext_mcp` v0.1.0 into the image; MCP endpoint ships
  inert until a bearer token is generated at `/app/erpnext-mcp-settings`.
- `PROXY_AUTH_ADD: "false"` on `app_proxy`.
