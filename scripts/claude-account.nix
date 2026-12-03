{ pkgs, account }:

pkgs.writeShellScriptBin "claude-${account}" ''
  export CLAUDE_CONFIG_DIR="$HOME/.claude-${account}"
  mkdir -p "$CLAUDE_CONFIG_DIR"
  exec claude "$@"
''
