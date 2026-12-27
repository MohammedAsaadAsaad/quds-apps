#!/usr/bin/env python3
"""
Builds complete per-book narrator statistics (ALL narrators, ZERO truncation!)
for ALL 9 canonical books + Sahihayn combined ('both') + All 9 Books combined ('all9'):

  assets/data/rijal/{bukhari,muslim,abudawud,tirmidhi,nasai,ibnmajah,malik,ahmed,darimi,both,all9}.json

For every narrator in a book:
  - 'c'  : EXACT total number of unique hadiths the narrator passed through across ALL
           branches, chains (including Tahwil ح routes), and tabaqa layers in that book.
  - 'br' : Number of distinct branches in that book's Prophetic Isnad Tree containing this narrator.
  - 'tc' / 'sc' : Unique teachers & students count in this scope.
  - 't'  / 's'  : Top teachers & students (name, count).
  - 'ch' / 'h'  : Top chapters & sample hadiths.
  - 'bk' / 'ms' : Bukhari & Muslim counts (for Sahihayn compatibility).
  - 'bc'        : Number of books (for 'all9' combined view).
"""

import json
import pathlib
import time
import zipfile
from collections import Counter, defaultdict

t0 = time.time()

SCRATCH = pathlib.Path(
    "/home/antigravity/.gemini/jetski/brain/v1/default/"
    "jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13/scratch"
)
DATA_DIR = SCRATCH / "hadith_data/assets/data"
TREES_DIR = DATA_DIR / "trees"
RIJAL_DIR = DATA_DIR / "rijal"
RIJAL_DIR.mkdir(parents=True, exist_ok=True)

BOOK_ORDER = [
    ("bukhari",  "الإمام البخاري",       256, 12, pathlib.Path("/tmp/hadith_inspect/bukhari.json")),
    ("muslim",   "الإمام مسلم",          261, 12, pathlib.Path("/tmp/hadith_inspect/muslim.json")),
    ("abudawud", "الإمام أبو داود",      275, 12, pathlib.Path("/tmp/hadith9/abudawud.json")),
    ("tirmidhi", "الإمام الترمذي",       279, 12, pathlib.Path("/tmp/hadith9/tirmidhi.json")),
    ("nasai",    "الإمام النسائي",       303, 12, pathlib.Path("/tmp/hadith9/nasai.json")),
    ("ibnmajah", "الإمام ابن ماجه",      273, 12, pathlib.Path("/tmp/hadith9/ibnmajah.json")),
    ("malik",    "الإمام مالك بن أنس",   179,  7, pathlib.Path("/tmp/hadith9/malik.json")),
    ("ahmed",    "الإمام أحمد بن حنبل",  241, 10, pathlib.Path("/tmp/hadith9/ahmed.json")),
    ("darimi",   "الإمام الدارمي",       255, 11, pathlib.Path("/tmp/hadith9/darimi.json")),
]

# Reuse the exact verified scholarly parser & Taqrib helpers from rebuild_scholarly_rijal.py
helper_lines = (SCRATCH / "rebuild_scholarly_rijal.py").read_text(encoding="utf-8").splitlines()
cut_idx = next(i for i, l in enumerate(helper_lines) if l.startswith("def load_book("))
ns = {"__name__": "rijal_helpers"}
exec("\n".join(helper_lines[:cut_idx]), ns)

parse_chains = ns["parse_chains"]
is_chronologically_valid_edge = ns["is_chronologically_valid_edge"]
COMPILER_DY_TB = {comp: (dy, tb) for _, comp, dy, tb, _ in BOOK_ORDER}
orig_get_dy_tb = ns["get_death_year_and_tabaqa"]

def extended_get_dy_tb(name: str):
    if name in COMPILER_DY_TB:
        return COMPILER_DY_TB[name]
    return orig_get_dy_tb(name)

ns["get_death_year_and_tabaqa"] = extended_get_dy_tb
ns["_DY_CACHE"].clear()

def normalize_ch_id(bk: str, raw_cid) -> int:
    if bk == "nasai" and str(raw_cid) in ("35.2", "35b"):
        return 352
    try:
        return int(float(raw_cid))
    except Exception:
        return 0

