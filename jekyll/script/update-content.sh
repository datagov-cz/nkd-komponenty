#!/bin/sh
set -e

# Webhook logs only standard output, so errors must go there too.
exec 2>&1

# Report a failed update with a single line, the previous build is still served.
on_exit() {
  if [ $? -ne 0 ]; then
    current="$(readlink /data/site/current || echo none)"
    # Remove the unfinished build, unless the site was already switched to it.
    if [ -n "${BUILD_DIR:-}" ] && [ "$BUILD_DIR" != "$current" ]; then
      rm -rf "$BUILD_DIR"
    fi
    echo "$(date '+%Y-%m-%d %H:%M:%S') Update failed, still serving: $current"
  fi
}
trap on_exit EXIT

# Allow only one build at a time, others wait for the lock.
exec 9>/data/update-content.lock
flock 9

# Get to the directory and update the content.
cd /data/website/
git fetch --all
git checkout --force origin/$GITHUB_BRANCH

# The build uses the gems from the image, see BUNDLE_GEMFILE in Dockerfile.
if ! cmp -s Gemfile "$BUNDLE_GEMFILE"; then
  echo "Warning: Gemfile in the website repository differs from the image, only gems from jekyll/Gemfile are available."
fi

# Build into a new directory, so the served site is never half written.
BUILD_DIR="/data/site/$(date '+%Y%m%d-%H%M%S')-$(git rev-parse --short HEAD)"

# We set RUBYOPT, to deal with
# incompatible character encodings: ASCII-8BIT and UTF-8 (Encoding::CompatibilityError)
export RUBYOPT="-E utf-8:utf-8"
bundle exec jekyll build --destination "$BUILD_DIR" $JEKYLL_BUILD_CONFIGURATION

# Switch the served site to the new build, rename is atomic.
ln -sfn "$BUILD_DIR" /data/site/current.tmp
mv -T /data/site/current.tmp /data/site/current

# Keep only the current and the previous build.
ls -1d /data/site/2* | sort | head -n -2 | xargs -r rm -rf

# We log the end to be sure we got here.
echo "$(date '+%Y-%m-%d %H:%M:%S') Update complete: $BUILD_DIR"
