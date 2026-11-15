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

export default { escapeRequestUri };
