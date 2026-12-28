#!/bin/sh
set -e

printf '%s\n' 'Starting h3rmt/alpine-tor'
printf 'Alpine version: %s\n' "$(cat /etc/alpine-release)"

# Report the executable version at startup so the installed Tor version is
# visible in container logs.
tor_version=$(tor --version | awk 'NR == 1 { print $3 }' | sed 's/[.]$//')
printf 'Tor version: %s\n' "$tor_version"
printf 'Lyrebird version: '
lyrebird -version


# Every TOR_<Option>=value environment variable becomes "<Option> value" in torrc.
apply_tor_env_options() {
  env | while IFS= read -r entry; do
    case "$entry" in
      TOR_*=*)
        name=${entry%%=*}
        option=${name#TOR_}
        case "$option" in
          ''|*[!A-Za-z0-9]*)
            echo "Ignoring $name: not a valid Tor option name"
            ;;
          *)
            echo "Setting $option from $name"
            printf '%s %s\n' "$option" "${entry#*=}" >> "$torrc_path"
            ;;
        esac
        ;;
    esac
  done
}

generate_tor_config() {
  rm -f "$torrc_path"
  echo "Log notice stdout" >> "$torrc_path"
  echo "DataDirectory /var/lib/tor" >> "$torrc_path"

  echo "ContactInfo $ContactInfo" >> "$torrc_path"
  echo "Nickname $Nickname" >> "$torrc_path"

  echo "Searching for environment variable 'mode'"
  # Set required values depending on set mode
  if [ "$mode" = "exit" ]
  then
    echo "Starting up as exit node (not tested...)"

    echo "ORPort $ORPort" >> "$torrc_path"
    echo "ExitRelay 1" >> "$torrc_path"
    echo "SocksPort 0" >> "$torrc_path"
  elif [ "$mode" = "middle" ]
  then
    echo "Starting up as middle / guard node"

    echo "ORPort $ORPort" >> "$torrc_path"
    echo "ExitRelay 0" >> "$torrc_path"
    echo "SocksPort 0" >> "$torrc_path"
  elif [ "$mode" = "bridge" ]
  then
    echo "Starting up as bridge node"

    echo "ORPort $ORPort" >> "$torrc_path"
    echo "BridgeRelay 1" >> "$torrc_path"
    echo "ExtORPort auto" >> "$torrc_path"
    echo "ServerTransportListenAddr obfs4 0.0.0.0:$PTPort" >> "$torrc_path"
    echo "ServerTransportPlugin obfs4 exec /usr/bin/lyrebird" >> "$torrc_path"
  else
    echo "No valid mode set. Please refer to the Readme.md on how to run. Exiting."
    exit 1
  fi
  # Listener ports keep their named variables.
  if [ -n "$DNSPort" ]; then
    echo "DNSPort $DNSPort" >> "$torrc_path"
  fi
  if [ -n "$MetricsPort" ]; then
    echo "MetricsPort 0.0.0.0:$MetricsPort" >> "$torrc_path"
  fi
  if [ -n "$MetricsPortPolicy" ]; then
    echo "MetricsPortPolicy $MetricsPortPolicy" >> "$torrc_path"
  fi

  apply_tor_env_options
}

torrc_path=/etc/tor/torrc
if [ -f "$torrc_path" ]; then
  echo "Using existing /etc/tor/torrc"
else
  # An arbitrary non-root UID cannot write under /etc. Keep generated config
  # private in /tmp for that case; root can generate under /etc and hand it to
  # the image's tor user before dropping privileges.
  if [ "$(id -u)" -ne 0 ]; then
    torrc_path=/tmp/torrc
  fi
  umask 077
  generate_tor_config
  if [ "$(id -u)" -eq 0 ]; then
    chown tor:tor "$torrc_path"
    chmod 600 "$torrc_path"
  fi
fi

# The image's default CMD uses /etc/tor/torrc. If generated config lives
# elsewhere, redirect that default command to the selected path.
if [ "$torrc_path" != /etc/tor/torrc ] \
  && [ "$#" -ge 3 ] \
  && [ "$1" = tor ] \
  && [ "$2" = -f ] \
  && [ "$3" = /etc/tor/torrc ]; then
  shift 3
  set -- tor -f "$torrc_path" "$@"
fi

# When the container is started as a non-root user (for example with Podman
# and --user UID:GID), that user already owns the bind-mounted directories.
# Keep that identity instead of attempting to switch to the image's tor user.
if [ "$(id -u)" -eq 0 ]; then
  # Docker starts the entrypoint as root and then drops to the image's tor
  # user. Set ownership and restrict access before dropping privileges.
  chown -R tor:tor /var/lib/tor /var/log/tor
  chmod -R u+rwX,go-rwx /var/lib/tor /var/log/tor
  exec setpriv --reuid=tor --regid=tor --init-groups "$@"
fi

# With Podman --user UID:GID, the bind mounts are already owned by the
# supplied user. Restrict access without attempting a chown as non-root.
chmod -R u+rwX,go-rwx /var/lib/tor /var/log/tor
exec "$@"
