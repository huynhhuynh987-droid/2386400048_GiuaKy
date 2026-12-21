from fastapi import APIRouter

from app.api.routes import (
    attempts,
    exams,
    items,
    login,
    private,
    statistics,
    users,
    utils,
)
from app.core.config import settings

api_router = APIRouter()
api_router.include_router(login.router)
api_router.include_router(users.router)
api_router.include_router(utils.router)
api_router.include_router(items.router)
api_router.include_router(exams.router)
api_router.include_router(attempts.router)
api_router.include_router(statistics.router)


if settings.FASTAPI_ENV == "development":
    api_router.include_router(private.router)