def load_tree_branch_counts(bk: str) -> Counter:
    """Counts how many distinct branches in trees/{bk}.json contain each narrator."""
    p = TREES_DIR / f"{bk}.json"
    if not p.exists():
        return Counter()
    tr = json.loads(p.read_text(encoding="utf-8"))
    names = tr["names"]
    nodes = tr["nodes"]
    c = Counter()
    for nd in nodes[1:]:
        nid = nd[0]
        if 0 <= nid < len(names) and nd[1] > 0:
            c[names[nid]] += 1
    return c

class ScopeAggregator:
    def __init__(self, scope: str):
        self.scope = scope
        self.parsed_hadiths = 0
        self.total_edges = 0
        # narrator -> set of (bk, hid) unique hadiths passed through ANYWHERE in ANY chain/branch
        self.hadiths = defaultdict(set)
        self.bk_hadiths = defaultdict(set)
        self.ms_hadiths = defaultdict(set)
        self.books_seen = defaultdict(set)
        self.teachers = defaultdict(Counter)
        self.students = defaultdict(Counter)
        self.chapters = defaultdict(Counter)
        self.samples = defaultdict(list)
        self.sample_seen = defaultdict(set)
        self.branches = Counter()

    def add_hadith(self, bk: str, compiler: str, cid: int, hid: int, chains: list):
        if not chains:
            return
        self.parsed_hadiths += 1
        hkey = (bk, hid)
        seen_in_hadith = set()
        seen_edges = set()

        for chain in chains:
            # chain is ordered from compiler -> compiler's sheikh -> ... -> Sahabi
            cleaned = [nm for nm in chain if nm]
            if not cleaned:
                continue
            full_chain = cleaned if cleaned[0] == compiler else [compiler] + [nm for nm in cleaned if nm != compiler]
            for nm in full_chain:
                if nm not in seen_in_hadith:
                    seen_in_hadith.add(nm)
                    self.hadiths[nm].add(hkey)
                    self.books_seen[nm].add(bk)
                    if bk == "bukhari":
                        self.bk_hadiths[nm].add(hid)
                    elif bk == "muslim":
                        self.ms_hadiths[nm].add(hid)
                    self.chapters[nm][(bk, cid)] += 1
                    if len(self.samples[nm]) < 6 and hkey not in self.sample_seen[nm]:
                        self.sample_seen[nm].add(hkey)
                        self.samples[nm].append([bk, cid, hid])

            for i in range(len(full_chain) - 1):
                student = full_chain[i]
                teacher = full_chain[i + 1]
                if student == teacher or teacher == compiler:
                    continue
                if not is_chronologically_valid_edge(student, teacher):
                    continue
                ekey = (student, teacher)
                if ekey not in seen_edges:
                    seen_edges.add(ekey)
                    self.total_edges += 1
                    self.teachers[student][teacher] += 1
                    self.students[teacher][student] += 1

    def export(self, min_count: int = 1, max_items: int = 10000) -> dict:
        ranked = sorted(
            self.hadiths.items(),
            key=lambda kv: (-len(kv[1]), kv[0]),
        )
        out_list = []
        for nm, hset in ranked:
            cnt = len(hset)
            if cnt < min_count:
                continue
            if len(out_list) >= max_items:
                break
            t_ctr = self.teachers[nm]
            s_ctr = self.students[nm]
            # Compact top teachers/students & chapters so ALL narrators fit cleanly!
            top_k = 10 if cnt >= 20 else 5
            rec = {
                "n": nm,
                "c": cnt,
                "br": int(self.branches.get(nm, 0)),
                "tc": len(t_ctr),
                "sc": len(s_ctr),
                "t": [[k, v] for k, v in t_ctr.most_common(top_k)],
                "s": [[k, v] for k, v in s_ctr.most_common(top_k)],
                "ch": [[b, ci, v] for (b, ci), v in self.chapters[nm].most_common(4 if cnt >= 10 else 2)],
                "h": self.samples[nm][:4 if cnt >= 10 else 2],
            }
            if self.scope in ("bukhari", "muslim", "both"):
                rec["bk"] = len(self.bk_hadiths[nm])
                rec["ms"] = len(self.ms_hadiths[nm])
            elif self.scope == "all9":
                rec["bc"] = len(self.books_seen[nm])
                rec["bk"] = len(self.bk_hadiths[nm])
                rec["ms"] = len(self.ms_hadiths[nm])
            out_list.append(rec)

        # Pre-compute exact Arabic alphabetical order indices ('ao') for instant O(N) name_asc / name_desc!
        norm_ar = ns["norm_ar"]
        alpha_order = sorted(
            range(len(out_list)),
            key=lambda i: (norm_ar(out_list[i]["n"]), out_list[i]["n"]),
        )

        return {
            "scope": self.scope,
            "parsedHadiths": self.parsed_hadiths,
            "uniqueNarrators": len(self.hadiths),
            "totalEdges": self.total_edges,
            "ao": alpha_order,
            "list": out_list,
        }

