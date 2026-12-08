# Tahap 1 (Ringan): Placeholder rule-based sementara sebelum load bobot SciBERT
def classify_topic(text: str) -> dict:
    lower = text.lower()
    if "6g" in lower or "mimo" in lower or "5g" in lower:
        return {"model": "SciBERT (Prototype)", "category": "Wireless & Mobile Communication", "sub_topic": "5G / 6G & Massive MIMO", "confidence": 0.91}
    if "lora" in lower or "iot" in lower:
        return {"model": "SciBERT (Prototype)", "category": "Internet of Things", "sub_topic": "LPWAN / LoRaWAN", "confidence": 0.89}
    if "fiber" in lower or "optical" in lower:
        return {"model": "SciBERT (Prototype)", "category": "Optical Communication", "sub_topic": "Fiber Optic Networks", "confidence": 0.88}
    return {"model": "SciBERT (Prototype)", "category": "Telecommunications", "sub_topic": "General Network Systems", "confidence": 0.82}
