#!/bin/bash

# Allow the stream.body request parameter.
# LinkedPipes ETL l-solr plugin uses it to delete all documents before loading.
# Remote streaming (stream.url, stream.file) stays disabled, no client uses it.
# https://solr.apache.org/guide/solr/latest/indexing-guide/content-streams.html
export SOLR_ENABLE_STREAM_BODY=true
