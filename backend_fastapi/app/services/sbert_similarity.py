# Tahap 1 (Ringan): Struktur siap integrasi Sentence-BERT (all-MiniLM-L6-v2) + Cosine Similarity
def find_similar_papers(text: str, top_k: int = 2) -> list:
    return [
        {
            "title": "Joint Beamforming and Power Control in Multi-User MIMO",
            "source": "arXiv / S2ORC",
            "year": 2024,
            "similarity_score": 0.92,
        },
        {
            "title": "Low-Complexity Precoder Design for Millimeter-Wave Networks",
            "source": "arXiv / S2ORC",
            "year": 2023,
            "similarity_score": 0.87,
        },
    ][:top_k]
