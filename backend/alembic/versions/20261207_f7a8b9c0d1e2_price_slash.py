"""price slash: optional compare-at ("was") price on listings

Revision ID: f7a8b9c0d1e2
Revises: f6a7b8c9d0e1
Create Date: 2026-12-07 20:00:00.000000

"""
from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = 'f7a8b9c0d1e2'
# Runs after the Goods Flex fees migration, which was created with the same original id on another branch.
down_revision: str | Sequence[str] | None = 'f6a7b8c9d0e1'
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.execute("ALTER TABLE products ADD COLUMN IF NOT EXISTS compare_at_price NUMERIC(18, 2)")


def downgrade() -> None:
    op.drop_column('products', 'compare_at_price')
