"""Goods Flex eligibility policy shared by listings and applications."""

from app.core.config import settings
from app.core.errors import AppError
from app.models import SellerProfile
from app.models.enums import VerificationLevel


def is_seller_eligible(seller: SellerProfile) -> bool:
    if not settings.bnpl_seller_gate_enabled:
        return True
    return (
        not seller.is_suspended
        and seller.verification_level in (VerificationLevel.IDENTITY, VerificationLevel.BUSINESS)
        and seller.completed_sales >= settings.bnpl_min_seller_sales
    )


def assert_seller_eligible(seller: SellerProfile) -> None:
    """Only KYC-verified sellers with a delivery track record may offer financed orders."""
    if is_seller_eligible(seller):
        return
    if seller.is_suspended:
        raise AppError("This seller is not currently accepting financed orders", code="bnpl_seller_ineligible")
    if seller.verification_level not in (VerificationLevel.IDENTITY, VerificationLevel.BUSINESS):
        raise AppError(
            "Goods Flex is available only for KYC-verified sellers. Complete identity or business verification first.",
            code="bnpl_seller_unverified",
        )
    raise AppError(
        f"Goods Flex unlocks after {settings.bnpl_min_seller_sales} completed sales. Build a delivery track record first.",
        code="bnpl_seller_track_record",
    )
