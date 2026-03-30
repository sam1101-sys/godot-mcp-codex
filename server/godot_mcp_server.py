#!/usr/bin/env python3
from __future__ import annotations

import argparse
import asyncio
import base64
import contextlib
import hashlib
import json
import logging
import os
import struct
import sys
from dataclasses import dataclass
from typing import Any


LOGGER = logging.getLogger("godot_mcp")
GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
JSON_RPC_VERSION = "2.0"
MCP_PROTOCOL_VERSION = "2024-11-05"


TOOLS: list[dict[str, Any]] = [
    {
        "name": "get_connection_status",
        "description": "Report whether the Godot editor plugin is connected to the MCP bridge.",
        "inputSchema": {"type": "object", "properties": {}, "additionalProperties": False},
    },
    {
        "name": "get_project_info",
        "description": "Get basic metadata about the open Godot project and editor state.",
        "inputSchema": {"type": "object", "properties": {}, "additionalProperties": False},
    },
    {
        "name": "get_filesystem_tree",
        "description": "List files under the project directory, optionally filtered by path prefix or extension.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "root": {"type": "string"},
                "extensions": {"type": "array", "items": {"type": "string"}},
                "max_depth": {"type": "integer", "minimum": 0},
            },
            "additionalProperties": False,
        },
    },
    {
        "name": "search_files",
        "description": "Search project files by path substring or glob-like fragment.",
        "inputSchema": {
            "type": "object",
            "properties": {"query": {"type": "string"}},
            "required": ["query"],
            "additionalProperties": False,
        },
    },
    {
        "name": "open_scene",
        "description": "Open a scene in the Godot editor.",
        "inputSchema": {
            "type": "object",
            "properties": {"path": {"type": "string"}},
            "required": ["path"],
            "additionalProperties": False,
        },
    },
    {
        "name": "save_scene",
        "description": "Save the currently edited scene to disk.",
        "inputSchema": {"type": "object", "properties": {}, "additionalProperties": False},
    },
    {
        "name": "create_scene",
        "description": "Create a new scene, optionally with a root node type and save path.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "path": {"type": "string"},
                "root_name": {"type": "string"},
                "root_type": {"type": "string"},
            },
            "required": ["path"],
            "additionalProperties": False,
        },
    },
    {
        "name": "get_scene_tree",
        "description": "Return the currently edited scene tree with node names, types, and paths.",
        "inputSchema": {"type": "object", "properties": {}, "additionalProperties": False},
    },
    {
        "name": "add_node",
        "description": "Add a node under a parent path in the current scene.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "parent_path": {"type": "string"},
                "node_type": {"type": "string"},
                "node_name": {"type": "string"},
                "properties": {"type": "object"},
            },
            "required": ["parent_path", "node_type", "node_name"],
            "additionalProperties": False,
        },
    },
    {
        "name": "delete_node",
        "description": "Delete a node from the current scene by node path.",
        "inputSchema": {
            "type": "object",
            "properties": {"node_path": {"type": "string"}},
            "required": ["node_path"],
            "additionalProperties": False,
        },
    },
    {
        "name": "rename_node",
        "description": "Rename a node in the current scene.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "node_path": {"type": "string"},
                "new_name": {"type": "string"},
            },
            "required": ["node_path", "new_name"],
            "additionalProperties": False,
        },
    },
    {
        "name": "update_property",
        "description": "Update a property on a node using a JSON-compatible or Godot-expression value.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "node_path": {"type": "string"},
                "property": {"type": "string"},
                "value": {},
            },
            "required": ["node_path", "property", "value"],
            "additionalProperties": False,
        },
    },
    {
        "name": "get_node_properties",
        "description": "Read the serializable properties of a node.",
        "inputSchema": {
            "type": "object",
            "properties": {"node_path": {"type": "string"}},
            "required": ["node_path"],
            "additionalProperties": False,
        },
    },
    {
        "name": "list_scripts",
        "description": "List script files in the project.",
        "inputSchema": {"type": "object", "properties": {}, "additionalProperties": False},
    },
    {
        "name": "read_script",
        "description": "Read a script file from the project.",
        "inputSchema": {
            "type": "object",
            "properties": {"path": {"type": "string"}},
            "required": ["path"],
            "additionalProperties": False,
        },
    },
    {
        "name": "create_script",
        "description": "Create a new GDScript file with an optional base type and template body.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "path": {"type": "string"},
                "base_type": {"type": "string"},
                "class_name": {"type": "string"},
                "body": {"type": "string"},
            },
            "required": ["path"],
            "additionalProperties": False,
        },
    },
    {
        "name": "edit_script",
        "description": "Replace text within an existing script file.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "path": {"type": "string"},
                "find": {"type": "string"},
                "replace": {"type": "string"},
            },
            "required": ["path", "find", "replace"],
            "additionalProperties": False,
        },
    },
    {
        "name": "attach_script",
        "description": "Attach a script resource to a node in the current scene.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "node_path": {"type": "string"},
                "script_path": {"type": "string"},
            },
            "required": ["node_path", "script_path"],
            "additionalProperties": False,
        },
    },
    {
        "name": "play_scene",
        "description": "Run the current scene from the editor.",
        "inputSchema": {"type": "object", "properties": {}, "additionalProperties": False},
    },
    {
        "name": "stop_scene",
        "description": "Stop the currently running scene.",
        "inputSchema": {"type": "object", "properties": {}, "additionalProperties": False},
    },
]


