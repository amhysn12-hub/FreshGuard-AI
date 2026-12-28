"""Run with .venv/Scripts/python -B lan_auto.py on the project laptop."""
import asyncio
import ipaddress
import json
from pathlib import Path
import socket
import subprocess
import time

import ifaddr
import qrcode
import uvicorn
from zeroconf import IPVersion, ServiceInfo, Zeroconf

from lan_identity import ROOT, NAME
from lan_server import restricted_app, verify_identity

HERE = Path(__file__).resolve().parent
SERVICE = "_freshguard._tcp.local."
PS = ["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File"]


def choose_network(rows):
    for info in rows:
        host = info["ip"]
        subnet = ipaddress.IPv4Network((host, info["prefix"]), strict=False)
        try:
            restricted_app(host, [], str(subnet))
        except ValueError:
            continue
        gateway = info.get("gateway")
        if not gateway or ipaddress.IPv4Address(gateway) not in subnet:
            gateway = None
        return host, subnet, gateway, info["index"]
    return None


def network():
    rows = json.loads(subprocess.check_output(PS + [str(HERE / "lan_network.ps1")], timeout=35,
                                              creationflags=subprocess.CREATE_NO_WINDOW))
    return choose_network(rows)


def still_here(host, subnet, index):
    return any(i.ip == host and i.network_prefix == subnet.prefixlen
               for a in ifaddr.get_adapters() if a.index == index for i in a.ips)


def announce(host):
    zc = Zeroconf(interfaces=[host], ip_version=IPVersion.V4Only)
    try:
        zc.register_service(ServiceInfo(SERVICE, "FreshGuard." + SERVICE, port=8443,
                            addresses=[socket.inet_aton(host)], server=NAME + "."), ttl=15)
        return zc
    except Exception:
        zc.close()
        raise


async def serve(host, subnet, gateway, index):
    app = restricted_app(host, [], str(subnet))
    config = uvicorn.Config(app, host=host, port=8443, proxy_headers=False, ws="none",
         access_log=False, lifespan="off", ssl_keyfile=str(ROOT / "server.key"),
         ssl_certfile=str(ROOT / "server.pem"), timeout_graceful_shutdown=4)
    server = uvicorn.Server(config)
    listeners = []
    zc = None
    task = None
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as beacon:
        try:
            for addr in (host, "127.0.0.1"):
                sock = socket.socket()
                listeners.append(sock)
                sock.bind((addr, 8443))
                sock.setblocking(False)
            beacon.bind((host, 0))
            beacon.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
            beacon.setsockopt(socket.IPPROTO_IP, socket.IP_TTL, 1)
            qrcode.make("freshguard://lan/" + host).save(ROOT / "connect.png")
            print("QR:", ROOT / "connect.png", "address", host)
            task = asyncio.create_task(server.serve(sockets=listeners))
            try:
                zc = await asyncio.to_thread(announce, host)
            except Exception as exc:
                print("mDNS unavailable; using local beacon + QR", exc)
            refresh = time.monotonic() + 30
            while not task.done() and not server.should_exit:
                if not await asyncio.to_thread(still_here, host, subnet, index):
                    print("Project network changed; closing listener")
                    break
                if time.monotonic() >= refresh:
                    if await asyncio.to_thread(network) != (host, subnet, gateway, index):
                        break
                    refresh = time.monotonic() + 30
                targets = {str(subnet.broadcast_address), gateway} - {None, host}
                for target in targets:
                    try:
                        beacon.sendto(b"FreshGuard/v1", (target, 38443))
                    except OSError:
                        pass
                await asyncio.sleep(1.5)
            if task.done() or server.should_exit:
                return False
            return True
        finally:
            server.should_exit = True
            if task:
                await task
            for sock in listeners:
                sock.close()
            if zc:
                await asyncio.to_thread(zc.close)


def main():
    verify_identity(ROOT, NAME)
    while True:
        try:
            settings = network()
            if not settings:
                time.sleep(3)
                continue
            if not asyncio.run(serve(*settings)):
                return
        except (subprocess.SubprocessError, OSError, ValueError) as exc:
            print("Waiting for Wi-Fi:", exc)
            time.sleep(4)


if __name__ == "__main__":
    main()
