from unittest.mock import Mock

import pytest

from app.core.config import Settings, settings
from app.integrations.storage import S3Storage


def test_s3_configuration_accepts_distinct_buckets():
    config = Settings(
        environment="staging",
        jwt_secret="j" * 32,
        otp_secret="o" * 32,
        data_encryption_key="d" * 32,
        cors_origins=["https://goods.ng"],
        frontend_url="https://goods.ng",
        admin_url="https://admin.goods.ng",
        storage_backend="s3",
        s3_bucket="goodsng-public",
        s3_private_bucket="goodsng-private",
        aws_default_region="eu-central-1",
        media_base_url="https://cdn.goods.ng",
    )

    config.validate_for_production()


def test_s3_configuration_requires_distinct_buckets_and_https_media_url():
    config = Settings(
        environment="staging",
        jwt_secret="j" * 32,
        otp_secret="o" * 32,
        data_encryption_key="d" * 32,
        cors_origins=["https://goods.ng"],
        frontend_url="https://goods.ng",
        admin_url="https://admin.goods.ng",
        storage_backend="s3",
        s3_bucket="goodsng-public",
        s3_private_bucket="goodsng-public",
        media_base_url="http://cdn.goods.ng",
    )

    with pytest.raises(RuntimeError) as error:
        config.validate_for_production()

    assert "S3_PRIVATE_BUCKET must differ from the public S3_BUCKET" in str(error.value)
    assert "AWS_DEFAULT_REGION is required" in str(error.value)
    assert "MEDIA_BASE_URL must be an HTTPS URL" in str(error.value)


def test_s3_private_upload_uses_private_bucket(monkeypatch):
    import boto3

    client = Mock()
    client_factory = Mock(return_value=client)
    monkeypatch.setattr(boto3, "client", client_factory)
    monkeypatch.setattr(settings, "s3_bucket", "goodsng-public")
    monkeypatch.setattr(settings, "s3_private_bucket", "goodsng-private")
    monkeypatch.setattr(settings, "s3_endpoint_url", "")
    monkeypatch.setattr(settings, "aws_default_region", "eu-central-1")

    storage = S3Storage()
    storage.put_private("kyc/document.webp", b"private-image", "image/webp")

    client_factory.assert_called_once_with("s3", endpoint_url=None, region_name="eu-central-1")
    assert client.put_object.call_args.kwargs == {
        "Bucket": "goodsng-private",
        "Key": "private/kyc/document.webp",
        "Body": b"private-image",
        "ContentType": "image/webp",
    }
