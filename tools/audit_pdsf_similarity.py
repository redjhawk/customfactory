#!/usr/bin/env python3
"""Reproducible PDSF/CustomFactory source-similarity inventory.

This reports static textual indicators only. It does not determine originality,
infringement, authorship or the legal status of any source.
"""

from __future__ import annotations

from difflib import SequenceMatcher
from pathlib import Path
import argparse
import hashlib
import json
import re

CODE_EXTENSIONS = {".sh", ".bash", ".mjs", ".js", ".ts", ".tsx", ".jsx", ".py", ".c", ".h", ".rs", ".go", ".java", ".kt", ".json", ".toml", ".yaml", ".yml"}
TEXT_EXTENSIONS = {".md", ".txt", ".prompt", ".adoc", ".rst"}
EXCLUDED_DIRS = (".git", "node_modules", "evals/results", "evals/fixture")
MATT_FILES = {
    "skills/factory-writing-for-agents/SKILL.md",
    "skills/factory-writing-for-agents/SKILL-MECHANICS.md",
    "skills/factory-testing-rules/tests.md",
    "skills/factory-testing-rules/mocking.md",
    "skills/factory-writing-for-agents/LICENSE.md",
    "skills/factory-testing-rules/LICENSE.md",
    "skills/factory-testing-rules/SKILL.md",
    "core/prompts/tests.md",
    "core/prompts/review-standards.md",
    "core/prompts/review-spec.md",
    "skills/factory-request/SKILL.md",
    "skills/factory-decision/SKILL.md",
}


def is_excluded(rel: str) -> bool:
    return rel in MATT_FILES or any(rel == d or rel.startswith(d + "/") for d in EXCLUDED_DIRS)


def collect(root: Path, exclude_matt: bool) -> dict[str, dict[str, str]]:
    files: dict[str, dict[str, str]] = {"code": {}, "text": {}, "other": {}}
    for path in sorted(root.rglob("*")):
        if not path.is_file():
            continue
        rel = path.relative_to(root).as_posix()
        if any(rel == d or rel.startswith(d + "/") for d in EXCLUDED_DIRS):
            continue
        if exclude_matt and rel in MATT_FILES:
            continue
        suffix = path.suffix.lower()
        kind = "code" if suffix in CODE_EXTENSIONS else "text" if suffix in TEXT_EXTENSIONS else "other"
        if kind != "other":
            files[kind][rel] = path.read_text(errors="replace")
    return files


def normalize_code(text: str) -> str:
    text = re.sub(r"(?m)^\s*(?:#|//).*$", "", text)
    text = re.sub(r"(['\"])(?:\\.|(?!\1).)*\1", "<str>", text)
    text = re.sub(r"\b\d+(?:\.\d+)?\b", "<num>", text)
    return re.sub(r"\s+", " ", text).strip()


def normalize_text(text: str) -> str:
    text = re.sub(r"https?://\S+", "<url>", text)
    text = text.lower()
    lines = []
    for line in text.splitlines():
        line = re.sub(r"[^a-z0-9]+", " ", line)
        line = re.sub(r"\s+", " ", line).strip()
        if line:
            lines.append(line)
    return "\n".join(lines)


def word_tokens(text: str) -> list[str]:
    return re.findall(r"[a-z0-9]+|[^a-z0-9\s]", text)


def shingles(text: str, n: int) -> set[str]:
    words = word_tokens(text)
    return {" ".join(words[i:i+n]) for i in range(max(0, len(words) - n + 1))}


def shingle_metrics(left_files: dict[str, str], right_files: dict[str, str], n: int) -> dict:
    left = set().union(*(shingles(text, n) for text in left_files.values())) if left_files else set()
    right = set().union(*(shingles(text, n) for text in right_files.values())) if right_files else set()
    shared = left & right
    union = left | right
    jaccard = len(shared) / len(union) if union else 0
    dice = 2 * len(shared) / (len(left) + len(right)) if left or right else 0
    return {
        "shared": len(shared),
        "left_shingles": len(left),
        "right_shingles": len(right),
        "union": len(union),
        "jaccard_percent": round(jaccard * 100, 3),
        "dice_percent": round(dice * 100, 3),
    }


def line_blocks(files: dict[str, str], n: int, normalize) -> dict[str, list[str]]:
    result: dict[str, list[str]] = {}
    for rel, text in files.items():
        normalized = normalize(text)
        lines = [re.sub(r"\s+", " ", line).strip() for line in normalized.splitlines() if len(re.sub(r"\s+", " ", line).strip()) >= 20]
        for i in range(max(0, len(lines) - n + 1)):
            block = " ".join(lines[i:i+n])
            result.setdefault(block, []).append(f"{rel}:{i+1}")
    return result


def exact_matches(left: dict[str, str], right: dict[str, str], normalize) -> dict:
    whole = []
    normalized_left = {rel: normalize(text) for rel, text in left.items()}
    normalized_right = {rel: normalize(text) for rel, text in right.items()}
    left_hashes = {rel: hashlib.sha256(text.encode()).digest() for rel, text in normalized_left.items()}
    right_hashes = {rel: hashlib.sha256(text.encode()).digest() for rel, text in normalized_right.items()}
    exact_count = 0
    for rel, digest in left_hashes.items():
        if right_hashes.get(rel) == digest:
            exact_count += 1
            whole.append(rel)
    return {"count": exact_count, "paths": whole}


def report_for(left_files: dict[str, dict[str, str]], right_files: dict[str, dict[str, str]]) -> dict:
    left_code = {rel: normalize_code(text) for rel, text in left_files["code"].items()}
    right_code = {rel: normalize_code(text) for rel, text in right_files["code"].items()}
    left_text = {rel: normalize_text(text) for rel, text in left_files["text"].items()}
    right_text = {rel: normalize_text(text) for rel, text in right_files["text"].items()}

    code_5_left = line_blocks(left_code, 5, lambda text: text)
    code_5_right = line_blocks(right_code, 5, lambda text: text)
    code_5_shared = sorted(set(code_5_left) & set(code_5_right))

    text_10_left = line_blocks(left_text, 10, lambda text: text)
    text_10_right = line_blocks(right_text, 10, lambda text: text)
    text_10_shared = sorted(set(text_10_left) & set(text_10_right))

    return {
        "inventory": {
            "pdsf_code": len(left_files["code"]),
            "customfactory_code": len(right_files["code"]),
            "pdsf_text": len(left_files["text"]),
            "customfactory_text": len(right_files["text"]),
        },
        "exact_normalized_whole_files": {
            "code": exact_matches(left_files["code"], right_files["code"], normalize_code),
            "text": exact_matches(left_files["text"], right_files["text"], normalize_text),
        },
        "exact_normalized_5_line_code_blocks": len(code_5_shared),
        "exact_normalized_10_line_text_blocks": len(text_10_shared),
        "code_5_token_shingles": shingle_metrics(left_code, right_code, 5),
        "text_10_word_shingles": shingle_metrics(left_text, right_text, 10),
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--pdsf", type=Path, required=True)
    parser.add_argument("--customfactory", type=Path, required=True)
    parser.add_argument("--json-out", type=Path)
    args = parser.parse_args()

    pdsf = collect(args.pdsf, exclude_matt=False)
    customfactory = collect(args.customfactory, exclude_matt=True)
    report = report_for(pdsf, customfactory)

    rendered = json.dumps(report, indent=2)
    if args.json_out:
        args.json_out.parent.mkdir(parents=True, exist_ok=True)
        args.json_out.write_text(rendered + "\n")
    print(rendered)


if __name__ == "__main__":
    main()
