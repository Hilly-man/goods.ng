"""repair: apply columns a database may have skipped because two branches shared revision f6a7b8c9d0e1

The Goods Flex fees migration (render-test) and the price slash migration (main) were both created as
f6a7b8c9d0e1. A database upgraded on either branch recorded that id while having only one of the two
changes. Price slash now has its own id; this migration adds whatever is still missing. Every step is
"if not exists", so it is a no-op on databases that already have everything.

Revision ID: d0e1f2a3b4c5
Revises: c9d0e1f2a3b4
Create Date: 2026-12-08
"""
from alembic import op

revision = "d0e1f2a3b4c5"
down_revision = "c9d0e1f2a3b4"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute("ALTER TABLE products ADD COLUMN IF NOT EXISTS compare_at_price NUMERIC(18, 2)")
    for ddl in (
        "booking_fee NUMERIC(18, 2) NOT NULL DEFAULT 0",
        "merchant_fee NUMERIC(18, 2) NOT NULL DEFAULT 0",
        "settlement_status VARCHAR(20) NOT NULL DEFAULT 'pending'",
        "settlement_reference VARCHAR(120)",
        "settled_at TIMESTAMP WITH TIME ZONE",
        "down_payment_paid_at TIMESTAMP WITH TIME ZONE",
    ):
        op.execute(f"ALTER TABLE financing_agreements ADD COLUMN IF NOT EXISTS {ddl}")
    op.execute("""
        DO $$ BEGIN
          IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'uq_financing_agreements_settlement_reference') THEN
            ALTER TABLE financing_agreements
              ADD CONSTRAINT uq_financing_agreements_settlement_reference UNIQUE (settlement_reference);
          END IF;
        END $$;
    """)


def downgrade() -> None:
    pass  # nothing to undo: the columns belong to the two original migrations
