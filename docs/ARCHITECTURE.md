# Architecture

## Overview

Godot MCP uses a two-part design:

1. Codex starts a local MCP stdio server
2. The Godot editor plugin connects back to that server over WebSocket

## Flow

```text
Codex
  -> MCP stdio
  -> godot_mcp_server.py
  -> WebSocket bridge
  -> Godot editor plugin
  -> Scene, node, script, and editor operations
```

## Why this design

- Codex speaks MCP over stdio well
- Godot editor scripting is easiest from inside the editor
- The plugin can safely own editor actions and scene mutations
- The server remains small and transport-focused

## Main components

### `server/godot_mcp_server.py`

- Registers MCP tools
- Accepts MCP stdio requests
- Hosts a local WebSocket server for the Godot addon
- Forwards structured tool calls to the Godot editor

### `addons/godot_mcp/plugin.gd`

- Entry point for the Godot addon
- Starts the router and bridge nodes

### `addons/godot_mcp/websocket_bridge.gd`

- Connects to the local MCP bridge over WebSocket
- Sends command results back as JSON-RPC responses

### `addons/godot_mcp/command_router.gd`

- Dispatches incoming commands to command modules

### `addons/godot_mcp/commands/*`

- Implements editor-facing operations such as:
  - project inspection
  - scene open/save/create
  - node editing
  - script creation and editing

## Important note

This implementation currently focuses on MCP tools, not MCP resources. That is why `list_mcp_resources` may return nothing even when the server is active.
