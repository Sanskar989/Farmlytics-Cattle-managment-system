$ErrorActionPreference = "Stop"

$BUCKET_NAME="farmlytics-eks-terraform-state"
$REGION="ap-south-1"

echo "Creating S3 bucket: $BUCKET_NAME"
aws s3api create-bucket --bucket "$BUCKET_NAME" --region "$REGION" --create-bucket-configuration LocationConstraint="$REGION"

echo "Enabling versioning on S3 bucket..."
aws s3api put-bucket-versioning --bucket "$BUCKET_NAME" --versioning-configuration Status=Enabled

$encryptionConfig = @"
{
    "Rules": [
        {
            "ApplyServerSideEncryptionByDefault": {
                "SSEAlgorithm": "aws:kms"
            },
            "BucketKeyEnabled": true
        }
    ]
}
"@

$encryptionConfig | Out-File -FilePath ssec.json -Encoding ascii

echo "Enabling encryption on S3 bucket..."
aws s3api put-bucket-encryption --bucket "$BUCKET_NAME" --server-side-encryption-configuration file://ssec.json

echo "Blocking public access on S3 bucket..."
aws s3api put-public-access-block --bucket "$BUCKET_NAME" --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

Remove-Item ssec.json -Force

echo "Backend setup complete!"
