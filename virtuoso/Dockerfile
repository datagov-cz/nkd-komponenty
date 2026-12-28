FROM openlink/virtuoso-opensource-7:7.2.16

# Version 7.2.17 changed the virtuoso uid and gid from 1001 to 65532.
# Keep 1001, so existing database volumes stay readable.
# RUN groupmod -g 1001 virtuoso && usermod -u 1001 -g 1001 virtuoso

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

# The main entrypoints, scripts and configuration.
COPY --chmod=755 ./opt/nkd/nkd-entrypoint.sh ./opt/nkd/nkd-entrypoint-init.sh ./opt/nkd/apply-settings.sh /opt/nkd/
COPY --chmod=644 ./opt/nkd/common.sh ./opt/nkd/settings.ini /opt/nkd/

# Startup SQL applied on every start sits next to /initdb.d
# so the create-once and every-start scripts are a pair.
# 755 so the directory stays traversable; the .sql files are only read.
COPY --chmod=755 ./startup.d/ /startup.d/

# A new database is created from the image sample with our settings.
# The creation ini additionally carries "." in DirsAllowed.
# It is required to load each initdb.d script from ./autoexec.isql,
# without it the read is denied with FA003).
# As the settings.ini can omit "." we make sure it is add here.
# Keep this DirsAllowed list in sync with settings.ini.
RUN cp /opt/virtuoso-opensource/installer/virtuoso.ini.sample /opt/nkd/virtuoso.ini \
    && /opt/nkd/apply-settings.sh /opt/nkd/virtuoso.ini /opt/nkd/settings.ini \
    && inifile -f /opt/nkd/virtuoso.ini -s Parameters -k DirsAllowed -v "., ../vad, /usr/share/proj" \
    && chmod 644 /opt/nkd/virtuoso.ini
ENV VIRTUOSO_INI_FILE=/opt/nkd/virtuoso.ini

# Create a directory for logs.
RUN mkdir -p /data/logs/ && chown virtuoso:virtuoso /data/logs/

# By default the image would use root, which we do not want.
USER virtuoso

ENTRYPOINT ["/opt/nkd/nkd-entrypoint.sh"]
CMD ["start"]
