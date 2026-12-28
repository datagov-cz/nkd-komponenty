#!/bin/sh
set -e

# Both variables are required.
: "${USER:?USER must be set to UID and GID of sshuser}"
: "${PASSWORD:?PASSWORD must be set}"

# The host key must be mounted, it is not part of the image.
HOST_KEY=/run/secrets/ssh-server/ssh_host_ed25519_key
if [ ! -s "$HOST_KEY" ]; then
  echo "Host key is missing or empty: $HOST_KEY" >&2
  exit 1
fi

# Remove default user ubuntu 1000:1000 first,
# we do not need it and it can collide with the sshuser user.
if id ubuntu >/dev/null 2>&1; then
  userdel ubuntu
fi

# Create the user only on the first start, the container may be restarted.
if ! id sshuser >/dev/null 2>&1; then
  groupadd --gid "$USER" sshuser
  useradd --gid sshuser --uid "$USER" --create-home sshuser
fi

# Always set the password, as it may have changed.
echo "sshuser:$PASSWORD" | chpasswd

# Copy the host key, as sshd refuses a private key readable by others
# and the permissions of the mounted file may not be under our control.
install -o root -g root -m 600 "$HOST_KEY" /etc/ssh/ssh_host_ed25519_key

# Start SSH server, exec so it receives signals as PID 1.
# Use '-e' to log to standard error, as there is no syslog in the container.
exec /usr/sbin/sshd -D -e
