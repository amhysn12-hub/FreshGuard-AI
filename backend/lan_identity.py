"""Generate the installation identity once, outside the checkout."""
from datetime import datetime, timedelta, timezone
from pathlib import Path
import os
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.x509.oid import NameOID, ExtendedKeyUsageOID

ROOT = Path(os.environ.get("LOCALAPPDATA", Path.home())) / "FreshGuard" / "lan" / "discovery"
NAME = "freshguard.local"


def provision():
    if ROOT.exists():
        raise FileExistsError("Identity exists; refusing automatic key rotation")
    now = datetime.now(timezone.utc)
    ca_key, key = [ec.generate_private_key(ec.SECP256R1()) for _ in range(2)]
    def build(name, private, days):
        return (x509.CertificateBuilder()
                .subject_name(x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, name)]))
                .public_key(private.public_key()).serial_number(x509.random_serial_number())
                .not_valid_before(now - timedelta(days=1)).not_valid_after(now + timedelta(days=days))
                .add_extension(x509.SubjectKeyIdentifier.from_public_key(private.public_key()), False))
    issuer = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, "FreshGuard LAN CA")])
    ca = (build("FreshGuard LAN CA", ca_key, 3650).issuer_name(issuer)
          .add_extension(x509.BasicConstraints(ca=True, path_length=0), True)
          .add_extension(x509.KeyUsage(False, False, False, False, False, True, True, False, False), True)
          .sign(ca_key, hashes.SHA256()))
    cert = (build(NAME, key, 1825).issuer_name(issuer)
            .add_extension(x509.BasicConstraints(ca=False, path_length=None), True)
            .add_extension(x509.SubjectAlternativeName([x509.DNSName(NAME)]), False)
            .add_extension(x509.ExtendedKeyUsage([ExtendedKeyUsageOID.SERVER_AUTH]), False)
            .add_extension(x509.AuthorityKeyIdentifier.from_issuer_public_key(ca_key.public_key()), False)
            .sign(ca_key, hashes.SHA256()))
    ROOT.mkdir(parents=True, mode=0o700)
    pem = serialization.Encoding.PEM
    (ROOT / "server.key").write_bytes(key.private_bytes(
        pem, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()))
    for f, c in [("server", cert), ("ca", ca)]:
        (ROOT / (f + ".pem")).write_bytes(c.public_bytes(pem))
    print("Created project identity for", NAME, "until", cert.not_valid_after_utc)


if __name__ == "__main__":
    provision()
