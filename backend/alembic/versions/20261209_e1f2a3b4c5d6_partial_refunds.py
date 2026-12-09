"""Partial refunds: a dispute can split the money; escrow records how much went back to the buyer.

amount = seller_amount + platform_amount + refunded_amount. A partial refund comes out of the
seller's share; the platform's fees are unchanged.

Revision ID: e1f2a3b4c5d6
Revises: d0e1f2a3b4c5
"""

import sqlalchemy as sa

from alembic import op

revision = "e1f2a3b4c5d6"
down_revision = "d0e1f2a3b4c5"
branch_labels = None
depends_on = None


OLD_STATUS = "status IN ('open', 'under_review', 'resolved_buyer', 'resolved_seller', 'cancelled')"
NEW_STATUS = "status IN ('open', 'under_review', 'resolved_buyer', 'resolved_seller', 'resolved_split', 'cancelled')"


def upgrade() -> None:
    op.add_column("refunds", sa.Column("partial", sa.Boolean(), nullable=False, server_default=sa.false()))
    op.drop_constraint(op.f("ck_disputes_disputestatus"), "disputes", type_="check")
    op.create_check_constraint(op.f("ck_disputes_disputestatus"), "disputes", NEW_STATUS)
    op.add_column("escrow_transactions", sa.Column("refunded_amount", sa.Numeric(18, 2), nullable=False,
                                                   server_default="0"))
    op.drop_constraint(op.f("ck_escrow_transactions_split_consistent"), "escrow_transactions", type_="check")
    op.create_check_constraint(op.f("ck_escrow_transactions_split_consistent"), "escrow_transactions",
                               "amount = seller_amount + platform_amount + refunded_amount")
    op.create_check_constraint(op.f("ck_escrow_transactions_refund_not_negative"), "escrow_transactions", "refunded_amount >= 0")


def downgrade() -> None:
    op.execute("UPDATE disputes SET status = 'resolved_buyer' WHERE status = 'resolved_split'")
    op.drop_constraint(op.f("ck_disputes_disputestatus"), "disputes", type_="check")
    op.create_check_constraint(op.f("ck_disputes_disputestatus"), "disputes", OLD_STATUS)
    op.drop_column("refunds", "partial")
    op.drop_constraint(op.f("ck_escrow_transactions_refund_not_negative"), "escrow_transactions", type_="check")
    op.drop_constraint(op.f("ck_escrow_transactions_split_consistent"), "escrow_transactions", type_="check")
    op.execute("UPDATE escrow_transactions SET seller_amount = seller_amount + refunded_amount")
    op.create_check_constraint(op.f("ck_escrow_transactions_split_consistent"), "escrow_transactions", "amount = seller_amount + platform_amount")
    op.drop_column("escrow_transactions", "refunded_amount")
