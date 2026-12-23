"""seller trust: ID duplicate hash, consent time, fraud suspension

Revision ID: c9d0e1f2a3b4
Revises: b8c9d0e1f2a3
Create Date: 2026-12-07
"""
import sqlalchemy as sa

from alembic import op

revision = "c9d0e1f2a3b4"
down_revision = "b8c9d0e1f2a3"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("seller_verifications", sa.Column("document_number_hash", sa.String(64), nullable=True))
    op.create_index("ix_seller_verifications_document_number_hash", "seller_verifications", ["document_number_hash"])
    op.add_column("seller_verifications", sa.Column("consented_at", sa.DateTime(timezone=True), nullable=True))
    op.add_column("seller_profiles", sa.Column("suspended_for_fraud", sa.Boolean(), nullable=False,
                                               server_default=sa.false()))


def downgrade() -> None:
    op.drop_column("seller_profiles", "suspended_for_fraud")
    op.drop_column("seller_verifications", "consented_at")
    op.drop_index("ix_seller_verifications_document_number_hash", "seller_verifications")
    op.drop_column("seller_verifications", "document_number_hash")
