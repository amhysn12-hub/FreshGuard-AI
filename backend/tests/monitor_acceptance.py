import os
from sqlalchemy import text
from app.database.connection import engine
from app.services import offers
from app.monitor_worker import consume
from tests.test_auth import LocalAPI
from tests.test_import_requests import traders, publish, NOW
from tests.test_shipments import book
from tests.test_import_race import race


def check():
    with engine.connect() as db:
        assert db.scalar(text("SELECT current_schema()")) == os.environ["FG_TEST_SCHEMA"]
    api=LocalAPI(None)
    offers.offer_time=lambda:NOW
    seller,buyer,b,c=traders(api)
    paths=[]
    for i in range(3):
        path=book(api,publish(api,seller),seller,buyer)
        assert api.post(path+"/dispatch",headers=seller).status_code==200
        root=path+"/monitoring"
        paths.append(root)
        assert race(api,lambda:api.post(root+"/start",headers=seller),
                    lambda:api.post(root+"/start",headers=buyer))==[200,200]
        first=api.get(root,headers=seller).json()
        assert first["id"]==api.get(root,headers=buyer).json()["id"]
        print("race ok",first["scenario"],flush=True)
    consume(paced=False,drain=True)
    for root in paths:
        response=api.get(root+"/report",headers=seller)
        assert response.status_code==200,response.text
        result=response.json()
        assert len(result["readings"])==25 and result["status"]=="completed"
        assert api.get(root,headers=buyer).json()["latest"]==result["latest"]
        assert result["report"]["science"]==result["latest"]["science"]
        for item in result["readings"]:
            science=item["science"]
            assert science["version"]==2 and set(science["factors"])==set("MVGH")
            assert science["action"]==item["reason"]
            url=root+"/frames/"+str(item["elapsed_seconds"])
            assert api.get(url,headers=buyer).content.startswith(b"\xff\xd8")
        for user in (b,c):
            assert api.get(root+"/frames/0",headers=user).status_code==404
            assert api.get(root+"/report",headers=user).status_code==404
        assert api.post(root+"/start",headers=buyer).json()["id"]==result["id"]
        print(result["scenario"],result["mode"],result["report"]["changes"],
              [a["type"] for a in result["alerts"]],flush=True)
    for user in (seller,buyer):
        types=[i["type"] for i in api.get("/notifications",headers=user).json()["items"]]
        assert types.count("monitor_hot")==1 and types.count("monitor_fault")==1,types
    print("ACCEPTED",flush=True)


if __name__=="__main__":
    check()

