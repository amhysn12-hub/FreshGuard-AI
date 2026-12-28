"""Local HTTPS gateway. Start from backend alongside the loopback FastAPI service."""
import argparse
import ipaddress
import os
import ssl
from pathlib import Path

import uvicorn
from app.main import app


def usable(address, network):
    return (address in network and 0 < address.packed[0] < 224 and not address.is_loopback
            and (network.prefixlen == 31 or address not in (network.network_address, network.broadcast_address)))


def restricted_app(host, phones, subnet=None):
    address = ipaddress.IPv4Address(host)
    network = ipaddress.IPv4Network(subnet) if subnet else ipaddress.IPv4Network(f"{host}/24", strict=False)
    if not 1 <= network.prefixlen <= 31 or not usable(address, network) or (subnet and phones):
        raise ValueError("Invalid Wi-Fi address or subnet")
    allowed = {"127.0.0.1", host}
    for phone in phones:
        ip = ipaddress.IPv4Address(phone)
        if not usable(ip, network) or ip == address:
            raise ValueError("Invalid phone address")
        allowed.add(str(ip))

    def permits(peer):
        if not peer:
            return False
        if peer[0] in allowed:
            return True
        try:
            return bool(subnet) and usable(ipaddress.IPv4Address(peer[0]), network)
        except ValueError:
            return False

    async def gateway(scope, receive, send):
        if scope["type"] == "http":
            peer = scope.get("client")
            if not permits(peer) or scope["path"].rstrip("/") in {
                "/docs", "/openapi.json", "/redoc", "/docs/oauth2-redirect"
            }:
                await send({"type": "http.response.start", "status": 403, "headers": []})
                await send({"type": "http.response.body", "body": b""})
                return
        await app(scope, receive, send)
    return gateway


def verify_identity(root, host):
    """Perform an in-memory TLS handshake before opening the LAN listener."""
    server = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    server.load_cert_chain(root / "server.pem", root / "server.key")
    client = ssl.create_default_context(cafile=str(root / "ca.pem"))
    inbound, outbound = ssl.MemoryBIO(), ssl.MemoryBIO()
    peer_in, peer_out = ssl.MemoryBIO(), ssl.MemoryBIO()
    local = client.wrap_bio(inbound, outbound, server_hostname=host)
    peer = server.wrap_bio(peer_in, peer_out, server_side=True)
    for _ in range(10):
        try:
            local.do_handshake()
            return
        except ssl.SSLWantReadError:
            peer_in.write(outbound.read())
        try:
            peer.do_handshake()
        except ssl.SSLWantReadError:
            pass
        inbound.write(peer_out.read())
    raise ssl.SSLError("Incomplete certificate verification")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", required=True)
    parser.add_argument("--phone", action="append", default=[])
    parser.add_argument("--subnet", help="Explicit project IPv4 network, e.g. 10.250.56.0/24")
    args = parser.parse_args()
    root = Path(os.environ["LOCALAPPDATA"]) / "FreshGuard" / "lan"
    gateway = restricted_app(args.host, args.phone, args.subnet)
    if (root / args.host).is_dir():
        root = root / args.host
    verify_identity(root, args.host)
    uvicorn.run(gateway, host=args.host, port=8443,
                ssl_certfile=str(root / "server.pem"), ssl_keyfile=str(root / "server.key"),
                proxy_headers=False, ws="none", access_log=False, lifespan="off")
