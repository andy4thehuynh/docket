# Sync Gateway setup (Mac mini)

This guide stands up Couchbase Sync Gateway next to your existing Couchbase
Server (already running in Docker on the Mac mini) and wires it to the
`docket` bucket so the Apple apps can sync. Every step says *why*, not just
*what*.

## Why Sync Gateway exists at all

Couchbase **Lite** (embedded in the app) and Couchbase **Server** speak
different protocols. Mobile clients never talk to Server directly; they
replicate with **Sync Gateway** over WebSockets. Sync Gateway adds the things
mobile needs that Server alone doesn't do:

- **Authentication** for app users (your Server RBAC users are admin-plane,
  not app users).
- **Access control via channels** — every document lives in one or more
  channels, and users are granted channels. This is how multi-user apps
  partition data. We're single-user, so we take the simplest sound setup
  (below), but the mechanism is worth understanding now because projects/areas
  sharing would build on it.
- **Revision bookkeeping** — replication checkpoints, conflict metadata, and
  delta handling between many intermittently-offline devices.

The TUI keeps writing straight to Server with the SDK; Sync Gateway *imports*
those writes (step 4) and fans them out to your devices. The Apple app talks
**only** to Sync Gateway.

```
TUI (Python SDK) ──────────────► Couchbase Server (docket bucket)
                                     ▲          │ import
Apple apps (Couchbase Lite) ◄──wss──►│Sync Gateway
                                     └──────────┘
```

## 0. Prerequisites

- Couchbase Server running in Docker with bucket `docket`, scope `data`,
  collections `tasks`, `projects`, `areas` (the TUI setup already created
  these).
- The Mac mini is on your tailnet.
- Pick a Sync Gateway version matching your Server (SGW 3.1+ required for
  scopes/collections; use the latest 3.x/4.x image).

## 1. Create a Server user for Sync Gateway

Sync Gateway needs its own Couchbase Server credentials — don't reuse your
admin login. In the Server web console (`http://mac-mini:8091`) →
**Security → Add User**:

- Username: `sync_gateway`
- Password: something strong
- Roles: **Sync Gateway** role on bucket `docket` (on older Server versions
  without that role: Bucket Full Access + Read-Only Admin on `docket`).

*Why:* least privilege, and it makes SGW's traffic identifiable in Server
logs.

## 2. Bootstrap configuration (3.x/4.x style)

Since 3.0, Sync Gateway splits config in two:

- a tiny **bootstrap** file — just enough to reach Server; and
- **database configs** stored *in* Couchbase Server, managed over the Admin
  REST API (port 4985). This is why you won't see the database defined in the
  file: it survives container rebuilds because it lives in the cluster.

Create `~/sync-gateway/config.json` on the Mac mini:

```json
{
  "bootstrap": {
    "server": "couchbase://couchbase-server",
    "username": "sync_gateway",
    "password": "REPLACE_ME",
    "use_tls_server": false
  },
  "api": {
    "public_interface": ":4984",
    "admin_interface": ":4985"
  },
  "logging": {
    "console": {
      "log_level": "info",
      "log_keys": ["HTTP", "Sync", "Import"]
    }
  }
}
```

*Why each piece:*

- `server` uses the **Docker network name** of your Couchbase container
  (`couchbase-server` here — adjust to yours). Inside a shared Docker network,
  containers reach each other by name, not `localhost`.
- `use_tls_server: false` because the hop is container-to-container on the
  same host. TLS matters on the *public* side, which Tailscale handles below.
- `admin_interface` on 4985 stays **unpublished/localhost-only** — it has
  admin power and no place on the network.
- The `Import` log key lets you watch TUI-written docs get picked up.

## 3. Run the container

```sh
docker run -d --name sync-gateway \
  --network <your-couchbase-docker-network> \
  -p 4984:4984 \
  -p 127.0.0.1:4985:4985 \
  -v ~/sync-gateway/config.json:/etc/sync_gateway/sync_gateway.json \
  couchbase/sync-gateway:latest \
  /etc/sync_gateway/sync_gateway.json
```

*Why:* `--network` must be the same Docker network as the Server container so
the bootstrap `server` hostname resolves. `-p 127.0.0.1:4985:4985` binds the
admin port to the Mac's loopback only — you can curl it from the Mac mini but
nothing else can reach it.

Check it came up:

```sh
docker logs sync-gateway | tail -20
curl -s http://localhost:4984/          # public root: version banner
```

## 4. Define the `docket` database (Admin REST)

Now map a Sync Gateway database named `docket` onto the bucket + scope +
collections. From the Mac mini:

