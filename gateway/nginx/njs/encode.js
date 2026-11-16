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

export default { escapeRequestUri, escapeResourceIri };
