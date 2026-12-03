#!/usr/bin/env python3
"""Stable release gate: strict by default, with a documented version-specific owner exception."""
import json
import re
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
coverage=json.loads((ROOT/"data/forever/profession_coverage.json").read_text())
version=re.search(r"^## Version: (.+)$",(ROOT/"clients/forever/manifest/WayForth.toc").read_text(),re.M)[1].strip()
expected={"alchemy","blacksmithing","cooking","enchanting","engineering","first-aid","leatherworking","tailoring"}
if coverage.get("client")!="forever" or not str(coverage.get("build","")).startswith("1.60.1."):
    raise SystemExit("Release blocked: missing Forever build provenance.")
blockers=[]
gaps={}
for slug in sorted(expected):
    row=(coverage.get("professions") or {}).get(slug) or {}
    if not row.get("verifiedOrangeRecipes") or row.get("missingOrangeOrYellowBands") is None:
        blockers.append("Unverified recipe inventory for "+slug)
        continue
    if row["missingOrangeOrYellowBands"]:
        gaps[slug]=row["missingOrangeOrYellowBands"]
approval=ROOT/"data/forever/release_qa_approval.json"
qa_ok=False
if approval.is_file():
    result=json.loads(approval.read_text())
    qa_ok=(result.get("approved") is True and result.get("clientBuild")==coverage["build"]
           and bool(result.get("reviewedBy") and result.get("reviewedAt") and result.get("evidence")))
exception_path=ROOT/"data/forever/release_owner_exception.json"
exception=json.loads(exception_path.read_text()) if exception_path.is_file() else {}
notes_path=ROOT/"docs/releases"/("forever-"+version+".md")
notes=notes_path.read_text() if notes_path.is_file() else ""
exception_ok=(version=="1.2.0" and exception.get("version")==version
    and exception.get("clientBuild")==coverage["build"]
    and exception.get("authorizedBy")=="repository owner"
    and exception.get("authorizedAt")=="2026-12-02"
    and exception.get("authorization")=="do what it takes to get this to release"
    and exception.get("acceptedOfflineGaps")==gaps
    and gaps=={"engineering":[[52,54]],"first-aid":[[45,49],[75,79]]}
    and exception.get("runtimeFallback")=="live-only scoped green fallback"
    and exception.get("manualQA")=="not independently verified"
    and all(s in notes for s in ("52–54","45–49","75–79","green","in-game QA pending")))
if not exception_ok:
    if gaps: blockers.append("Verified orange/yellow coverage missing: "+str(gaps))
    if not qa_ok: blockers.append("Actual Forever in-game QA approval is absent or incomplete.")
if blockers:
    raise SystemExit("Release blocked:\n- "+"\n- ".join(blockers))
if exception_ok:
    print("Owner-authorized 1.2.0 release exception: exact offline gaps disclosed; live-only fallback, in-game QA pending. NOT an in-game QA certification.")
else:
    print("Forever release gate passed: verified source coverage and in-game QA.")
