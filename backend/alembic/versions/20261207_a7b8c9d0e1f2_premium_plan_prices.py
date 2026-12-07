"""raise Premium plan prices by ₦3,999

Revision ID: a7b8c9d0e1f2
Revises: f6a7b8c9d0e1
Create Date: 2026-12-07 23:00:00.000000

Only plans still at their previous default price are changed, so a price an admin has already set
is left alone. Existing subscriptions keep the amount they paid; the new prices apply to new
purchases and renewals.
"""
from collections.abc import Sequence
from decimal import Decimal

import sqlalchemy as sa

from alembic import op

revision: str = 'a7b8c9d0e1f2'
down_revision: str | Sequence[str] | None = 'f6a7b8c9d0e1'
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

# code: (old default, new default)
PRICES = {
    "premium_monthly": (Decimal("15000.00"), Decimal("18999.00")),
    "premium_quarterly": (Decimal("40000.00"), Decimal("43999.00")),
    "business_annual": (Decimal("150000.00"), Decimal("153999.00")),
}

_SQL = sa.text("UPDATE subscription_plans SET price = :new WHERE code = :code AND price = :old").bindparams(
    sa.bindparam("new", type_=sa.Numeric(18, 2)), sa.bindparam("old", type_=sa.Numeric(18, 2)))


def upgrade() -> None:
    for code, (old, new) in PRICES.items():
        op.execute(_SQL.bindparams(code=code, old=old, new=new))


def downgrade() -> None:
    for code, (old, new) in PRICES.items():
        op.execute(_SQL.bindparams(code=code, old=new, new=old))