@dataclass
class PendingRequest:
    future: asyncio.Future[Any]
    method: str


class StdioProtocol:
    def __init__(self, bridge: "GodotBridge") -> None:
        self.bridge = bridge
        self._write_lock = asyncio.Lock()

    async def serve(self) -> None:
        loop = asyncio.get_running_loop()
        await loop.run_in_executor(None, self._read_loop, loop)

    def _read_loop(self, loop: asyncio.AbstractEventLoop) -> None:
        stream = sys.stdin.buffer
        while True:
            headers: dict[str, str] = {}
            while True:
                line = stream.readline()
                if not line:
                    loop.call_soon_threadsafe(self.bridge.request_shutdown)
                    return
                if line in (b"\r\n", b"\n"):
                    break
                key, _, value = line.decode("utf-8").partition(":")
                headers[key.strip().lower()] = value.strip()

            length = int(headers.get("content-length", "0"))
            if length <= 0:
                continue
            body = stream.read(length)
            if not body:
                loop.call_soon_threadsafe(self.bridge.request_shutdown)
                return
            message = json.loads(body.decode("utf-8"))
            asyncio.run_coroutine_threadsafe(self.handle_message(message), loop)

    async def handle_message(self, message: dict[str, Any]) -> None:
        method = message.get("method")
        if not method:
            return

        if "id" not in message:
            if method == "notifications/initialized":
                LOGGER.debug("Client initialized")
            return

        request_id = message["id"]
        params = message.get("params", {})

        try:
            if method == "initialize":
                result = {
                    "protocolVersion": MCP_PROTOCOL_VERSION,
                    "serverInfo": {"name": "godot-mcp", "version": "0.1.0"},
                    "capabilities": {"tools": {}},
                }
            elif method == "ping":
                result = {}
            elif method == "tools/list":
                result = {"tools": TOOLS}
            elif method == "tools/call":
                tool_name = params.get("name")
                arguments = params.get("arguments", {})
                result = await self._call_tool(tool_name, arguments)
            else:
                raise JsonRpcError(-32601, f"Unsupported MCP method: {method}")
            await self.send_result(request_id, result)
        except JsonRpcError as exc:
            await self.send_error(request_id, exc.code, exc.message, exc.data)
        except Exception as exc:  # noqa: BLE001
            LOGGER.exception("Unhandled stdio request failure")
            await self.send_error(request_id, -32603, str(exc))

    async def _call_tool(self, tool_name: str | None, arguments: dict[str, Any]) -> dict[str, Any]:
        if not tool_name:
            raise JsonRpcError(-32602, "Missing tool name")

        if tool_name == "get_connection_status":
            payload = self.bridge.connection_status()
        else:
            payload = await self.bridge.call_godot(tool_name, arguments)

        return {
            "content": [{"type": "text", "text": json.dumps(payload, indent=2)}],
            "structuredContent": payload,
        }

    async def send_result(self, request_id: Any, result: dict[str, Any]) -> None:
        await self._write({"jsonrpc": JSON_RPC_VERSION, "id": request_id, "result": result})

    async def send_error(
        self,
        request_id: Any,
        code: int,
        message: str,
        data: dict[str, Any] | None = None,
    ) -> None:
        error: dict[str, Any] = {"code": code, "message": message}
        if data is not None:
            error["data"] = data
        await self._write({"jsonrpc": JSON_RPC_VERSION, "id": request_id, "error": error})

    async def send_notification(self, method: str, params: dict[str, Any]) -> None:
        await self._write({"jsonrpc": JSON_RPC_VERSION, "method": method, "params": params})

    async def _write(self, payload: dict[str, Any]) -> None:
        body = json.dumps(payload, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
        header = f"Content-Length: {len(body)}\r\n\r\n".encode("ascii")
        async with self._write_lock:
            sys.stdout.buffer.write(header)
            sys.stdout.buffer.write(body)
            sys.stdout.buffer.flush()


class JsonRpcError(Exception):
    def __init__(self, code: int, message: str, data: dict[str, Any] | None = None) -> None:
        super().__init__(message)
        self.code = code
        self.message = message
        self.data = data


class WebSocketConnection:
    def __init__(self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
        self.reader = reader
        self.writer = writer
        self.peer = writer.get_extra_info("peername")
        self.closed = False

    async def recv_json(self) -> dict[str, Any] | None:
        payload = await self._read_frame()
        if payload is None:
            return None
        return json.loads(payload.decode("utf-8"))

    async def send_json(self, payload: dict[str, Any]) -> None:
        data = json.dumps(payload, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
        await self._write_frame(data)

    async def close(self) -> None:
        if self.closed:
            return
        self.closed = True
        try:
            self.writer.write(b"\x88\x00")
            await self.writer.drain()
        except Exception:  # noqa: BLE001
            pass
        self.writer.close()
        await self.writer.wait_closed()

    async def _read_frame(self) -> bytes | None:
        header = await self.reader.readexactly(2)
        first, second = header[0], header[1]
        opcode = first & 0x0F
        masked = bool(second & 0x80)
        length = second & 0x7F

        if opcode == 0x8:
            return None
        if opcode == 0x9:
            payload = await self._read_payload(length, masked)
            await self._write_frame(payload, opcode=0xA)
            return await self._read_frame()
        if opcode == 0xA:
            await self._read_payload(length, masked)
            return await self._read_frame()

        payload = await self._read_payload(length, masked)
        return payload

    async def _read_payload(self, length: int, masked: bool) -> bytes:
        if length == 126:
            length = struct.unpack("!H", await self.reader.readexactly(2))[0]
        elif length == 127:
            length = struct.unpack("!Q", await self.reader.readexactly(8))[0]

        mask_key = await self.reader.readexactly(4) if masked else b""
        payload = await self.reader.readexactly(length)
        if masked:
            payload = bytes(byte ^ mask_key[index % 4] for index, byte in enumerate(payload))
        return payload

    async def _write_frame(self, payload: bytes, opcode: int = 0x1) -> None:
        if len(payload) < 126:
            header = bytes([0x80 | opcode, len(payload)])
        elif len(payload) < (1 << 16):
            header = bytes([0x80 | opcode, 126]) + struct.pack("!H", len(payload))
        else:
            header = bytes([0x80 | opcode, 127]) + struct.pack("!Q", len(payload))
        self.writer.write(header + payload)
        await self.writer.drain()


class GodotBridge:
    def __init__(self, port: int, host: str = "127.0.0.1") -> None:
        self.port = port
        self.host = host
        self.server: asyncio.base_events.Server | None = None
        self.connection: WebSocketConnection | None = None
        self._connection_event = asyncio.Event()
        self._shutdown_event = asyncio.Event()
        self._pending: dict[str, PendingRequest] = {}
        self._next_id = 1
        self.stdio: StdioProtocol | None = None

    async def start(self) -> None:
        self.server = await asyncio.start_server(self._handle_client, self.host, self.port)
        sockets = self.server.sockets or []
        if sockets:
            LOGGER.info("Listening for Godot plugin on ws://%s:%d", self.host, self.port)

    def request_shutdown(self) -> None:
        self._shutdown_event.set()

    async def wait_for_shutdown(self) -> None:
        await self._shutdown_event.wait()

    def connection_status(self) -> dict[str, Any]:
        return {
            "connected": self.connection is not None and not self.connection.closed,
            "host": self.host,
            "port": self.port,
        }

    async def call_godot(self, method: str, params: dict[str, Any]) -> dict[str, Any]:
        if not self.connection:
            raise JsonRpcError(
                -32000,
                "Godot editor is not connected",
                {
                    "hint": "Open a Godot project, copy the addon into addons/godot_mcp, enable the plugin, and retry.",
                    "status": self.connection_status(),
                },
            )

        request_id = str(self._next_id)
        self._next_id += 1
        loop = asyncio.get_running_loop()
        future: asyncio.Future[Any] = loop.create_future()
        self._pending[request_id] = PendingRequest(future=future, method=method)
        await self.connection.send_json(
            {"jsonrpc": JSON_RPC_VERSION, "id": request_id, "method": method, "params": params}
        )
        try:
            response = await asyncio.wait_for(future, timeout=30)
        except TimeoutError as exc:
            self._pending.pop(request_id, None)
            raise JsonRpcError(-32001, f"Timed out waiting for Godot method {method}") from exc

        if "error" in response:
            error = response["error"]
            raise JsonRpcError(
                error.get("code", -32002),
                error.get("message", f"Godot method {method} failed"),
                error.get("data"),
            )
        return response.get("result", {})

    async def _handle_client(
        self,
        reader: asyncio.StreamReader,
        writer: asyncio.StreamWriter,
    ) -> None:
        try:
            await self._perform_handshake(reader, writer)
            connection = WebSocketConnection(reader, writer)
            if self.connection and not self.connection.closed:
                await self.connection.close()
            self.connection = connection
            self._connection_event.set()
            if self.stdio:
                await self.stdio.send_notification(
                    "notifications/message",
                    {"level": "info", "data": "Godot editor connected to MCP bridge."},
                )
            await self._client_loop(connection)
        except asyncio.IncompleteReadError:
            LOGGER.info("Godot plugin disconnected")
        finally:
            if self.connection and self.connection.writer is writer:
                self.connection = None
                self._connection_event.clear()
            for request_id, pending in list(self._pending.items()):
                if not pending.future.done():
                    pending.future.set_result(
                        {
                            "error": {
                                "code": -32003,
                                "message": f"Godot disconnected while running {pending.method}",
                            }
                        }
                    )
                self._pending.pop(request_id, None)
            writer.close()
            await writer.wait_closed()

    async def _client_loop(self, connection: WebSocketConnection) -> None:
        while True:
            message = await connection.recv_json()
            if message is None:
                return
            if "id" in message and ("result" in message or "error" in message):
                pending = self._pending.pop(str(message["id"]), None)
                if pending and not pending.future.done():
                    pending.future.set_result(message)

    async def _perform_handshake(
        self,
        reader: asyncio.StreamReader,
        writer: asyncio.StreamWriter,
    ) -> None:
        headers: dict[str, str] = {}
        request_line = (await reader.readline()).decode("utf-8").strip()
        if not request_line.startswith("GET "):
            raise JsonRpcError(-32010, "Invalid WebSocket handshake request")

        while True:
            line = (await reader.readline()).decode("utf-8")
            if line in ("\r\n", "\n", ""):
                break
            key, _, value = line.partition(":")
            headers[key.strip().lower()] = value.strip()

        ws_key = headers.get("sec-websocket-key")
        if not ws_key:
            raise JsonRpcError(-32011, "Missing Sec-WebSocket-Key")

        accept = base64.b64encode(hashlib.sha1((ws_key + GUID).encode("ascii")).digest()).decode("ascii")
        response = (
            "HTTP/1.1 101 Switching Protocols\r\n"
            "Upgrade: websocket\r\n"
            "Connection: Upgrade\r\n"
            f"Sec-WebSocket-Accept: {accept}\r\n\r\n"
        )
        writer.write(response.encode("ascii"))
        await writer.drain()

    async def close(self) -> None:
        if self.connection:
            await self.connection.close()
        if self.server:
            self.server.close()
            await self.server.wait_closed()


async def async_main() -> int:
    parser = argparse.ArgumentParser(description="Godot MCP bridge server")
    parser.add_argument("--host", default=os.environ.get("GODOT_MCP_HOST", "127.0.0.1"))
    parser.add_argument("--port", type=int, default=int(os.environ.get("GODOT_MCP_PORT", "6505")))
    parser.add_argument("--log-level", default=os.environ.get("GODOT_MCP_LOG_LEVEL", "INFO"))
    args = parser.parse_args()

    logging.basicConfig(level=getattr(logging, args.log_level.upper(), logging.INFO))

    bridge = GodotBridge(port=args.port, host=args.host)
    stdio = StdioProtocol(bridge)
    bridge.stdio = stdio

    await bridge.start()
    serve_task = asyncio.create_task(stdio.serve())
    try:
        await bridge.wait_for_shutdown()
    finally:
        serve_task.cancel()
        await bridge.close()
        with contextlib.suppress(asyncio.CancelledError):
            await serve_task
    return 0


def main() -> int:
    try:
        return asyncio.run(async_main())
    except KeyboardInterrupt:
        return 0


if __name__ == "__main__":
    raise SystemExit(main())
