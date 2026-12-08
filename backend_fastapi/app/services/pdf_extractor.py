import re

import fitz  # PyMuPDF

MAX_TEXT_CHARS = 300_000


def extract_text_from_pdf(pdf_bytes: bytes) -> str:
    pages = []
    length = 0
    with fitz.open(stream=pdf_bytes, filetype="pdf") as doc:
        if not doc.is_pdf or doc.needs_pass:
            raise ValueError("PDF tidak valid atau masih terkunci.")
        if len(doc) > 300:
            raise ValueError("PDF melebihi batas 300 halaman.")
        for page in doc:
            page_text = page.get_text(flags=fitz.TEXTFLAGS_TEXT & ~fitz.TEXT_PRESERVE_LIGATURES)
            length += len(page_text) + 1
            if length > MAX_TEXT_CHARS:
                raise ValueError("Teks PDF melebihi batas 300.000 karakter.")
            pages.append(page_text)
    return restore_line_break_words("\n".join(pages).strip())


_WORD = r"[^\W\d_]+"
_WRAPPED_WORD = re.compile(rf"(?P<left>{_WORD})(?P<hyphen>[-\u00ad])[ \t]*\n[ \t]*(?P<right>{_WORD})")
_INTACT_WORD = re.compile(rf"{_WORD}(?:-{_WORD})*")

# These words appear split in real two-column PDFs, with no intact occurrence.
_KNOWN_WRAPPED_WORDS = {
    "architecture", "architectures", "dynamics", "functionality", "mitigating",
    "mitigation", "network", "networks", "propagation",
}


def restore_line_break_words(text: str) -> str:
    """Join discretionary word breaks and retain ambiguous printed hyphens."""
    if not _WRAPPED_WORD.search(text):
        return text
    intact = {match[0].casefold() for match in _INTACT_WORD.finditer(text)}

    def restore(match: re.Match) -> str:
        left, hyphen, right = match.groups()
        joined = (left + right).casefold()
        compound = (left + "-" + right).casefold()
        if hyphen == "\u00ad":
            return left + right
        if compound not in intact and (joined in intact or joined in _KNOWN_WRAPPED_WORDS):
            return left + right
        return left + "-" + right

    return _WRAPPED_WORD.sub(restore, text)


_ABSTRACT_HEADING = re.compile(r"(?im)^[ \t]*(?:abstract|abstrak)\b[ \t]*(?:[:—–-][ \t]*|\n+)")
_ABSTRACT_END = re.compile(
    r"(?im)^[ \t]*(?:(?:index terms|key\s*words|kata kunci)\b"
    r"|(?:(?:\d+|[IVXLCDM]+)[.)]?\s+)?(?:introduction|pendahuluan|background|latar belakang)\b)"
)


def find_pdf_abstract(text: str) -> str | None:
    """Take a labeled abstract between recognizable headings in the PDF text."""
    heading = _ABSTRACT_HEADING.search(text, 0, min(len(text), 12000))
    if heading is None:
        return None
    end = _ABSTRACT_END.search(text, heading.end(), min(len(text), heading.end() + 8000))
    if end is None:
        return None
    excerpt = re.sub(r"(?<=\w)-[ \t]*\n[ \t]*(?=\w)", "-", text[heading.end():end.start()])
    abstract = " ".join(excerpt.split())
    return abstract if len(abstract) >= 40 else None
