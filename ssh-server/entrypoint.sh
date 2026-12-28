#!/bin/sh
set -e

: "${USER:?USER must be set to UID and GID of sshuser}"

# The host key must be mounted, it is not part of the image.
HOST_KEY=/run/secrets/ssh-server/ssh_host_ed25519_key
if [ ! -s "$HOST_KEY" ]; then
  echo "Host key is missing or empty: $HOST_KEY" >&2
  exit 1
fi

# Public keys allowed to log in as "sshuser".
AUTHORIZED_KEYS=/run/secrets/ssh-server/authorized_keys
if [ ! -s "$AUTHORIZED_KEYS" ]; then
  echo "Authorized keys are missing or empty: $AUTHORIZED_KEYS" >&2
  exit 1
fi

# Remove default user ubuntu 1000:1000 first,
# we do not need it and it can collide with the "sshuser" user.
if id ubuntu >/dev/null 2>&1; then
  userdel ubuntu
fi

# Create the user only on the first start, the container may be restarted.
if ! id sshuser >/dev/null 2>&1; then
  groupadd --gid "$USER" sshuser
  useradd --gid sshuser --uid "$USER" --create-home sshuser
fi

# Copy the host key, as sshd refuses a private key readable by others
# and the permissions of the mounted file may not be under our control.
install -o root -g root -m 600 "$HOST_KEY" /etc/ssh/ssh_host_ed25519_key

# Copy the authorized keys, as sshd refuses a file in a directory writable
# by others, which is the case for mounted Kubernetes secrets.
# The file must be readable by "sshuser", but not writable.
install -o root -g root -m 644 "$AUTHORIZED_KEYS" /etc/ssh/authorized_keys

# Start SSH server, exec so it receives signals as PID 1.
# Use '-e' to log to standard error, as there is no syslog in the container.
exec /usr/sbin/sshd -D -e
