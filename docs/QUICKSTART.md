# Quick Start

This guide is for using Godot MCP with Codex.

## 1. Install the addon into your Godot project

Copy:

```text
addons/godot_mcp
```

into your Godot project so the result is:

```text
your-project/
  addons/
    godot_mcp/
      plugin.cfg
      plugin.gd
      command_router.gd
      websocket_bridge.gd
      commands/
```

## 2. Enable the plugin

Open the project in Godot and go to:

```text
Project Settings > Plugins
```

Enable `Godot MCP`.

## 3. Start Codex with a Godot MCP entry

Codex reads MCP servers from:

```text
~/.codex/config.toml
```

Add a `godot` server entry. A full example is in:

```text
examples/codex-config.toml
```

## 4. Restart Codex

After updating `~/.codex/config.toml`, fully restart Codex so it reloads MCP servers.

## 5. Keep Godot open

The Godot editor must stay open with the target project loaded and the plugin enabled.

## 6. Verify

If the MCP server starts correctly, Codex logs will usually show a line like:

```text
Listening for Godot plugin on ws://127.0.0.1:6505
```

When Godot connects, you should see:

```text
Godot editor connected to MCP bridge.
```
