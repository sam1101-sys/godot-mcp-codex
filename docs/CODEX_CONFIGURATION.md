# Codex Configuration

This repository is meant to be used with Codex via:

```text
~/.codex/config.toml
```

## Minimal config

```toml
[mcp_servers.godot]
command = "python3"
args = ["/absolute/path/to/godot-mcp/server/godot_mcp_server.py"]

[mcp_servers.godot.env]
GODOT_MCP_HOST = "127.0.0.1"
GODOT_MCP_PORT = "6505"
GODOT_BINARY = "/absolute/path/to/Godot_v4.6.1-stable_linux.x86_64"
GODOT_PROJECT_PATH = "/absolute/path/to/your-project"
```

## Meaning of variables

- `GODOT_MCP_HOST`
  Host for the local bridge
- `GODOT_MCP_PORT`
  Port used by the Godot addon to connect to the MCP server
- `GODOT_BINARY`
  Absolute path to the Godot executable
- `GODOT_PROJECT_PATH`
  Absolute path to the project you want Codex to control

## Recommended workflow

1. Open the target project in Godot.
2. Enable the `Godot MCP` plugin.
3. Start or restart Codex.
4. Ask Codex to inspect or build the game.

## Important note

This MCP implementation currently exposes tools, not resource listings. So if you only check `list_mcp_resources`, it may appear empty even when the MCP server itself is loaded correctly.
