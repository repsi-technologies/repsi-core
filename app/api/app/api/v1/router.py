from fastapi import APIRouter
from app.api.v1.auth import router as auth_router
from app.api.v1.users import router as users_router
from app.api.v1.workspaces import router as workspaces_router
from app.api.v1.members import router as members_router
from app.api.v1.memberships import router as memberships_router
from app.api.v1.attendance import router as attendance_router
from app.api.v1.events import router as events_router
from app.api.v1.kiosk import manage_router as kiosk_manage_router, router as kiosk_router
from app.api.v1.trainers import router as trainers_router
from app.api.v1.classes import router as classes_router
from app.api.v1.appointments import router as appointments_router
from app.api.v1.offers import router as offers_router
from app.api.v1.documents import router as documents_router
from app.api.v1.support import admin_router as support_admin_router, router as support_router
from app.api.v1.workouts import router as workouts_router
from app.api.v1.fitness import router as fitness_router
from app.api.v1.nutrition import chat_router, router as nutrition_router
from app.api.v1.coaching import router as coaching_router
from app.api.v1.coach import router as coach_router
from app.api.v1.staff_attendance import router as staff_attendance_router
from app.api.v1.payments import router as payments_router
from app.api.v1.expenses import router as expenses_router
from app.api.v1.reports import router as reports_router
from app.api.v1.dashboard import router as dashboard_router
from app.api.v1.biometric import router as biometric_router
from app.api.v1.invitations import router as invitations_router
from app.api.v1.superadmin import router as superadmin_router
from app.api.v1.machines import router as machines_router
from app.api.v1.crm import router as crm_router
from app.api.v1.meta_leads import public_router as meta_public_router, router as meta_leads_router
from app.api.v1.websites import router as websites_router
from app.api.v1.notifications import router as notifications_router
from app.api.v1.search import router as search_router
from app.api.v1.health import router as health_router
from app.api.v1.billing import router as billing_router
from app.api.v1.saas_billing import router as saas_billing_router
from app.api.v1.organization import audit_router, branches_router, onboarding_router, organization_router, team_router

from app.api.v1.communications import broadcasts_router, deliveries_router, templates_router
from app.api.v1.superadmin_admins import audit_router as sa_audit_router, router as sa_admins_router
from app.api.v1.superadmin_commerce import router as sa_commerce_router
from app.api.v1.superadmin_comms import router as sa_comms_router, user_router as platform_comms_router
from app.api.v1.superadmin_gym_controls import router as sa_gym_controls_router
from app.api.v1.superadmin_platform import (feature_eval_router, features_router as sa_features_router, gyms_router as sa_gyms_router,
                                            public_router as platform_public_router, router as sa_control_router, system_router as sa_system_router)
from app.api.v1.superadmin_users import router as sa_users_router

api_router = APIRouter()

api_router.include_router(auth_router)
api_router.include_router(users_router)
api_router.include_router(workspaces_router)
api_router.include_router(members_router)
api_router.include_router(memberships_router)
api_router.include_router(kiosk_manage_router)  # before /attendance/{id} routes
api_router.include_router(attendance_router)
api_router.include_router(kiosk_router)
api_router.include_router(events_router)
api_router.include_router(trainers_router)
api_router.include_router(classes_router)
api_router.include_router(appointments_router)
api_router.include_router(offers_router)
api_router.include_router(documents_router)
api_router.include_router(support_router)
api_router.include_router(support_admin_router)
api_router.include_router(workouts_router)
api_router.include_router(fitness_router)
api_router.include_router(nutrition_router)
api_router.include_router(chat_router)
api_router.include_router(coaching_router)
api_router.include_router(coach_router)
api_router.include_router(staff_attendance_router)
api_router.include_router(payments_router)
api_router.include_router(expenses_router)
api_router.include_router(reports_router)
api_router.include_router(dashboard_router)
api_router.include_router(biometric_router)
api_router.include_router(invitations_router)
api_router.include_router(superadmin_router)
api_router.include_router(machines_router)
api_router.include_router(crm_router)
api_router.include_router(meta_leads_router)
api_router.include_router(meta_public_router)
api_router.include_router(websites_router)
api_router.include_router(notifications_router)
api_router.include_router(search_router)
api_router.include_router(health_router)
api_router.include_router(billing_router)
api_router.include_router(saas_billing_router)
api_router.include_router(onboarding_router)
api_router.include_router(organization_router)
api_router.include_router(branches_router)
api_router.include_router(team_router)
api_router.include_router(audit_router)
api_router.include_router(broadcasts_router)
api_router.include_router(templates_router)
api_router.include_router(deliveries_router)
from app.api.v1.ai import router as ai_router  # noqa: E402
from app.api.v1.personal import router as personal_router  # noqa: E402
from app.api.v1.physique import router as physique_router  # noqa: E402

api_router.include_router(ai_router)
api_router.include_router(personal_router)
api_router.include_router(physique_router)
from app.api.v1.shop import router as shop_router  # noqa: E402

api_router.include_router(shop_router)
from app.api.v1.site_content import admin_router as sa_site_content_router, router as site_content_router  # noqa: E402

api_router.include_router(site_content_router)
api_router.include_router(sa_site_content_router)
from app.api.v1.app_release import router as app_release_router  # noqa: E402
from app.api.v1.member_sections import router as member_sections_router  # noqa: E402

api_router.include_router(member_sections_router)

api_router.include_router(app_release_router)

for _r in (sa_admins_router, sa_audit_router, sa_users_router, sa_comms_router, platform_comms_router, sa_control_router,
           sa_gyms_router, sa_gym_controls_router, sa_features_router, sa_system_router, sa_commerce_router, platform_public_router, feature_eval_router):
    api_router.include_router(_r)
