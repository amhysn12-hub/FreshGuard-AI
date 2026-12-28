from tests.test_import_requests import scenario
from tests.test_auth import client
from tests.test_shipments import book
from tests.test_import_requests import publish


def test_authorization(scenario):
    api,offer,seller,buyer,b,c=scenario
    path=book(api,offer,seller,buyer)
    root=path+"/monitoring"
    assert api.post(root+"/start",headers=seller).status_code==409
    assert api.get(root).status_code==401
    assert api.post(path+"/dispatch",headers=seller).status_code==200
    assert api.post(root+"/start",headers=seller,json={"scenario":"adaptive"}).status_code==422
    for user in (b,c):
        for suffix in ("","/alerts","/readings","/frames/0","/decisions","/report"):
            assert api.get(root+suffix,headers=user).status_code==404
        assert api.post(root+"/start",headers=user).status_code==404
    assert api.get(root,headers=buyer).json()["status"]=="idle"
    start=api.post(root+"/start",headers=buyer).json()
    assert start["status"]=="queued"
    assert api.get(root+"/report",headers=seller).status_code==409
    assert api.get(root+"/frames/0",headers=buyer).status_code==404
    assert api.post(path+"/deliver",headers=buyer).status_code==200
    assert api.post(root+"/start",headers=seller).json()["id"]==start["id"]


def test_apple_enabled(scenario):
    api,_,seller,buyer,b,c=scenario
    path=book(api,publish(api,seller,product="apple"),seller,buyer)
    assert api.post(path+"/dispatch",headers=seller).status_code==200
    result=api.post(path+"/monitoring/start",headers=buyer)
    assert result.status_code==200
    assert result.json()["product"]=="apple" and result.json()["scenario"] in ("healthy","mixed")

