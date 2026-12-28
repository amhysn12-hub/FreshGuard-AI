from io import BytesIO
from base64 import b64encode,b64decode
from PIL import Image
import pytest
from sqlalchemy import text
from tests.test_auth import client,start,header,registration,sign_in,refresh,LOGIN

def change(client,headers,**kw):
    return client.post("/auth/update",json={"current_password":LOGIN["password"],**kw},headers=headers)


def test_credentials_and_sessions(client):
    first=start(client)
    active=header(sign_in(client))
    assert change(client,active,email="edited@example.org",current_password="wrong").status_code==403
    assert client.get("/auth/me",headers=header(first)).status_code==200
    assert change(client,active,email=LOGIN["email"]).status_code==422
    assert change(client,active,email="EDITED@example.org").json()["email"]=="edited@example.org"
    assert refresh(client,first).status_code==401
    assert client.get("/auth/me",headers=header(first)).status_code==401
    assert change(client,active,phone="0791234568",phone_country="JO").json()["phone"]=="+962791234568"
    password="NewTraderPass!12345"
    assert change(client,active,password=password).status_code==200
    assert client.post("/auth/login",json=LOGIN).status_code==401
    assert client.post("/auth/login",json=dict(LOGIN,email="edited@example.org")).status_code==401
    assert client.post("/auth/login",json=dict(email="edited@example.org",password=password)).status_code==200
    assert client.post("/auth/logout",headers=active).status_code==204
    assert change(client,active,email="test@example.org").status_code==401


def test_address_and_photo(client):
    active=header(start(client))
    before=client.get("/auth/me",headers=active).json()
    assert change(client,active,city="Irbid",address="Main Street 12").status_code==200
    data=BytesIO()
    Image.new("RGB",(800,640),"green").save(data,"PNG")
    photo=dict(image=b64encode(data.getvalue()).decode())
    assert client.post("/auth/avatar",json=photo).status_code==401
    assert client.post("/auth/avatar",json=photo,headers=active).status_code==200
    for invalid in ["nope","~"*20,"X"*1398105]:
        assert client.post("/auth/avatar",json=dict(image=invalid),headers=active).status_code==422
    fresh=client.get("/auth/me",headers=header(sign_in(client))).json()
    assert fresh["company_name"]==before["company_name"] and fresh["city"]=="Irbid"
    assert fresh["address"]=="Main Street 12"
    im=Image.open(BytesIO(b64decode(fresh["avatar"])))
    assert im.format=="JPEG" and im.width==512 and not im.getexif()
    other=dict(registration("FGJO002"),email="other@example.org",phone="0791234568")
    assert client.post("/auth/register",json=other).status_code==201
    h=header(client.post("/auth/login",json=dict(LOGIN,email=other["email"])).json())
    assert client.get("/auth/me",headers=h).json()["avatar"] is None
    assert change(client,h,email=LOGIN["email"]).status_code==409
    assert change(client,h,phone="0791234567",phone_country="JO").status_code==409
    assert client.get("/auth/me",headers=h).json()["email"]==other["email"]
    assert client.get("/auth/me",headers=active).status_code==200


def test_invalid_updates(client):
    h=header(start(client))
    for kw in [dict(email="broken"),dict(phone="07912345678",phone_country="JO"),
               dict(phone_country="US",phone="2025550123"),dict(phone="0791234567"),
               dict(city="123",address="123"),dict(city="Amman",address="\u0000here"),
               dict(company_name="Other"),dict(national_id="123"),dict(user_id="1"),
               dict(password="short"),dict(password="MissingSymbol1234"),dict(password="A"*33),dict(email=None),
               dict(email="a@example.org",city="Irbid",address="Street 1")]:
        assert change(client,h,**kw).status_code==422,kw
    assert client.get("/auth/me",headers=h).json()["email"]==LOGIN["email"]
    for field in ("national_registry_id","is_active","id","created_at"):
        assert not client.conn.scalar(text("select has_column_privilege(current_user,'users',:f,'UPDATE')"),dict(f=field))
