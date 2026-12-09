"""Home page promo banners, editable in admin. Seeded with the two banners that were hard-coded.

Revision ID: f2a3b4c5d6e7
Revises: e1f2a3b4c5d6
"""

import uuid

import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

from alembic import op

revision = "f2a3b4c5d6e7"
down_revision = "e1f2a3b4c5d6"
branch_labels = None
depends_on = None


def upgrade() -> None:
    table = op.create_table(
        "home_banners",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column("eyebrow", sa.String(40)),
        sa.Column("title", sa.String(120), nullable=False),
        sa.Column("body", sa.String(300)),
        sa.Column("cta_label", sa.String(40)),
        sa.Column("link_url", sa.String(500), nullable=False),
        sa.Column("theme", sa.String(12), nullable=False, server_default="forest"),
        sa.Column("image_url", sa.String(500)),
        sa.Column("image_key", sa.String(300)),
        sa.Column("sort_order", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("is_active", sa.Boolean(), nullable=False, server_default=sa.true()),
        sa.Column("starts_at", sa.DateTime(timezone=True)),
        sa.Column("ends_at", sa.DateTime(timezone=True)),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.CheckConstraint("theme IN ('forest', 'lime', 'light')", name=op.f("ck_home_banners_theme")),
        sa.CheckConstraint("ends_at IS NULL OR starts_at IS NULL OR ends_at > starts_at",
                           name=op.f("ck_home_banners_window")),
    )
    op.create_index("ix_home_banners_active_order", "home_banners", ["is_active", "sort_order"])
    op.bulk_insert(table, [
        {"id": uuid.uuid4(), "eyebrow": "Buyer Protection", "sort_order": 0, "theme": "forest", "is_active": True,
         "title": "Your money is safeguarded until you confirm delivery",
         "body": "Pay with Goods.ng Protected Checkout. If the item doesn't arrive or isn't as described, we step in.",
         "cta_label": "Learn how it works", "link_url": "/buyer-protection"},
        {"id": uuid.uuid4(), "eyebrow": "Goods Flex", "sort_order": 1, "theme": "lime", "is_active": True,
         "title": "Buy now, pay in 3 or 6 monthly instalments",
         "body": "Pay 40% today, then spread the 60% balance over 3 or 6 months at 3% per month. "
                 "Financing by our licensed lending partner, subject to approval.",
         "cta_label": "Check eligibility", "link_url": "/flex/about"},
    ])


def downgrade() -> None:
    op.drop_index("ix_home_banners_active_order", table_name="home_banners")
    op.drop_table("home_banners")
