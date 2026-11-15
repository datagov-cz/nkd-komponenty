#!/bin/sh
#
# Rotate adapter logs in /data/log, keep the last 12 rotations.
# We do not use logrotate, as it needs chmod, which the data volume does not allow.
#

LOG_DIR=/data/log
KEEP=12
SUFFIX=$(date '+%Y-%m-%d')

echo "$(date '+%Y-%m-%d %H:%M:%S') Rotation started."
for LOG in "$LOG_DIR"/*.log; do
  # Do not rotate our own log, it is written to during the rotation.
  if [ "$LOG" = "$LOG_DIR/rotate-logs.log" ]; then
    continue
  fi
  # Skip missing or empty logs.
  if [ ! -s "$LOG" ]; then
    continue
  fi
  ARCHIVE="$LOG.$SUFFIX.gz"
  if [ -e "$ARCHIVE" ]; then
    echo "Skipping '$LOG', '$ARCHIVE' already exists."
    continue
  fi
  # Rename first, the next run of the job creates a new log file.
  mv "$LOG" "$LOG.$SUFFIX"
  # Compress using a redirect, so gzip does not try to copy file permissions.
  if gzip -c "$LOG.$SUFFIX" > "$ARCHIVE"; then
    rm -f "$LOG.$SUFFIX"
    echo "Rotated '$LOG' to '$ARCHIVE'."
  else
    echo "Can't compress '$LOG.$SUFFIX', keeping it uncompressed."
    rm -f "$ARCHIVE"
  fi
  # Remove the oldest archives.
  ls -1 "$LOG".*.gz | sort | head -n -$KEEP | xargs -r rm -f
done
echo "$(date '+%Y-%m-%d %H:%M:%S') Rotation finished."
