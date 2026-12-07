"""seller type: individual sellers alongside registered businesses

Revision ID: b8c9d0e1f2a3
Revises: a7b8c9d0e1f2
Create Date: 2026-12-07 23:30:00.000000

Every existing seller becomes an individual, except those already business-verified.
"""
from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = 'b8c9d0e1f2a3'
down_revision: str | Sequence[str] | None = 'a7b8c9d0e1f2'
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.add_column('seller_profiles', sa.Column('seller_type', sa.String(length=20), nullable=False,
                                               server_default='individual'))
    op.execute("UPDATE seller_profiles SET seller_type = 'business' WHERE verification_level = 'business_verified'")


def downgrade() -> None:
    op.drop_column('seller_profiles', 'seller_type')
