"""Goods Flex booking/merchant fees and partner settlement tracking

Revision ID: f6a7b8c9d0e1
Revises: e5f6a7b8c9d0
Create Date: 2026-11-11 21:30:00.000000

"""
from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = 'f6a7b8c9d0e1'
down_revision: str | Sequence[str] | None = 'e5f6a7b8c9d0'
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.add_column('financing_agreements', sa.Column('booking_fee', sa.Numeric(18, 2), server_default='0', nullable=False))
    op.add_column('financing_agreements', sa.Column('merchant_fee', sa.Numeric(18, 2), server_default='0', nullable=False))
    op.add_column('financing_agreements', sa.Column('settlement_status', sa.String(length=20), server_default='pending', nullable=False))
    op.add_column('financing_agreements', sa.Column('settlement_reference', sa.String(length=120), nullable=True))
    op.add_column('financing_agreements', sa.Column('settled_at', sa.DateTime(timezone=True), nullable=True))
    op.add_column('financing_agreements', sa.Column('down_payment_paid_at', sa.DateTime(timezone=True), nullable=True))
    op.create_unique_constraint('uq_financing_agreements_settlement_reference', 'financing_agreements',
                                ['settlement_reference'])


def downgrade() -> None:
    op.drop_constraint('uq_financing_agreements_settlement_reference', 'financing_agreements', type_='unique')
    op.drop_column('financing_agreements', 'down_payment_paid_at')
    op.drop_column('financing_agreements', 'settled_at')
    op.drop_column('financing_agreements', 'settlement_reference')
    op.drop_column('financing_agreements', 'settlement_status')
    op.drop_column('financing_agreements', 'merchant_fee')
    op.drop_column('financing_agreements', 'booking_fee')
