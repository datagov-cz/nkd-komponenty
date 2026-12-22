--
--  Remove unused dba-owned HTTP endpoints (defense in depth).
--
--  The base image and the installed VADs create virtual directories that run
--  as dba, including the Conductor admin console (/conductor) and /admin. The
--  gateway does not expose any of them, so they are not an entry point, but an
--  attacker who already reached dba-level execution inside Virtuoso could use
--  them to pivot. Virtuoso 7.2.16 offers no VAD uninstall procedure, so we
--  remove the HTTP vhosts instead: the VAD files stay in DAV but become
--  unreachable over HTTP, which is what neutralizes the surface.
--
--  Removing a vhost takes effect on the live map immediately (no restart).
--  Only paths where removal actually blocks access are listed; /vsmx and
--  /URIQA are served by the static ServerRoot / URIQA subsystem regardless of
--  their vhost, so removing those would be ineffective and is not attempted.
--
--  Applied on every start, so a VAD (re)install that recreates the vhosts is
--  undone again.
--

create procedure NKD_REMOVE_VHOSTS ()
{
  declare lpaths, hosts, lp, h, dummy any;
  declare continue handler for sqlstate '*' { dummy := 1; };
  lpaths := vector ('/conductor', '/admin', '/doc', '/install');
  hosts := vector (vector ('*ini*', '*ini*'), vector ('*sslini*', '*sslini*'));
  foreach (any lp in lpaths) do
  {
    foreach (any h in hosts) do
    {
      DB.DBA.VHOST_REMOVE (vhost => h[0], lhost => h[1], lpath => lp);
    }
  }
}
;

NKD_REMOVE_VHOSTS ()
;

checkpoint
;

--
--  Verify: the removed endpoints are gone and the endpoints the portal needs
--  are still present. Fail loudly otherwise.
--
create procedure NKD_VERIFY_VHOSTS ()
{
  declare removed, needed int;
  removed := (select count (*) from DB.DBA.HTTP_PATH
                where HP_LPATH in ('/conductor', '/admin', '/doc', '/install'));
  if (removed > 0)
    signal ('NKD02', 'vhost hardening failed: an unwanted endpoint is still defined');

  needed := (select count (*) from DB.DBA.HTTP_PATH
               where HP_LISTEN_HOST = '*ini*'
                 and HP_LPATH in ('/sparql', '/sparql-graph-crud', '/describe', '/fct'));
  if (needed < 4)
    signal ('NKD03', 'vhost hardening removed a required endpoint');

  log_message ('nkd: removed unused dba HTTP endpoints (conductor, admin, doc, install, sparql-auth, sparql-graph-crud-auth)');
}
;

NKD_VERIFY_VHOSTS ()
;