both_agg = ScopeAggregator("both")
all9_agg = ScopeAggregator("all9")

print("=== Building Complete Aggregated Narrator Statistics for ALL 9 Books + Both + All9 ===")
for bk, compiler, dy, tb, path in BOOK_ORDER:
    d = json.loads(path.read_text(encoding="utf-8"))
    agg = ScopeAggregator(bk)
    agg.branches = load_tree_branch_counts(bk)
    for k, v in agg.branches.items():
        all9_agg.branches[k] += v
        if bk in ("bukhari", "muslim"):
            both_agg.branches[k] += v

    for h in d.get("hadiths", []):
        ar = str(h.get("arabic") or "").strip()
        if not ar:
            continue
        hid = int(h.get("idInBook") or h.get("id") or 0)
        cid = normalize_ch_id(bk, h.get("chapterId", 0))
        chains = parse_chains(ar, compiler)
        if chains:
            agg.add_hadith(bk, compiler, cid, hid, chains)
            all9_agg.add_hadith(bk, compiler, cid, hid, chains)
            if bk in ("bukhari", "muslim"):
                both_agg.add_hadith(bk, compiler, cid, hid, chains)

    exported = agg.export(min_count=1)
    out_file = RIJAL_DIR / f"{bk}.json"
    out_file.write_text(json.dumps(exported, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    # Keep legacy top-level bukhari/muslim files synced too
    if bk in ("bukhari", "muslim"):
        (DATA_DIR / f"rijal_{bk}.json").write_text(
            json.dumps(exported, ensure_ascii=False, separators=(",", ":")), encoding="utf-8"
        )
    top3 = [(x["n"], x["c"], x["br"]) for x in exported["list"][:4] if x["n"] != compiler][:3]
    print(f"  {bk:9s}: {exported['parsedHadiths']:5d} hadiths | {exported['uniqueNarrators']:4d} unique narrators | {out_file.stat().st_size/1024:6.1f} KB | top3={top3}")

for agg in (both_agg, all9_agg):
    exported = agg.export(min_count=1)
    out_file = RIJAL_DIR / f"{agg.scope}.json"
    out_file.write_text(json.dumps(exported, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    if agg.scope == "both":
        (DATA_DIR / "rijal_both.json").write_text(
            json.dumps(exported, ensure_ascii=False, separators=(",", ":")), encoding="utf-8"
        )
    top3 = [(x["n"], x["c"], x["br"]) for x in exported["list"][:5] if not x["n"].startswith("الإمام ")][:3]
    print(f"  {agg.scope:9s}: {exported['parsedHadiths']:5d} hadiths | {exported['uniqueNarrators']:4d} unique narrators | {out_file.stat().st_size/1024:6.1f} KB | top3={top3}")

# Build compressed hadith_indexes_v6_1.zip for quds-apps-data!
out_zip = SCRATCH / "hadith_indexes_v6_1.zip"
zip_files = [
    ("grades.json", DATA_DIR / "grades.json"),
    ("matn_sim.json", DATA_DIR / "matn_sim.json"),
    ("rijal_meta.json", DATA_DIR / "rijal_meta.json"),
] + [
    (f"trees/{b[0]}.json", TREES_DIR / f"{b[0]}.json") for b in BOOK_ORDER
] + [
    (f"rijal/{sc}.json", RIJAL_DIR / f"{sc}.json")
    for sc in [b[0] for b in BOOK_ORDER] + ["both", "all9"]
]

with zipfile.ZipFile(out_zip, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
    for arc, full in zip_files:
        zf.write(full, arcname=arc)

zsz = out_zip.stat().st_size
print(f"\nBuilt {out_zip.name}: {zsz} bytes ({zsz/1024:.1f} KB / {zsz/1048576:.2f} MB) in {time.time()-t0:.1f}s")
