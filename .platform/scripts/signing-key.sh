#!/usr/bin/env bash
# generated — edit in custom/, not here
# The key a build signs with: the cosign key pair in this repository's Actions secrets, or, where the repository
# variable COSIGN_KEY names a key in a cloud's KMS (awskms://, gcpkms:// or azurekms://), that key, which the job reaches
# with a token GitHub's OIDC issues it for that cloud alone, never a stored secret: AWS through the role
# COSIGN_AWS_ROLE in COSIGN_AWS_REGION, Google Cloud through the workload identity provider COSIGN_GCP_PROVIDER, as
# COSIGN_GCP_SERVICE_ACCOUNT where one is named, and Azure as the app COSIGN_AZURE_CLIENT_ID of tenant
# COSIGN_AZURE_TENANT_ID. Writes the key's reference as COSIGN_KEY_REF, and the cloud's settings for its SDK, to the
# job's environment.
set -euo pipefail

key="${COSIGN_KEY:-}"
if [[ -z "$key" ]]; then
  echo "COSIGN_KEY_REF=env://COSIGN_PRIVATE_KEY" >>"$GITHUB_ENV"
  exit 0
fi

token_file="$RUNNER_TEMP/oidc-token"

issue() {
  curl -fsS -H "Authorization: bearer $ACTIONS_ID_TOKEN_REQUEST_TOKEN" "$ACTIONS_ID_TOKEN_REQUEST_URL&audience=$1" |
    jq -er .value >"$token_file"
}

case "$key" in
  awskms://*)
    issue sts.amazonaws.com
    {
      echo "AWS_ROLE_ARN=${COSIGN_AWS_ROLE:?set the repository variable COSIGN_AWS_ROLE, the role the build signs as}"
      echo "AWS_REGION=${COSIGN_AWS_REGION:?set the repository variable COSIGN_AWS_REGION, the region of the key}"
      echo "AWS_WEB_IDENTITY_TOKEN_FILE=$token_file"
    } >>"$GITHUB_ENV"
    ;;
  gcpkms://*)
    provider="${COSIGN_GCP_PROVIDER:?set the repository variable COSIGN_GCP_PROVIDER, the workload identity provider}"
    issue "https://iam.googleapis.com/$provider"
    jq -n --arg audience "//iam.googleapis.com/$provider" --arg file "$token_file" --arg account "${COSIGN_GCP_SERVICE_ACCOUNT:-}" \
      '{type: "external_account", audience: $audience, subject_token_type: "urn:ietf:params:oauth:token-type:jwt",
        token_url: "https://sts.googleapis.com/v1/token", credential_source: {file: $file}}
       + (if $account == "" then {} else {service_account_impersonation_url:
          "https://iamcredentials.googleapis.com/v1/projects/-/serviceAccounts/\($account):generateAccessToken"} end)' \
      >"$RUNNER_TEMP/google-credentials.json"
    echo "GOOGLE_APPLICATION_CREDENTIALS=$RUNNER_TEMP/google-credentials.json" >>"$GITHUB_ENV"
    ;;
  azurekms://*)
    issue api://AzureADTokenExchange
    {
      echo "AZURE_CLIENT_ID=${COSIGN_AZURE_CLIENT_ID:?set the repository variable COSIGN_AZURE_CLIENT_ID, the app the build signs as}"
      echo "AZURE_TENANT_ID=${COSIGN_AZURE_TENANT_ID:?set the repository variable COSIGN_AZURE_TENANT_ID, its tenant}"
      echo "AZURE_FEDERATED_TOKEN_FILE=$token_file"
    } >>"$GITHUB_ENV"
    ;;
  *)
    echo "::error::COSIGN_KEY is $key, which names no KMS a build signs with here: awskms://, gcpkms:// or azurekms://"
    exit 1
    ;;
esac
echo "COSIGN_KEY_REF=$key" >>"$GITHUB_ENV"
