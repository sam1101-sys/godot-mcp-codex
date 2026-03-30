# Godot MCP for Codex

[![Godot 4.6](https://img.shields.io/badge/Godot-4.6-478cbf?logo=godotengine&logoColor=white)](#)
[![Python 3.13](https://img.shields.io/badge/Python-3.13-3776ab?logo=python&logoColor=white)](#)
[![MCP](https://img.shields.io/badge/MCP-Codex%20Bridge-111111)](#)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

Codex-first Model Context Protocol bridge for controlling the Godot 4 editor through a local addon and WebSocket bridge.

This repository is structured so you can upload it directly to GitHub and use it as a Codex-focused setup guide and starter implementation.

## Highlights

- Codex-first setup using `~/.codex/config.toml`
- Godot addon that runs inside the editor
- Local Python MCP server with no external dependency requirement
- Practical scene, node, and script editing tools for AI-assisted game building

## What it is

- A Python stdio MCP server
- A Godot editor addon
- A WebSocket bridge between Codex and the running Godot editor
- A practical starter toolset for creating and editing Godot projects

## Current tool coverage

- Project inspection
- Scene open, save, and create
- Scene tree inspection
- Node add, delete, rename, and property update
- Script list, read, create, edit, and attach
- Run current scene and stop play mode

## Repository layout

- `server/`
  Codex-facing MCP server
- `addons/godot_mcp/`
  Godot plugin to install inside your Godot project
- `docs/`
  GitHub-friendly setup and troubleshooting guides
- `examples/`
  Example Codex config snippets

## Quick start

1. Copy `addons/godot_mcp` into your Godot project under `addons/`.
2. Open the project in Godot.
3. Enable `Godot MCP` in `Project Settings > Plugins`.
4. Add the MCP server to Codex config.
5. Restart Codex.

Detailed steps are in:

- [Quick Start](docs/QUICKSTART.md)
- [Codex Configuration](docs/CODEX_CONFIGURATION.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Troubleshooting](docs/TROUBLESHOOTING.md)

## Codex configuration

Codex reads MCP server configuration from `~/.codex/config.toml`.

Example:

```toml
[mcp_servers.godot]
command = "python3"
args = ["/absolute/path/to/godot-mcp/server/godot_mcp_server.py"]

[mcp_servers.godot.env]
GODOT_MCP_HOST = "127.0.0.1"
GODOT_MCP_PORT = "6505"
GODOT_BINARY = "/absolute/path/to/Godot_v4.6.1-stable_linux.x86_64"
GODOT_PROJECT_PATH = "/absolute/path/to/your-godot-project"
```

You can also copy the ready-made example from:

- [examples/codex-config.toml](examples/codex-config.toml)

## Notes

- This repository is intentionally Codex-first.
- The MCP server exposes tools, not MCP resources, so an empty `list_mcp_resources` result is expected.
- Godot must be open with the plugin enabled for Codex to operate on the project.

## Status

The implementation in this repository is a working starter, not a full clone of `godot-mcp-pro`.

It is designed for practical Codex-driven game building and can be extended as your workflow grows.

## Recommended GitHub metadata

Suggested repository name:

- `godot-mcp-codex`

Suggested short description:

- `Codex-first MCP bridge for controlling the Godot 4 editor through a local addon and WebSocket bridge.`
