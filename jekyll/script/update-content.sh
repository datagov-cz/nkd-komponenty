#!/bin/sh
set -e

# Webhook logs only standard output, so errors must go there too.
exec 2>&1

# Report a failed update with a single line, the previous build is still served.
on_exit() {
  status=$?
  # Remove the per-build copy of the Gemfile from the image, if any.
  if [ -n "${IMAGE_GEMFILE_DIR:-}" ]; then
    rm -rf "$IMAGE_GEMFILE_DIR"
  fi
  if [ $status -ne 0 ]; then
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

# Use the Gemfile from the website repository, fall back to the one from the image.
if [ ! -f Gemfile ]; then
  echo "Warning: No Gemfile in the website repository, using the one from the image."
  # Use a fresh copy outside the website repository for each build,
  # so nothing is left behind that would be mistaken for the repository Gemfile.
  IMAGE_GEMFILE_DIR="$(mktemp -d)"
  cp /opt/jekyll/Gemfile /opt/jekyll/Gemfile.lock "$IMAGE_GEMFILE_DIR/"
  export BUNDLE_GEMFILE="$IMAGE_GEMFILE_DIR/Gemfile"
elif ! git ls-files --error-unmatch Gemfile.lock >/dev/null 2>&1; then
  # Start from the gem versions installed in the image,
  # so only gems missing from the image are resolved and installed.
  # A Gemfile.lock tracked by the website repository is kept as it is.
  cp /opt/jekyll/Gemfile.lock Gemfile.lock
fi

# Gems from the image are in /opt/gems, gems missing from the image are installed to /data/gems.
# The directory is per Ruby version, because native extensions are built against it.
# Directories for other Ruby versions are removed.
GEMS_DIR="/data/gems/$(ruby -e 'print RUBY_VERSION')"
mkdir -p "$GEMS_DIR"
find /data/gems/ -mindepth 1 -maxdepth 1 ! -path "$GEMS_DIR" -exec rm -rf {} +
# Keep the gem path from the image, it includes gems from Debian packages, such as webrick.
export GEM_PATH="$GEMS_DIR:$(ruby -e 'print Gem.path.join(":")')"
export GEM_HOME="$GEMS_DIR"
export PATH="/opt/gems/bin:$PATH"

# Install missing gems.
bundle install --prefer-local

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
