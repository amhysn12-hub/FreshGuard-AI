"""Interactive Windows launcher. The API lifespan owns the monitoring worker."""
import asyncio
import ctypes
import http.client
import json
import msvcrt
import os
from pathlib import Path
import socket
import ssl
import sys
import threading
import time


def single_instance():
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    create = kernel.CreateMutexW
    create.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_wchar_p]
    create.restype = ctypes.c_void_p
    handle = create(None, False, r"Local\FreshGuard.SystemLauncher.v1")
    error = ctypes.get_last_error()
    if not handle:
        raise ctypes.WinError(error)
    # The process owns this handle until exit, including during shutdown.
    return error != 183


def listening(port):
    with socket.socket() as sock:
        sock.settimeout(1)
        return sock.connect_ex(("127.0.0.1", port)) == 0


def health(host, secure=False, identify=False):
    from lan_identity import ROOT, NAME
    conn = http.client.HTTPConnection(host, 8443 if secure else 8000, timeout=3)
    try:
        if secure:
            ctx = ssl.create_default_context(cafile=str(ROOT / "ca.pem"))
            conn.connect()
            conn.sock = ctx.wrap_socket(conn.sock, server_hostname=NAME)
        if identify:
            conn.request("GET", "/openapi.json")
            if json.load(conn.getresponse())["info"]["title"] != "Fresh Guard AI":
                return False
        conn.request("GET", "/health", headers={"Host": NAME if secure else host})
        response = conn.getresponse()
        return response.status == 200 and json.load(response) == {
            "status": "ok", "database": "connected"}
    except (OSError, ValueError, KeyError, TypeError, http.client.HTTPException):
        return False
    finally:
        conn.close()


def worker_active():
    from app.database.connection import engine
    with engine.connect() as conn:
        return conn.exec_driver_sql("""
            SELECT EXISTS (SELECT 1 FROM pg_locks
                WHERE locktype='advisory' AND granted AND classid=6006
                AND objid=hashtext(current_schema())::oid AND objsubid=2
                AND database=(SELECT oid FROM pg_database WHERE datname=current_database()))
        """).scalar_one()


def wait_for_q(stop):
    if not sys.stdin.isatty():
        if sys.stdin.readline().strip().lower() == "q":
            stop.set()
        return
    while not stop.is_set():
        if msvcrt.kbhit() and msvcrt.getwch().lower() == "q":
            stop.set()
        time.sleep(0.1)


async def gateway_loop(status):
    import lan_auto
    while True:
        status["ip"] = None
        try:
            config = await asyncio.to_thread(lan_auto.network)
            if config:
                status["ip"] = config[0]
                if await lan_auto.serve(*config):
                    continue
        except (OSError, ValueError, lan_auto.subprocess.SubprocessError) as exc:
            print("[WAIT] Wi-Fi:", type(exc).__name__)
        await asyncio.sleep(3)


async def run():
    if os.getenv("FG_TEST_SCHEMA") or os.getenv("PGOPTIONS"):
        raise RuntimeError("Start from the desktop outside a database test session.")
    import uvicorn
    import lan_auto
    from app.database.connection import check_database
    from app.main import app

    print("Checking PostgreSQL ...")
    if not await asyncio.to_thread(check_database):
        raise RuntimeError("PostgreSQL is unavailable.")
    ai = os.getenv("FG_AI_PYTHON") or Path(os.environ["LOCALAPPDATA"]) / "Programs/Python/Python312/python.exe"
    if not Path(ai).is_file():
        raise RuntimeError("AI Python environment missing.")
    lan_auto.verify_identity(lan_auto.ROOT, lan_auto.NAME)
    local = "127.0.0.1"
    existing_api = listening(8000)
    existing_gateway = listening(8443)
    if existing_api and not await asyncio.to_thread(health, local, False, True):
        raise RuntimeError("Port 8000 is busy or the existing API is unhealthy.")
    if existing_gateway and not await asyncio.to_thread(health, local, True):
        raise RuntimeError("Port 8443 is busy or the existing gateway is unhealthy.")
    stop = threading.Event()
    print("[OK] PostgreSQL connected")
    print("Backend:", "already running" if existing_api else "starting with AI Worker")
    print("Gateway:", "already running" if existing_gateway else "starting HTTPS discovery")
    print("Press Q to stop only services started here. Keep this window open.")
    threading.Thread(target=wait_for_q, args=(stop,), daemon=True).start()
    api = gateway = None
    status = {"ip": None}
    last = None
    try:
        if not existing_api:
            server = uvicorn.Server(uvicorn.Config(app, host=local, port=8000,
                access_log=False, log_level="warning", lifespan="on"))
            api = asyncio.create_task(server.serve())
        if not existing_gateway:
            gateway = asyncio.create_task(gateway_loop(status))
        while not stop.is_set():
            for task in (api, gateway):
                if task and task.done():
                    task.result()
                    raise RuntimeError("A service exited unexpectedly.")
            if existing_gateway:
                config = await asyncio.to_thread(lan_auto.network)
                status["ip"] = config[0] if config else None
            ip = status["ip"]
            backend = await asyncio.to_thread(health, local)
            worker = backend and await asyncio.to_thread(worker_active)
            https = bool(ip) and await asyncio.to_thread(health, ip, True)
            current = backend, worker, https, ip
            if current != last:
                last = current
                print("\n--- Fresh Guard AI ---")
                for name, ok in (("Backend + database", backend), ("AI Worker", worker),
                                 ("Wi-Fi", ip), ("HTTPS gateway", https)):
                    print("[OK]  " if ok else "[WAIT]", name)
                if ip:
                    print("Server IP:", ip)
                if all(current):
                    print("READY - All services running. Press Q to stop.")
                elif not ip:
                    print("Waiting for Wi-Fi discovery ...")
            await asyncio.to_thread(stop.wait, 3)
    finally:
        stop.set()
        print("Stopping owned services ...")
        if gateway:
            gateway.cancel()
            await asyncio.gather(gateway, return_exceptions=True)
        if api:
            server.should_exit = True
            await api
        print("Stopped. PostgreSQL and pre-existing services left alone.")


if __name__ == "__main__":
    if not single_instance():
        print("Fresh Guard launcher is already open. Use the original window.")
        time.sleep(2)
    else:
        print("========== FRESH GUARD AI ==========")
        try:
            asyncio.run(run())
        except KeyboardInterrupt:
            pass
        except Exception as exc:
            print("[ERROR]", str(exc) if isinstance(exc, RuntimeError) else type(exc).__name__)
            print("Check PostgreSQL, the project environment and network settings.")
            sys.exit(1)
