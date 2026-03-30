# Troubleshooting

## Problem: Godot plugin appears in the list but does not enable

Check the addon path. It must be:

```text
res://addons/godot_mcp/
```

Not:

```text
res://addons/addons/godot_mcp/
res://addons/godot_mcp/godot_mcp/
```

## Problem: Codex does not seem to see Godot

Check:

1. `~/.codex/config.toml` contains the `mcp_servers.godot` entry
2. Codex was fully restarted
3. Godot is open with the correct project
4. The `Godot MCP` plugin is enabled

## Problem: MCP server starts but Codex shows no MCP resources

That can be expected.

This implementation exposes MCP tools, not MCP resources/templates.

## Problem: Godot does not connect to the server

Check:

- `GODOT_MCP_HOST`
- `GODOT_MCP_PORT`
- local firewall restrictions
- whether another process is already using the port

## Problem: Parse errors in addon scripts

Usually caused by:

- wrong folder nesting
- stale copies of old plugin files
- partially copied addon directory

Delete the broken copy and recopy only:

```text
addons/godot_mcp
```

## Problem: You changed projects

If you switch to a different Godot project, you must:

1. Copy the addon into that project
2. Enable the plugin in that project
3. Update `GODOT_PROJECT_PATH` if needed

## Problem: Want GitHub-ready upload

This repository is already arranged for that. Upload the whole `godot-mcp` folder as a standalone GitHub repo.
