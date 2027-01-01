"""Super admin → Gyms to call: who looks stuck or about to leave, and why."""
import uuid
from datetime import datetime, timedelta, timezone

from app.models.attendance import Attendance
from app.models.billing import GymSubscription, SubscriptionPlan
from app.models.member import Member
from app.models.user import Workspace
from tests.test_shop import API, _solo, _superadmin, client
from tests.test_superadmin_control_center import _db

URL = f"{API}/superadmin/control/gyms-to-call"


def _gym(age=30, members=0, last_visit=None, status=None, trial_left=None, active=True) -> str:
    now, db = datetime.now(timezone.utc).replace(tzinfo=None), _db()
    try:
        tag = uuid.uuid4().hex[:10]
        ws = Workspace(name=f"Call {tag}", slug=f"call-{tag}", is_active=active, created_at=now - timedelta(days=age), phone="+919800000000")
        db.add(ws)
        db.flush()
        for n in range(members):
            db.add(Member(workspace_id=ws.id, first_name=f"M{n}", joined_date=now.date(), phone=f"9{uuid.uuid4().int % 10**9:09d}"))
        if last_visit is not None:
            db.add(Attendance(workspace_id=ws.id, check_in_time=now - timedelta(days=last_visit)))
        if status:
            plan = db.query(SubscriptionPlan).first()
            if plan is None:
                plan = SubscriptionPlan(id=uuid.uuid4().hex, code=f"p-{tag}", name="Plan")
                db.add(plan)
                db.flush()
            db.add(GymSubscription(id=uuid.uuid4().hex, workspace_id=ws.id, plan_id=plan.id, status=status,
                                   trial_ends_at=now + timedelta(days=trial_left, hours=1) if trial_left is not None else None))
        db.commit()
        return ws.id
    finally:
        db.close()


def test_each_reason_and_the_order():
    healthy = _gym(members=2, last_visit=1, status="active")
    fresh = _gym(age=1)
    closed = _gym(active=False)
    empty = _gym(age=10)
    never = _gym(age=10, members=1)
    quiet = _gym(members=3, last_visit=20, status="active")
    trial = _gym(members=1, last_visit=1, status="trialing", trial_left=2)
    worst = _gym(members=5, last_visit=40, status="expired")
    res = client.get(f"{URL}?limit=500", headers=_superadmin())
    assert res.status_code == 200, res.text
    rows = {g["id"]: g for g in res.json()["items"]}
    why = lambda i: [r["key"] for r in rows[i]["reasons"]]  # noqa: E731
    assert not {healthy, fresh, closed} & set(rows)
    assert why(empty) == ["no_members"] and why(never) == ["no_checkins"] and why(quiet) == ["quiet"]
    assert why(worst) == ["plan_ended", "quiet"]
    assert rows[trial]["reasons"][0]["text"] == "Trial ends in 2 days"
    assert rows[worst]["members"] == 5 and rows[worst]["phone"] == "+919800000000"
    order = list(rows)
    assert order.index(worst) < order.index(quiet) < order.index(empty)


def test_only_admins_who_may_see_gyms():
    assert client.get(URL).status_code == 401
    assert client.get(URL, headers=_solo()).status_code == 403
