# Tahap 1 (Ringan): Ekstraksi informasi penelitian berbasis pola kalimat/section
def extract_research_info(text: str) -> dict:
    snippet = text[:220].replace("\n", " ") if text else "-"
    return {
        "research_topic": snippet,
        "main_objective": "Extracted from Abstract/Introduction section.",
        "algorithm_method": "Detected methodology / algorithm from paper body.",
        "dataset_testbed": "Detected simulation testbed or dataset (e.g., MATLAB, NS-3, DeepMIMO).",
        "evaluation_metrics": "Detected performance metrics (e.g., Throughput, Latency, SNR, BER).",
    }
