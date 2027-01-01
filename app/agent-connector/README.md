# Agent connector

Lets a person's own AI agent (Grok Bot, Claude Duet, Dots, or any other that accepts a remote MCP address) read what
they choose to share from the Atrium app, and ask for a reminder or a log entry. The agent can only ask: nothing
changes until the person allows it on their phone.

**Nobody runs this for you.** Atrium has no server. Without a connector the app sends nothing, and its Agents page is a
demo. Host this yourself, for you, your family or your study, and build the app with its address.

```
 phone (Atrium app)  ──►  your connector  ◄──  the agent
   shares a copy            keeps it 48 h        reads it, asks
   says yes or no
```

## What it keeps

- **One entry per phone:** the last shared copy, the agents connected, requests waiting and the last 100 events.
- **Only what is switched on** in the app under "What agents can see". Until an agent is connected, nothing.
- **For a short time:** the copy goes 48 hours after its last update, the whole entry 90 days after the phone's last
  call, and at once when the last agent is disconnected or the data is deleted in the app.
- **No keys:** the phone's secret and each agent's address are stored as SHA-256 only.
- **Readable by you:** whoever runs the server can read the copies on it. Tell the people who use yours.

Health readings are sensitive data. If others use your connector, the privacy law where they live (GDPR, India's DPDP
Act, and so on) applies to you.

## Host it

Choose one. All three run the same code, `src/connector.js`, which has no dependencies.

### A. Your own server, with Docker

You need a server with ports 80 and 443 open and a domain name pointing at it. Caddy gets the HTTPS certificate.

```
DOMAIN=agents.example.org docker compose up -d --build
curl https://agents.example.org/health        # {"ok":true}
```

### B. Cloudflare Workers

You need a Cloudflare account and Node 22.18 or newer. Each phone gets a Durable Object of its own.

```
cd cloudflare
npm install
npx cf dev                 # on this computer only, needs no account
npx cf deploy --dry-run    # checks everything, uploads nothing
npx cf auth login
npx cf deploy              # prints your public address
```

### C. Node, behind your own HTTPS proxy

```
PUBLIC_URL=https://agents.example.org TRUST_PROXY=1 DATA_DIR=/var/lib/atrium-connector node src/serve.js
```

| Setting | Default | |
|---|---|---|
| `PUBLIC_URL` | none | The address agents use. Must be https |
| `HOST`, `PORT` | `127.0.0.1`, `8790` | Where it listens |
| `DATA_DIR` | `./data` | One file per phone, readable by this user only |
| `MAX_PHONES` | `1000` | More phones are refused |
| `CALLS_PER_MINUTE` | `120` | For each caller's address |
| `TRUST_PROXY` | off | `1` behind your own proxy, so the limit sees the real caller. Never without one |

**Keep request logs off in your proxy.** An agent's address is its key, and it is in the URL. Caddy and the Cloudflare
settings here log nothing; nginx does unless you set `access_log off;`.

## Build the app with it

From `app/android-ios`:

```
flutter run --dart-define=ATRIUM_REAL_DATA=true --dart-define=ATRIUM_AGENT_SERVICE=https://agents.example.org
```

The same two settings go to `flutter build apk` and `flutter build ipa`. The app ignores an address that is not https,
except this computer (`127.0.0.1`, or `10.0.2.2` from the Android emulator) for development.

Then, in the app: Agents > Connect > Copy address, and paste it into the agent as a custom connector.

## Test

```
npm test
```

This runs the connector, the file store and the real server on a local port. The complete path has also been run with the official MCP
client as the agent, on Node, in Docker behind Caddy and in Cloudflare's local runtime, and from the app on an iPhone
simulator (30 December 2026). It has not been run on a public server, nor with Grok Bot, Claude Duet or Dots themselves.

## What the agent gets

| Tool | |
|---|---|
| `read_day` | The shared copy, with the time it was updated |
| `ask_reminder` | Asks to set a reminder. Waits for the person |
| `ask_log` | Asks to add a note, meal, medicine, symptom or drink. Waits for the person |

Wellness readings, not a medical measurement. Licence: Apache-2.0.
