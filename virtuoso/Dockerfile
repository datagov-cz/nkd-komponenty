FROM openlink/virtuoso-opensource-7:7.2.17

# Copy init scripts.
COPY --chmod=544 --chown=virtuoso:virtuoso ./initdb.d/ /initdb.d/

# Update ownership of /database directory.
RUN chown virtuoso:virtuoso /database

# But since version 7.2.17 the entrypoint executes virtuoso-t as
# $GOSU virtuoso virtuoso-t -f
# The idea is to privileges, which does not work when user is not root.
# We provide custom do nothing implementation.
COPY --chmod=755 ./usr/local/bin/nogosu /usr/local/bin/nogosu
ENV GOSU=/usr/local/bin/nogosu

# By default the image would use root, which we do not want.
USER virtuoso
