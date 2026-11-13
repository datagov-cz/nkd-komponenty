FROM ubuntu:26.10

# Update package list and install OpenSSH server.
RUN apt-get update && \
  apt-get install -y --no-install-recommends openssh-server && \
  rm -rf /var/lib/apt/lists/*

# Configure SSH server configuration.
COPY ./sshd_config.d/ /etc/ssh/sshd_config.d/

# Copy entrypoint
WORKDIR /opt/openssh-server
COPY ./entrypoint.sh ./
RUN chmod u+x ./entrypoint.sh

# Expose the SSH port
EXPOSE 22

# Start the SSH service
CMD ["/opt/openssh-server/entrypoint.sh"]
