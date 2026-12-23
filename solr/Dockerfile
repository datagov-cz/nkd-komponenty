# WARN Solr will start in SolrCloud mode by default in version 10,
#   and you will have to provide --user-managed if you want to
#   stay on the user-managed (aka. standalone) mode.
FROM solr:9.11.0

# Entry point files.
COPY --chown=solr:solr ./entrypoint/ /docker-entrypoint-initdb.d/

# Copy core definitions.
COPY --chown=solr:solr ./template/ /opt/template/

# The main entrypoints.
COPY --chmod=755 ./opt/nkd/nkd-entrypoint.sh ./opt/nkd/nkd-entrypoint-init.sh /opt/nkd/

# Directory for security.json, shared by the init and the main container.
# The base image runs as solr, which can not create it.
USER root
RUN mkdir -p /security && chown solr:solr /security && chmod 700 /security

# Change user.
USER solr

# Compute template hashes.
COPY --chown=solr:solr --chmod=544 ./hash_template.sh /opt/
RUN /opt/hash_template.sh

# https://solr.apache.org/guide/solr/latest/configuration-guide/solr-modules.html#installing-a-module
# Enable modules for language specific features.
ENV SOLR_MODULES="analysis-extras"

EXPOSE 8983

ENTRYPOINT ["/opt/nkd/nkd-entrypoint.sh"]
CMD ["solr-foreground"]
