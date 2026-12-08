import os
import random
import time
import smtplib
from email.message import EmailMessage

_otp_store = {}

def generate_and_send_otp(email: str) -> str:
    otp = f"{random.randint(100000, 999999)}"
    _otp_store[email] = {"otp": otp, "expires": time.time() + 300}

    smtp_user = os.getenv("SMTP_USER")
    smtp_pass = os.getenv("SMTP_PASSWORD")
    if smtp_user and smtp_pass:
        msg = EmailMessage()
        msg["Subject"] = "Articomm - Kode Verifikasi OTP"
        msg["From"] = smtp_user
        msg["To"] = email
        msg.set_content(f"Kode OTP verifikasi akun Articomm Anda adalah: {otp} (berlaku 5 menit).")
        with smtplib.SMTP(os.getenv("SMTP_HOST", "smtp.gmail.com"), int(os.getenv("SMTP_PORT", 587))) as server:
            server.starttls()
            server.login(smtp_user, smtp_pass)
            server.send_message(msg)
    else:
        print(f"[DEV MODE] OTP untuk {email}: {otp}")
    return otp

def verify_otp(email: str, otp: str) -> bool:
    record = _otp_store.get(email)
    if not record:
        return False
    if time.time() > record["expires"]:
        _otp_store.pop(email, None)
        return False
    if record["otp"] == otp:
        _otp_store.pop(email, None)
        return True
    return False
