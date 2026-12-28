import asyncio
from ipaddress import IPv4Network

import httpx
import pytest
import lan_auto
import lan_server


@pytest.mark.parametrize("host,prefix,inside,outside", [
    ("192.168.1.0", 23, "192.168.0.255", "192.168.2.1"),
    ("10.22.1.129", 25, "10.22.1.254", "10.22.1.127"),
    ("10.1.2.3", 28, "10.1.2.14", "10.1.2.16"),
    ("10.1.2.3", 8, "10.250.4.1", "11.0.0.1"),
    ("172.21.0.255", 16, "172.21.122.0", "172.22.0.1"),
    ("100.64.23.9", 30, "100.64.23.10", "100.64.23.13"),
])
def test_wifi_bounds(monkeypatch, host, prefix, inside, outside):
    async def fake(scope, receive, send):
        await send({"type": "http.response.start", "status": 204, "headers": []})
        await send({"type": "http.response.body", "body": b""})
    monkeypatch.setattr(lan_server, "app", fake)
    info = dict(ip=host, prefix=prefix, index=12, gateway=None)
    net = IPv4Network((host, prefix), strict=False)
    assert lan_auto.choose_network([info]) == (host, net, None, 12)
    gateway = lan_server.restricted_app(host, [], str(net))

    async def verify():
        for peer in [inside, outside, str(net.network_address), str(net.broadcast_address), "::1"]:
            transport = httpx.ASGITransport(app=gateway, client=(peer, 1001))
            async with httpx.AsyncClient(transport=transport, base_url="https://freshguard.local") as c:
                r = await c.get("/health", headers={"X-Forwarded-For": inside})
                assert r.status_code == (204 if peer == inside else 403)
                assert (await c.get("/docs")).status_code == 403
    asyncio.run(verify())


def test_wifi_loss_and_prefix_change(monkeypatch):
    from types import SimpleNamespace as Obj
    assert lan_auto.choose_network([]) is None
    ip = Obj(ip="10.0.0.7", network_prefix=24)
    monkeypatch.setattr(lan_auto.ifaddr, "get_adapters", lambda: [Obj(index=12, ips=[ip])])
    original = IPv4Network("10.0.0.0/24")
    assert lan_auto.still_here(ip.ip, original, 12)
    assert not lan_auto.still_here(ip.ip, original, 17)
    ip.network_prefix = 23
    assert not lan_auto.still_here(ip.ip, original, 12)
    with pytest.raises(ValueError):
        lan_server.restricted_app(ip.ip, [], "0.0.0.0/0")
    with pytest.raises(ValueError):
        lan_server.restricted_app(ip.ip, [], "192.168.1.0/24")
