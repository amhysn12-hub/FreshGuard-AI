"""Validate the local bridge contract independently of the ML runtime."""
from math import isfinite
from sqlalchemy import select
from app.models.monitoring import readings as R

LABELS = ("Healthy","Anthracnose","Black Pox","Powdery Mildew")
STATES = ("observe","watch","review","priority")
ACTIONS = dict(zip(STATES,("continue_monitoring","inspect_frame","request_inspection","prioritize_inspection")))
ACTIONS["unknown"] = "check_view"
TEXT = {
    "observe": ("استمرار المراقبة","Continue monitoring"),
    "watch": ("ظهور علامات تستدعي مراجعة الصورة","Inspect the frame for visible signs"),
    "review": ("طلب فحص الشحنة","Request inspection"),
    "priority": ("إعطاء أولوية لفحص الشحنة","Prioritize inspection"),
    "unknown": ("وضوح المشهد غير كافٍ للتقييم","Insufficient visual evidence"),
    "Healthy": ("سليم ظاهريًا","Visually healthy"),
    "Anthracnose": ("اشتباه بالأنثراكنوز","Suspected anthracnose"),
    "Black Pox": ("اشتباه بالجدري الأسود","Suspected black pox"),
    "Powdery Mildew": ("اشتباه بالبياض الدقيقي","Suspected powdery mildew"),
    "uncertain": ("غير مؤكد","Uncertain"),
    "ratio": ("نسبة الاشتباه بين الحبات المصنفة","Flagged share of classified apples"),
}


def validated(row, previous):
    counts = row["counts"]
    if (set(counts) != {*LABELS,"uncertain"} or row["mode"]!="replay"
            or any(type(v) is not int or not 0<=v<=100000 for v in counts.values())
            or type(row["regions"]) is not int or sum(counts.values())!=row["regions"]
            or any(key in row for key in ("science","decision","air_c","target_c","ripeness_pct"))):
        raise ValueError("Invalid apple counts")
    n = row["regions"]
    known = n-counts["uncertain"]
    suspect = known-counts["Healthy"]
    ratio = suspect/known if known else None
    usable = known>=20 and known>=.8*n
    old = previous or {}
    floor = min(old["ratio"],ratio) if usable and old.get("quality")=="ok" else 0
    status = ("unknown" if not usable else "priority" if floor>=.15 else
              "review" if floor>=.05 else "watch" if suspect else "observe")
    expected = dict(version=1,known=known,suspected=suspect,ratio=ratio,
                    quality="ok" if usable else "insufficient",status=status,
                    event=status if status!="observe" and status!=old.get("status") else "",
                    action=ACTIONS[status])
    if row["apple_assessment"]!=expected:
        raise ValueError("Inconsistent apple decision")
    return expected


def persist_apple(db, common, row, previous):
    a = validated(row,previous)
    db.execute(R.insert().values(**common,product="apple",quality_status=a["quality"],
               uncertain_count=row["counts"]["uncertain"],apple_assessment=a,
               disease_counts={k:row["counts"][k] for k in LABELS}))
    return a


def report(rows):
    valid = [r for r in rows if r["quality_status"]=="ok"]
    return dict(first=rows[0],last=rows[-1],usable_frames=len(valid),
                peak=max((r["apple_assessment"]["ratio"] for r in valid),default=None),
                highest=max((r["apple_assessment"]["status"] for r in valid),
                            key=STATES.index,default="unknown"),
                events=[dict(second=r["elapsed_seconds"],status=r["apple_assessment"]["event"])
                        for r in rows if r["apple_assessment"]["event"]])
