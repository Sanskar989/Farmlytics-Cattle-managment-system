# =============================================================================
# Farmlytics - Full Automated Deployment Pipeline
# =============================================================================
# Usage:
#   .\deploy.ps1              -> terraform apply + deploy frontend + seed 30k data
#   .\deploy.ps1 -SkipApply   -> skip terraform apply, just deploy frontend + seed
#   .\deploy.ps1 -SeedCount 50000  -> inject 50k records instead of 30k
# =============================================================================

param(
    [switch]$SkipApply,
    [int]$SeedCount = 30000
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path

Write-Host ""
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host "  FARMLYTICS - Automated Deployment Pipeline" -ForegroundColor Cyan
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host ""

# -----------------------------------------------------------------
# STEP 0: Pre-Cleanup - Remove orphaned CloudWatch Log Groups
# -----------------------------------------------------------------
if (-not $SkipApply) {
    Write-Host "[0/5] Cleaning up orphaned CloudWatch Log Groups..." -ForegroundColor Yellow

    $prefixes = @("/aws/lambda/farmlytics", "/aws/apigateway/farmlytics")
    foreach ($prefix in $prefixes) {
        $logGroups = aws logs describe-log-groups --log-group-name-prefix $prefix --region ap-south-1 --query "logGroups[].logGroupName" --output text 2>$null
        if ($logGroups) {
            foreach ($lg in $logGroups.Split("`t")) {
                $lg = $lg.Trim()
                if ($lg) {
                    Write-Host "  Deleting: $lg" -ForegroundColor DarkYellow
                    aws logs delete-log-group --log-group-name $lg --region ap-south-1 2>$null
                }
            }
        }
    }
    Write-Host "[0/5] Cleanup complete." -ForegroundColor Green
}

# -----------------------------------------------------------------
# STEP 1: Terraform Apply
# -----------------------------------------------------------------
if (-not $SkipApply) {
    Write-Host "[1/5] Running terraform apply..." -ForegroundColor Yellow
    Push-Location $ProjectRoot
    terraform apply -auto-approve
    if ($LASTEXITCODE -ne 0) {
        Write-Host "ERROR: terraform apply failed!" -ForegroundColor Red
        Pop-Location
        exit 1
    }
    Pop-Location
    Write-Host "[1/5] Terraform apply completed successfully." -ForegroundColor Green
} else {
    Write-Host "[1/5] Skipping terraform apply." -ForegroundColor DarkGray
}

# -----------------------------------------------------------------
# STEP 2: Extract Terraform Outputs
# -----------------------------------------------------------------
Write-Host "[2/5] Extracting Terraform outputs..." -ForegroundColor Yellow
Push-Location $ProjectRoot

$API_URL       = terraform output -raw api_gateway_endpoint
$S3_WEBSITE    = terraform output -raw dashboard_website_endpoint
$DYNAMO_TABLE  = terraform output -raw dynamodb_table_name

# Extract bucket name from website URL
# "http://farmlytics-eks-cluster-dashboard-frontend.s3-website.ap-south-1.amazonaws.com"
$BUCKET_NAME   = $S3_WEBSITE -replace 'http://', '' -replace '\.s3-website.*', ''

Pop-Location

if ([string]::IsNullOrEmpty($API_URL) -or [string]::IsNullOrEmpty($BUCKET_NAME) -or [string]::IsNullOrEmpty($DYNAMO_TABLE)) {
    Write-Host "ERROR: Failed to extract Terraform outputs!" -ForegroundColor Red
    Write-Host "  API_URL:      $API_URL"
    Write-Host "  BUCKET_NAME:  $BUCKET_NAME"
    Write-Host "  DYNAMO_TABLE: $DYNAMO_TABLE"
    exit 1
}

Write-Host "  API Gateway:  $API_URL" -ForegroundColor DarkCyan
Write-Host "  S3 Bucket:    $BUCKET_NAME" -ForegroundColor DarkCyan
Write-Host "  DynamoDB:     $DYNAMO_TABLE" -ForegroundColor DarkCyan
Write-Host "[2/5] Outputs extracted." -ForegroundColor Green

# -----------------------------------------------------------------
# STEP 3: Patch Frontend with Dynamic API URL
# -----------------------------------------------------------------
Write-Host "[3/5] Patching frontend app.js with API URL..." -ForegroundColor Yellow

$appJsPath = Join-Path $ProjectRoot "frontend\js\app.js"
$appJsContent = Get-Content $appJsPath -Raw

# Build the replacement line
$newLine = 'const API_BASE_URL = window.FARMALYTICS_API_URL || window.FARMLYTICS_API_URL || "' + $API_URL + '";'

# Replace the existing API_BASE_URL line
$appJsContent = $appJsContent -replace 'const API_BASE_URL = .*?;', $newLine

Set-Content -Path $appJsPath -Value $appJsContent -NoNewline
Write-Host "  Injected URL: $API_URL" -ForegroundColor DarkCyan
Write-Host "[3/5] Frontend patched." -ForegroundColor Green

# -----------------------------------------------------------------
# STEP 4: Deploy Frontend to S3
# -----------------------------------------------------------------
Write-Host "[4/5] Deploying frontend to S3..." -ForegroundColor Yellow

# Ensure media/video exists
$mediaDir = Join-Path $ProjectRoot "frontend\media"
if (-not (Test-Path $mediaDir)) {
    New-Item -ItemType Directory -Force -Path $mediaDir | Out-Null
}

$videoSrc = Join-Path $ProjectRoot "D_X_Ray_Cow_Analytics_Video.mp4"
$videoDst = Join-Path $mediaDir "cattle_analytics.mp4"
if ((Test-Path $videoSrc) -and (-not (Test-Path $videoDst))) {
    Copy-Item $videoSrc $videoDst
    Write-Host "  Copied video to frontend/media/" -ForegroundColor DarkCyan
}

# Sync entire frontend directory to S3
$frontendDir = Join-Path $ProjectRoot "frontend"
aws s3 sync $frontendDir "s3://${BUCKET_NAME}/" --cache-control "no-cache" --delete
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Failed to sync frontend to S3!" -ForegroundColor Red
    exit 1
}
Write-Host "[4/5] Frontend deployed to s3://${BUCKET_NAME}/" -ForegroundColor Green

# -----------------------------------------------------------------
# STEP 5: Seed DynamoDB with Sample Data
# -----------------------------------------------------------------
Write-Host "[5/5] Seeding DynamoDB with $SeedCount records..." -ForegroundColor Yellow

$seedScript = Join-Path $ProjectRoot "seed_dynamodb.py"
python $seedScript --table $DYNAMO_TABLE --count $SeedCount
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Failed to seed DynamoDB!" -ForegroundColor Red
    exit 1
}
Write-Host "[5/5] DynamoDB seeded with $SeedCount records." -ForegroundColor Green

# -----------------------------------------------------------------
# DONE
# -----------------------------------------------------------------
Write-Host ""
Write-Host "=============================================" -ForegroundColor Green
Write-Host "  DEPLOYMENT COMPLETE!" -ForegroundColor Green
Write-Host "=============================================" -ForegroundColor Green
Write-Host ""
Write-Host "  Dashboard: $S3_WEBSITE" -ForegroundColor Cyan
Write-Host "  API:       $API_URL" -ForegroundColor Cyan
Write-Host "  Database:  $DYNAMO_TABLE with $SeedCount records" -ForegroundColor Cyan
Write-Host ""
