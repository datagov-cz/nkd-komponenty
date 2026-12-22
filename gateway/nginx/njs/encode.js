/**
 * Encode the original request URI to be used as a query parameter value.
 *
 * Used for the CAAIS login redirect, see data-portal.conf.template.
 * Without encoding the query of the original URI breaks the redirect URL:
 *   original URI: /správa-registrací/?a=1&b=2
 *                 sent by the browser as /spr%C3%A1va-registrac%C3%AD/?a=1&b=2
 *   not encoded:  /caais/login?redirect-url=/správa-registrací/?a=1&b=2
 *                 caais-middleware reads redirect-url as "/správa-registrací/?a=1",
 *                 "b=2" becomes a separate parameter and is lost after login.
 *   encoded:      /caais/login?redirect-url=%2Fspr%25C3%25A1va-registrac%25C3%25AD%2F%3Fa%3D1%26b%3D2
 *                 caais-middleware reads redirect-url as the original URI.
 */
function escapeRequestUri(request) {
  return encodeURIComponent(request.variables.request_uri);
}

/**
 * Encode the resource IRI to be used as the url parameter of Virtuoso describe.
 *
 * Used for /zdroj and /slovník, see data-portal.conf.template.
 * The domain is taken from the $data_portal_domain variable, which must be set.
 * nginx decodes the path in $uri, so without encoding special characters break the query:
 *   request:      /zdroj/a%26b
 *   $uri:         /zdroj/a&b
 *   not encoded:  /describe/?url=https://data.gov.cz/zdroj/a&b
 *                 Virtuoso reads url as "https://data.gov.cz/zdroj/a", "b" is lost.
 *   encoded:      /describe/?url=https%3A%2F%2Fdata.gov.cz%2Fzdroj%2Fa%26b
 *                 Virtuoso reads url as "https://data.gov.cz/zdroj/a&b".
 * A space in the path would even make the request to Virtuoso invalid.
 */
function escapeResourceIri(request) {
  const iri = "https://" + request.variables.data_portal_domain + request.variables.uri;
  return encodeURIComponent(iri);
}

/**
 * Guard for the Virtuoso /describe and /fct endpoints.
 *
 * description.vsp builds SPARQL by substituting the resource IRI into <%s> and
 * only escapes space and double quote, so a '>' or a tab in the url/g/uri/graph
 * parameter breaks out of the <IRI> and the injected SPARQL runs as the page's
 * user (dba). The faceted browser cannot be switched to a non-dba user (its
 * pages rely on dba name resolution), so we stop the breakout at the edge.
 *
 * Only the IRI parameters are inspected (url, g, uri, graph) plus the decoded
 * path, in both the query string and an urlencoded POST/PUT body. The facet
 * UI's own parameters (qxml, cmd, sid, ...) legitimately carry '<'/'>' and are
 * left untouched. On a disallowed character, or a malformed percent-escape,
 * the request is rejected with 400; otherwise it is passed to the upstream via
 * the internal @describe_upstream location.
 */
// Control characters, space, and the SPARQL-structural set.
const DESCRIBE_BAD = /[\x00-\x20<>"{}|^`\\%]/;
const DESCRIBE_IRI_PARAMS = ['url', 'g', 'uri', 'graph'];

function describeParamsClean(query) {
  if (!query) {
    return true;
  }
  const parts = query.split('&');
  for (let i = 0; i < parts.length; i++) {
    const eq = parts[i].indexOf('=');
    const rawKey = eq < 0 ? parts[i] : parts[i].substring(0, eq);
    const rawVal = eq < 0 ? '' : parts[i].substring(eq + 1);
    let key;
    try {
      key = decodeURIComponent(rawKey).toLowerCase();
    } catch (e) {
      return false;
    }
    if (DESCRIBE_IRI_PARAMS.indexOf(key) < 0) {
      continue;
    }
    let val;
    try {
      val = decodeURIComponent(rawVal.replace(/\+/g, ' '));
    } catch (e) {
      return false;
    }
    if (DESCRIBE_BAD.test(val)) {
      return false;
    }
  }
  return true;
}

function guardDescribe(request) {
  // request.uri is percent-decoded, i.e. the bytes handed to Virtuoso;
  // this covers the /describe/html/<iri> rewrite path too.
  if (DESCRIBE_BAD.test(request.uri)) {
    request.return(400);
    return;
  }
  if (!describeParamsClean(request.variables.args)) {
    request.return(400);
    return;
  }
  if (request.method === 'POST' || request.method === 'PUT') {
    // requestText is the buffered body; absent bodies are treated as clean.
    if (!describeParamsClean(request.requestText)) {
      request.return(400);
      return;
    }
  }
  request.internalRedirect('@describe_upstream');
}

export default { escapeRequestUri, escapeResourceIri, guardDescribe };
