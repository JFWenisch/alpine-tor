# Helm Chart

This directory contains the Helm chart for deploying `alpine-tor` to Kubernetes.

Chart path from the repository root:

```bash
./charts
```

## What The Chart Does

The chart deploys the same container image as the root repository and supports the same four modes:

- `proxy`
- `middle`
- `bridge`
- `exit`

It also creates:

- a `ServiceAccount`
- a `PersistentVolumeClaim`
- a `Service`
- a `Deployment`

The claim uses the cluster's default storage class unless you set `persistence.storageClass`.

## Quickstart

Render the chart:

```bash
helm template alpine-tor ./charts
```

Install a proxy:

```bash
helm install alpine-tor-proxy ./charts --set mode=proxy
```

Install a bridge:

```bash
helm install alpine-tor-bridge ./charts --set mode=bridge --set service.tororport=443 --set service.tortransportport=4444
```

## Mode-Specific Behavior

The chart only exposes the ports relevant to the selected mode.

### Proxy

- Exposes `service.torsocksport`
- Requires `mode=proxy`

Example:

```bash
helm install alpine-tor-proxy ./charts --set mode=proxy --set service.torsocksport=9050
```

### Middle

- Exposes `service.tororport`
- Requires `mode=middle`

Example:

```bash
helm install alpine-tor-middle ./charts --set mode=middle --set service.tororport=443
```

### Bridge

- Exposes `service.tororport`
- Exposes `service.tortransportport`
- Requires `mode=bridge`

Example:

```bash
helm install alpine-tor-bridge ./charts --set mode=bridge --set service.tororport=443 --set service.tortransportport=4444
```

### Exit

- Exposes `service.tororport`
- Optionally exposes `service.tordirport`
- Requires `mode=exit`

Example:

```bash
helm install alpine-tor-exit ./charts --set mode=exit --set service.tororport=443
```

Optional `DirPort` example:

```bash
helm install alpine-tor-exit ./charts --set mode=exit --set service.tororport=443 --set service.tordirport=8080 --set service.tordirfrontpage=/etc/tor/notice.html
```

## Important Values

### Image

```yaml
image.repository
image.tag
image.pullPolicy
```

The default is `ghcr.io/jfwenisch/alpine-tor`, tagged with the chart's `appVersion` (a Tor version). If your cluster needs credentials for the registry, set `imagePullSecrets`.

### Mode

```yaml
mode
```

### Persistence

```yaml
persistence.enabled
persistence.existingClaim
persistence.storageClass
persistence.size
```

The claim holds Tor's data directory, including the identity keys of relays and bridges. `helm uninstall` deletes a claim created by the chart, and depending on the storage class its data with it. To keep the identity independent of the release, create the claim yourself and set `persistence.existingClaim`. With `persistence.enabled=false` the identity is lost whenever the pod is removed.

### Service Ports

```yaml
service.type
service.annotations
service.tororport
service.tortransportport
service.torsocksport
service.tordirport
service.tordirfrontpage
```

### Relay Metadata

```yaml
service.torcontactinfo
service.tornickname
service.toraddress
service.tormyfamily
```

### Exit-Specific Options

```yaml
service.torexitpolicy
service.torreducedexitpolicy
service.exitnodes
```

### Additional Optional Values

```yaml
service.tordnsport
service.torhiddenservicedir
service.torhiddenserviceport
service.torpublishserverdescriptor
```

## Service Type

Unless you set `service.type`, the chart uses:

- `ClusterIP` in `proxy` mode. The SOCKS proxy has no authentication, so don't expose it to networks you don't trust. To use it from your machine, run `kubectl port-forward service/alpine-tor-proxy 9050:9050`.
- `LoadBalancer` in `middle`, `bridge` and `exit` mode, so that the relay is reachable on the ports it advertises. Without a load balancer implementation in your cluster, the service stays pending.

## NodePort Behavior

With `service.type=NodePort`, Kubernetes assigns node ports automatically. A relay advertises its own port, not the assigned one, so it is only reachable if the two match.

If you set:

```yaml
samenodeport: true
```

the chart uses the same port numbers for `nodePort` as for the service ports. That only works if those ports are inside your cluster's NodePort range, which is typically `30000-32767`.

Example:

```bash
helm install alpine-tor-bridge ./charts --set mode=bridge --set service.type=NodePort --set samenodeport=true --set service.tororport=30443 --set service.tortransportport=30444
```

## Caveats

- With persistence enabled, only one replica is possible, and upgrades stop the old pod before starting the new one.
- Bridge mode requires both ports to be externally reachable.
- For public relays and bridges, you should usually set `service.torcontactinfo` and `service.tornickname`.
- In NAT or load balancer environments, you may need `service.toraddress`.

## Upgrading From 1.x

Version 2.0.0 changes where the data is stored, the default image and the default service type. Chart 1.x kept the data in `/tmp` on the node and Tor restricted that directory's permissions.

1. If it is a relay or bridge, back up the identity first: copy the `keys` directory (and `pt_state` for bridges) out of `/tor` in the running pod.
2. Run `helm uninstall`, then `chmod 1777 /tmp` on the node that ran the pod.
3. Install the new chart and copy the backup into `/tor`, then restart the pod.

`mountpath` and `service.tordnslistenaddress` no longer exist and are ignored.

## Related Docs

- Root overview: [README.md](../README.md)
- Raw Kubernetes manifests: [manifests/README.md](../manifests/README.md)
