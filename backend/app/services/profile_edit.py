"""Account changes always derive the owner from a live bearer session."""
import base64
from io import BytesIO
import re
from sqlalchemy import select, update
from sqlalchemy.orm import undefer
from app.models.accounts import User, Country, normalize_email, normalize_phone, hash_password, verify_password
from app.models.auth import AuthSession
from app.services.auth import authenticated, profile, now, AuthError


def locked(db, token):
    uid = authenticated(db, token).user_id
    user = db.scalar(select(User).options(undefer(User.password_hash))
                     .where(User.id==uid).with_for_update().execution_options(populate_existing=True))
    db.expire_all()
    session = authenticated(db, token, lock=True)
    if session.user_id != uid or not user.is_active:
        raise AuthError("session",401)
    return user, session


def finish(db,user):
    db.flush()
    result=profile(db,user.id,photo=True)
    db.commit()
    return result


def change(db, token, form):
    fields=form.model_fields_set-{"current_password"}
    if fields not in ({"email"},{"phone","phone_country"},{"password"},{"city","address"}) or any(
            getattr(form,k) is None for k in fields):
        raise AuthError("invalid_input",422)
    user,session=locked(db,token)
    current=form.current_password.get_secret_value()
    if not verify_password(user.password_hash,current):
        raise AuthError("wrong_password",403)
    try:
        if form.email:
            value=normalize_email(form.email)
            unchanged=value==user.email
            user.email=value
        elif form.phone:
            if db.get(Country,form.phone_country) is None:
                raise ValueError
            value=normalize_phone(form.phone,form.phone_country)
            unchanged=value==user.phone
            user.phone=value
        elif form.password:
            value=form.password.get_secret_value()
            unchanged=value==current
            user.password_hash=hash_password(value)
        else:
            city,address=form.city.strip(),form.address.strip()
            letters=r"A-Za-z\u0621-\u063A\u0641-\u064A\u066E\u066F\u0671-\u06D3"
            chars=letters+r"\u064B-\u065F\u0670 .’'‐‑"
            if (not re.fullmatch("["+chars+"-]{2,100}",city)
                or not re.fullmatch("["+chars+"0-9،,()&+/_:#-]{2,300}",address)
                or not all(re.search("["+letters+"]",s) for s in (city,address))):
                raise ValueError
            old=profile(db,user.id)
            unchanged=(old.city,old.address)==(city,address)
            user.contact_city,user.contact_address=city,address
    except ValueError:
        raise AuthError("invalid_input",422) from None
    if unchanged:
        raise AuthError("unchanged",422)
    if not form.city:
        db.execute(update(AuthSession).where(AuthSession.user_id==user.id,AuthSession.id!=session.id,
                   AuthSession.revoked_at.is_(None)).values(revoked_at=now()))
    return finish(db,user)


def jpeg(encoded):
    from PIL import Image, ImageOps
    try:
        data=base64.b64decode(encoded,validate=True)
        if len(data)>1048576:
            raise ValueError
        with Image.open(BytesIO(data),formats=("JPEG","PNG","WEBP")) as im:
            if im.width>2048 or im.height>2048 or getattr(im,"is_animated",False):
                raise ValueError
            im.thumbnail((512,512))
            rgb=ImageOps.exif_transpose(im).convert("RGB")
            out=BytesIO()
            rgb.info.clear()
            rgb.save(out,"JPEG",quality=82)
            if out.tell()>262144:
                raise ValueError
            return out.getvalue()
    except (ValueError,OSError,SyntaxError,Image.DecompressionBombError,OverflowError):
        raise AuthError("invalid_input",422) from None


def avatar(db,token,form):
    authenticated(db,token)
    image=jpeg(form.image)
    user,_=locked(db,token)
    user.avatar=image
    return finish(db,user)
