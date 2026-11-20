#!/bin/sh

# Content is created and built as www-data.
for dir in /data/ /data/site/ /data/website/; do
  if [ ! -d "$dir" ]; then
    mkdir "$dir"
    chown www-data:www-data "$dir"
  fi
done

# Mounted volumes must be writable by www-data.
for dir in /data/ /data/site/ /data/website/; do
  if ! su www-data -s /bin/sh -c "test -w $dir"; then
    echo "$0: $dir is not writable by www-data (uid 33)" >&2
    exit 1
  fi
done

# Prepare the repository, update-content.sh fetches and checks out the content.
# Works for an existing directory too.
if [ ! -d "/data/website/.git/" ]; then
  su www-data -s /bin/sh -c "cd /data/website/ &&
    git init --quiet &&
    git remote add origin https://github.com/$GITHUB_REPOSITORY.git"
fi

# Build the website.
if ! su www-data -s /bin/sh -c '/opt/jekyll/update-content.sh'; then
  echo "Initial build failed, serving the previous build if any."
fi

# Start webhook listener for GitHub push events.
echo "Watching remote '$GITHUB_REPOSITORY' branch '$GITHUB_BRANCH'."
su www-data -s /bin/sh -c 'webhook -hooks /etc/webhook/hooks.json -template -ip 127.0.0.1 -port 9000 -verbose' &

# Start nginx using the image entrypoint, it renders the configuration templates.
exec /docker-entrypoint.sh nginx -g 'daemon off;'
