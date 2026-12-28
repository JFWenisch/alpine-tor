# Alpine Tor

Run a Tor relay or bridge in a small Alpine Linux container.

The image:

- use Tini as PID 1
- log the installed Alpine, Tor, and Lyrebird versions at startup
- generate a Tor configuration from environment variables by default
- run Tor as an unprivileged user (the image's `tor` user by default).

When using Podman with `--user UID:GID`, make sure the mounted data directory is owned by that UID:GID on the host. The entrypoint keeps the supplied user instead of switching to the image's `tor` user, restricts mounted-file permissions to the owner, and does not attempt a non-root `chown`. When started as root, Docker mode changes the mounted directories to `tor:tor`, restricts their permissions to the owner, and then switches to the image's `tor` user.

## Quick start

Change the host-side ports and relay settings to suit your deployment. Relay ports must be published and reachable from the public internet.

### Tor relay

```yaml
services:
  middle:
    image: ghcr.io/h3rmt/alpine-tor:latest
    restart: unless-stopped
    environment:
      mode: middle
      ORPort: 9001
      ContactInfo: "email@domain"
      TOR_AccountingStart: "week 1 01:00"
      TOR_AccountingMax: "2 TBytes"
    volumes:
      - ./data:/var/lib/tor
    ports:
      - "9001:9001/tcp"
```

### Bridge

```yaml
services:
  bridge:
    image: ghcr.io/h3rmt/alpine-tor:latest
    restart: unless-stopped
    environment:
      mode: bridge
      ORPort: 9001
      PTPort: 8000
      ContactInfo: "your-contact-information"
      TOR_AccountingStart: "week 1 01:00"
      TOR_AccountingMax: "2 TBytes"
    volumes:
      - ./data:/var/lib/tor
    ports:
      - "9001:9001/tcp"
      - "8000:8000/tcp"
```

## Configuration

### Generated `torrc`

If `/etc/tor/torrc` does not exist when the container starts, the entrypoint
creates it using the environment variables listed below. The generated file
is recreated on each start.

### Custom `torrc`

To provide a complete custom configuration, mount a file at `/etc/tor/torrc`:

```yaml
services:
  tor:
    image: ghcr.io/h3rmt/alpine-tor:latest
    environment:
      mode: middle # ignored when a custom torrc is mounted
    volumes:
      - ./torrc:/etc/tor/torrc:ro
      - ./data:/var/lib/tor
    # Publish the ORPort, SOCKSPort, or other listener ports declared
    # by the mounted torrc as needed.
```

The entrypoint detects the existing file and leaves it unchanged. The file must be readable by the container's `tor` user, for example with mode `0644`.
Publish any listener ports declared by the custom file with Compose `ports:` entries; the example above intentionally does not publish any ports.

When a custom file is used, the generated-configuration environment variables are ignored.

## Supported modes

| Mode     | Generated configuration                   | Status    |
| -------- | ----------------------------------------- | --------- |
| `middle` | ORPort and non-exit relay                 | Supported |
| `bridge` | ORPort, bridge relay, and Lyrebird obfs4 transport | Supported |
| `exit`   | ORPort and exit relay                     | Untested  |

## Environment variables

### Relay and mode settings

| Variable      | Description                                                                 |
| ------------- | --------------------------------------------------------------------------- |
| `mode`        | `middle`, `bridge`, or `exit`. Required when generating a configuration.    |
| `ContactInfo` | Administrative contact information for the relay or bridge.                 |
| `Nickname`    | Tor nickname; 1–19 alphanumeric characters.                                 |
| `ORPort`      | Port advertised for Tor relay connections.                                  |
| `PTPort`      | Lyrebird obfs4 transport port; used by `bridge` mode.                       |

### Listener ports

| Variable      | Description                                                       |
| ------------- | ----------------------------------------------------------------- |
| `DNSPort`     | UDP port for anonymous DNS resolution.                            |
| `MetricsPort` | Optional native Tor metrics port. Needs `MetricsPortPolicy`.      |
| `MetricsPortPolicy` | Access policy for `MetricsPort`, for example `accept 10.42.0.0/16`. |

### Any other Tor option: `TOR_` prefix

Any environment variable named `TOR_<Option>` is written to the generated `torrc` as `<Option> <value>`. The prefix is removed, and the option name is kept as written.

```yaml
environment:
  TOR_MyFamily: "$AAAA...,$BBBB..."
  TOR_HiddenServiceDir: /var/lib/tor/hidden_service
  TOR_HiddenServicePort: "80 127.0.0.1:8080"
  TOR_ExitNodes: "{DE}"
  TOR_RelayBandwidthRate: "10 MBytes"
```

Notes:

- Each name can appear only once. Options that Tor accepts more than once, such as `HiddenServicePort`, can only be set once this way. Use a custom `torrc` for multiple values.
- Option names may contain letters and digits only. Other names are logged and skipped.
- Values are not logged, because some options hold secrets.
- Don't override `DataDirectory`. The keys in `/var/lib/tor` depend on it.

These settings correspond to Tor's server options. See the [Tor manual](https://man.archlinux.org/man/tor.1#SERVER_OPTIONS) for complete reference.
