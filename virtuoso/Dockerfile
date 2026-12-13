FROM openlink/virtuoso-opensource-7:7.2.17

# Version 7.2.17 changed the virtuoso uid and gid from 1001 to 65532.
# Keep 1001, so existing database volumes stay readable.
RUN groupmod -g 1001 virtuoso && usermod -u 1001 -g 1001 virtuoso

# Copy init scripts.
COPY --chmod=544 --chown=virtuoso:virtuoso ./initdb.d/ /initdb.d/

# Since 7.2.17 initdb.d and settings are owned by root with 700, the
# entrypoint running as virtuoso could not read the init scripts or
# write the generated passwords.
RUN chown virtuoso:virtuoso /database \
    /opt/virtuoso-opensource/initdb.d \
    /opt/virtuoso-opensource/settings

# Since version 7.2.17 the entrypoint executes virtuoso-t as
# $GOSU virtuoso virtuoso-t -f
# The idea is to privileges, which does not work when user is not root.
# We provide custom do nothing implementation.
COPY --chmod=755 ./usr/local/bin/nogosu /usr/local/bin/nogosu
ENV GOSU=/usr/local/bin/nogosu

# By default the image would use root, which we do not want.
USER virtuoso
