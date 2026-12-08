import fitz  # PyMuPDF

def extract_text_from_pdf(pdf_bytes: bytes) -> dict:
    doc = fitz.open(stream=pdf_bytes, filetype="pdf")
    full_text = []
    for page in doc:
        full_text.append(page.get_text("text"))
    joined = "\n".join(full_text).strip()
    meta = doc.metadata or {}
    return {
        "text": joined,
        "title": meta.get("title") or (joined.splitlines()[0][:120] if joined else "Untitled Paper"),
        "authors": meta.get("author") or "Detected from PDF",
    }