```sh
curl -sS -X PUT 'http://localhost:4985/docket/' \
  -H 'Content-Type: application/json' \
  -d '{
    "bucket": "docket",
    "scopes": {
      "data": {
        "collections": {
          "tasks":    {},
          "projects": {},
          "areas":    {}
        }
      }
    },
    "import_docs": true,
    "enable_shared_bucket_access": true,
    "num_index_replicas": 0
  }'
```

*Why each piece:*

- The database name `docket` becomes the **URL path** clients use:
  `wss://…:4984/docket`.
- `scopes/collections` maps exactly the keyspaces the apps use. All three are
  mapped now — `projects` and `areas` are empty but replicating them from day
  one means zero server work when those features ship.
- `import_docs: true` + `enable_shared_bucket_access` is the magic that makes
  the **TUI and the apps see each other's writes**: documents written straight
  to the bucket by the Python SDK are imported by Sync Gateway (mobile
  metadata is kept in xattrs, so the docs themselves stay clean JSON).
- `num_index_replicas: 0` because this is a single-node dev cluster — there's
  no second node to hold an index replica, and leaving the default causes
  index-creation warnings.
- An empty collection config uses the **default sync function**. Fine for
  single-user (next step explains why).

Expect `{"ok": true}`-ish output; verify with
`curl -s http://localhost:4985/docket/ | jq`.

## 5. Create the app user, and how channels work here

```sh
curl -sS -X PUT 'http://localhost:4985/docket/_user/andy' \
  -H 'Content-Type: application/json' \
  -d '{
    "password": "REPLACE_ME",
    "collection_access": {
      "data": {
        "tasks":    {"admin_channels": ["*"]},
        "projects": {"admin_channels": ["*"]},
        "areas":    {"admin_channels": ["*"]}
      }
    }
  }'
```

*Why this shape:* every document in Sync Gateway belongs to zero or more
**channels**, assigned by the sync function; users only ever receive documents
from channels they've been granted. Our docs don't set any channel field and
the default sync function assigns none — which would normally mean *nobody*
gets them. The wildcard channel `*` means "all documents regardless of
channel", which is exactly right for a single-user, all-my-own-data setup.
When projects/areas sharing ever matters, the upgrade path is a real sync
function that routes docs into per-user or per-project channels — the client
apps wouldn't change at all.

These credentials (`andy` / the password) are what you'll enter in the app's
Settings screen. They are Sync Gateway app users — unrelated to Server RBAC.

## 6. Reach it over Tailscale with TLS (wss)

iOS blocks cleartext connections by default (App Transport Security), and you
want TLS anyway. The least-friction way to get a *valid* certificate — one
iOS will trust without any profile shenanigans — is Tailscale's built-in cert
support for your `ts.net` hostname:

```sh
tailscale serve --bg --https=4984 http://localhost:4984
tailscale serve status    # confirm the mapping
```

*Why:* `tailscale serve` terminates TLS with an automatically-provisioned
Let's Encrypt certificate for `mac-mini.<tailnet>.ts.net` and proxies to the
local port — WebSockets included. Sync Gateway itself keeps speaking plain
HTTP on localhost; Tailscale provides the encrypted, tailnet-only front door.

Your app URL is then:

```
wss://mac-mini.<tailnet>.ts.net:4984/docket
```

(Alternative if you don't want `serve`: connect with plain `ws://` inside the
tailnet. macOS will allow it; iOS requires an ATS exception in the app —
deliberately not shipped. Prefer wss.)

## 7. Verify end-to-end

```sh
# From any tailnet device — public port, authenticated as the app user:
curl -s -u andy:REPLACE_ME https://mac-mini.<tailnet>.ts.net:4984/docket/
```

You should get a JSON blob with `"db_name": "docket"` and `"state": "Online"`.
Then run the app (see `getting-started-apple.md`), enter the URL + user, and
watch `docker logs -f sync-gateway` while a task you create on the phone
appears — and create a task in the TUI and watch the `Import` log line carry
it the other way.

## Troubleshooting quick hits

| Symptom | Likely cause |
| --- | --- |
| App shows "rejected the username or password" | User created in the wrong database (`/docket/_user/`), or typo |
| App shows offline, curl works on the Mac | Tailscale down on the device, or URL uses the LAN name instead of `ts.net` |
| TUI tasks never appear on the phone | `import_docs`/`enable_shared_bucket_access` missing from the db config |
| `PUT /docket/` fails with bucket errors | SGW's Server user lacks the Sync Gateway role on the `docket` bucket |
| Cert errors on iOS | Connected with the bare hostname or IP instead of the `ts.net` name the cert was issued for |
