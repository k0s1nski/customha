"""Herse : terminal SSH web servi par Ingress dans Home Assistant."""

from __future__ import annotations

import asyncio
import json
import logging
import os
import time
from pathlib import Path

import asyncssh
from aiohttp import WSMsgType, web

DATA_DIR = Path(os.environ.get("HERSE_DATA", "/data"))
OPTIONS_FILE = DATA_DIR / "options.json"
SSH_DIR = DATA_DIR / "ssh"
KEY_FILE = SSH_DIR / "id_ed25519"
KNOWN_HOSTS = SSH_DIR / "known_hosts"
STATIC_DIR = Path(__file__).parent / "static"
PORT = int(os.environ.get("HERSE_PORT", "8099"))
# Le superviseur HA est la seule source autorisée pour Ingress.
INGRESS_IP = "172.30.32.2"
DEV_MODE = os.environ.get("HERSE_DEV") == "1"

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
log = logging.getLogger("herse")


def load_hosts() -> list[dict]:
    try:
        options = json.loads(OPTIONS_FILE.read_text())
    except FileNotFoundError:
        return []
    return [h for h in options.get("hosts", []) if h.get("host")]


def ensure_key() -> asyncssh.SSHKey:
    SSH_DIR.mkdir(parents=True, exist_ok=True)
    if not KEY_FILE.exists():
        key = asyncssh.generate_private_key("ssh-ed25519", comment="herse@homeassistant")
        key.write_private_key(KEY_FILE)
        KEY_FILE.chmod(0o600)
        log.info("Nouvelle clé SSH créée")
    return asyncssh.read_private_key(KEY_FILE)


def host_pattern(host: str, port: int) -> str:
    return host if port == 22 else f"[{host}]:{port}"


def known_patterns() -> set[str]:
    if not KNOWN_HOSTS.exists():
        return set()
    return {
        line.split()[0]
        for line in KNOWN_HOSTS.read_text().splitlines()
        if line.strip() and not line.startswith("#")
    }


def forget_host(pattern: str) -> None:
    if not KNOWN_HOSTS.exists():
        return
    lines = [l for l in KNOWN_HOSTS.read_text().splitlines() if l.split()[:1] != [pattern]]
    KNOWN_HOSTS.write_text("\n".join(lines) + ("\n" if lines else ""))


async def ssh_connect(target: dict, key: asyncssh.SSHKey) -> asyncssh.SSHClientConnection:
    """Connexion avec confiance à la première utilisation (TOFU) pour l'empreinte d'hôte."""
    host, port = target["host"], int(target.get("port", 22))
    pattern = host_pattern(host, port)
    common = dict(host=host, port=port, username=target["user"], client_keys=[key],
                  connect_timeout=10, keepalive_interval=30)
    if pattern in known_patterns():
        return await asyncssh.connect(known_hosts=str(KNOWN_HOSTS), **common)
    conn = await asyncssh.connect(known_hosts=None, **common)
    server_key = conn.get_server_host_key()
    if server_key is not None:
        with KNOWN_HOSTS.open("a") as f:
            f.write(f"{pattern} {server_key.export_public_key().decode().strip()}\n")
        log.info("Empreinte mémorisée pour %s", pattern)
    return conn


@web.middleware
async def ingress_only(request: web.Request, handler):
    if not DEV_MODE and request.remote != INGRESS_IP:
        raise web.HTTPForbidden()
    return await handler(request)


def ha_user(request: web.Request) -> str:
    return (request.headers.get("X-Remote-User-Display-Name")
            or request.headers.get("X-Remote-User-Name")
            or "inconnu")


async def index(request: web.Request) -> web.FileResponse:
    return web.FileResponse(STATIC_DIR / "index.html")


async def api_hosts(request: web.Request) -> web.Response:
    key: asyncssh.SSHKey = request.app["key"]
    known = known_patterns()
    hosts = [
        {"id": i, "name": h["name"], "label": f'{h["user"]}@{h["host"]}',
         "known": host_pattern(h["host"], int(h.get("port", 22))) in known}
        for i, h in enumerate(load_hosts())
    ]
    pub = key.export_public_key().decode().strip()
    return web.json_response({"hosts": hosts, "public_key": pub})


def get_target(request: web.Request) -> dict:
    hosts = load_hosts()
    try:
        return hosts[int(request.query.get("host", ""))]
    except (ValueError, IndexError):
        raise web.HTTPNotFound(text="Machine inconnue")


async def api_forget(request: web.Request) -> web.Response:
    target = get_target(request)
    forget_host(host_pattern(target["host"], int(target.get("port", 22))))
    log.info("%s a oublié l'empreinte de %s", ha_user(request), target["name"])
    return web.json_response({"ok": True})


async def ws_terminal(request: web.Request) -> web.WebSocketResponse:
    target = get_target(request)
    ws = web.WebSocketResponse(heartbeat=30)
    await ws.prepare(request)
    user, started = ha_user(request), time.monotonic()
    cols = int(request.query.get("cols", 80))
    rows = int(request.query.get("rows", 24))
    log.info("Connexion de %s vers %s (%s@%s)", user, target["name"], target["user"], target["host"])

    try:
        conn = await ssh_connect(target, request.app["key"])
    except asyncssh.HostKeyNotVerifiable:
        await ws.send_str(json.dumps({"type": "error", "message":
            "L'empreinte de la machine a changé. Vérifiez-la, puis utilisez « Oublier l'empreinte »."}))
        await ws.close()
        return ws
    except (OSError, asyncssh.Error) as err:
        await ws.send_str(json.dumps({"type": "error", "message": f"Connexion impossible : {err}"}))
        await ws.close()
        return ws

    async with conn:
        process = await conn.create_process(term_type="xterm-256color", term_size=(cols, rows),
                                            encoding=None)

        async def ssh_to_ws():
            while not process.stdout.at_eof():
                data = await process.stdout.read(65536)
                if data:
                    await ws.send_bytes(data)
            await ws.close()

        pump = asyncio.create_task(ssh_to_ws())
        try:
            async for msg in ws:
                if msg.type == WSMsgType.BINARY:
                    try:
                        process.stdin.write(msg.data)
                    except BrokenPipeError:
                        break
                elif msg.type == WSMsgType.TEXT:
                    event = json.loads(msg.data)
                    if event.get("type") == "resize" and not process.stdin.is_closing():
                        process.change_terminal_size(int(event["cols"]), int(event["rows"]))
                elif msg.type == WSMsgType.ERROR:
                    break
        finally:
            pump.cancel()
            process.close()

    log.info("Fin de session de %s vers %s (%d s)", user, target["name"], time.monotonic() - started)
    return ws


def make_app() -> web.Application:
    app = web.Application(middlewares=[ingress_only])
    app["key"] = ensure_key()
    app.router.add_get("/", index)
    app.router.add_get("/api/hosts", api_hosts)
    app.router.add_post("/api/forget", api_forget)
    app.router.add_get("/ws", ws_terminal)
    app.router.add_static("/static", STATIC_DIR)
    return app


if __name__ == "__main__":
    log.info("Herse démarre sur le port %d (%d machines)", PORT, len(load_hosts()))
    web.run_app(make_app(), port=PORT, print=None)
