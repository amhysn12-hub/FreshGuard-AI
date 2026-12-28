from datetime import date, datetime
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, SecretStr


class Input(BaseModel):
    model_config = ConfigDict(extra="forbid", hide_input_in_errors=True)


class Registration(Input):
    nationality_code: str = Field(pattern="^[A-Z]{2}$")
    national_id: str = Field(pattern="^[0-9]{3,40}$")
    first_name: str = Field(min_length=2, max_length=120)
    father_name: str = Field(min_length=2, max_length=120)
    grandfather_name: str = Field(min_length=2, max_length=120)
    family_name: str = Field(min_length=2, max_length=120)
    date_of_birth: date
    registration_country: str = Field(pattern="^[A-Z]{2}$")
    registration_number: str = Field(min_length=1, max_length=100)
    company_name: str = Field(min_length=2, max_length=200)
    business_type: int = Field(strict=True, ge=0, le=5)
    city: str = Field(min_length=2, max_length=120)
    address: str = Field(min_length=2, max_length=300)


class Register(Input):
    registry: Registration
    email: str = Field(max_length=254)
    phone: str = Field(max_length=16)
    phone_country: str = Field(pattern="^[A-Z]{2}$")
    password: SecretStr = Field(min_length=15, max_length=32)


class Login(Input):
    email: str = Field(max_length=254)
    password: SecretStr = Field(min_length=1, max_length=32)


class Refresh(Input):
    refresh_token: SecretStr = Field(min_length=43, max_length=43)


class Tokens(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "Bearer"
    access_expires_at: datetime
    session_expires_at: datetime


class ContactChange(Input):
    current_password: SecretStr = Field(min_length=1,max_length=32)
    email: str | None = Field(default=None,min_length=3,max_length=254)
    phone: str | None = Field(default=None,min_length=7,max_length=16)
    phone_country: str | None = Field(default=None,pattern="^[A-Z]{2}$")
    password: SecretStr | None = Field(default=None,min_length=15,max_length=32)
    city: str | None = Field(default=None,min_length=2,max_length=120)
    address: str | None = Field(default=None,min_length=2,max_length=300)


class Avatar(Input):
    image: str = Field(min_length=4,max_length=1398104)


class Profile(BaseModel):
    avatar: str | None = None
    id: UUID
    business_id: UUID
    email: str
    phone: str
    first_name: str
    father_name: str
    grandfather_name: str
    family_name: str
    nationality_code: str
    date_of_birth: date
    company_name: str
    business_type: int
    registration_country: str
    registration_number: str
    city: str
    address: str


class Error(BaseModel):
    code: str
    message: str
    fields: list[str] = Field(default_factory=list)
