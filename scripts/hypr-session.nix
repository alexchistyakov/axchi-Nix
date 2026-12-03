{ pkgs, browser, ignoredClasses }:

pkgs.writeShellScriptBin "hypr-session" ''
  export HYPR_SESSION_BROWSER="${browser}"
  export HYPR_SESSION_IGNORED_CLASSES=${pkgs.lib.escapeShellArg (builtins.toJSON ignoredClasses)}
  exec ${pkgs.nodejs}/bin/node ${./hypr-session}/hypr-session.mjs "$@"
''
