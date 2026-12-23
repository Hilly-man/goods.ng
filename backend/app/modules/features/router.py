"""Public list of the features that are live or coming soon, for the website and apps."""

from fastapi import APIRouter, Response

from app.core.config import settings
from app.core.features import LABELS

router = APIRouter(tags=["features"])


@router.get("/features")
def features(response: Response) -> dict:
    response.headers["Cache-Control"] = "public, max-age=60"
    return {
        "coming_soon": [f for f in LABELS if f in settings.coming_soon],
        "labels": LABELS,
    }
