#!/usr/bin/env bash
# Create a Compute Engine VM for T3 Code. Run from a machine with gcloud signed in.
#
# This script adds no firewall rules. Note the VM still gets an external IP and the default
# network's `default-allow-ssh` rule (port 22 from anywhere). See docs/cost-and-safety.md
# ("Network exposure") to restrict it. Phone access uses T3 Connect or Tailscale, which are
# outbound connections.
#
# The VM runs with NO service account, so code on it (including agents) cannot obtain GCP
# credentials from the metadata server.
#
# Usage: PROJECT_ID=my-project [ZONE=us-central1-a] [MACHINE=e2-standard-2] [DISK_GB=50] ./scripts/gcp-create-vm.sh
set -euo pipefail

: "${PROJECT_ID:?Set PROJECT_ID to your GCP project id}"
ZONE="${ZONE:-us-central1-a}"
MACHINE="${MACHINE:-e2-standard-2}"
DISK_GB="${DISK_GB:-50}"
NAME="${NAME:-t3code-vm}"

echo "Creating $NAME ($MACHINE, ${DISK_GB} GB) in $ZONE, project $PROJECT_ID"

gcloud services enable compute.googleapis.com --project "$PROJECT_ID"

gcloud compute instances create "$NAME" \
  --project "$PROJECT_ID" \
  --zone "$ZONE" \
  --machine-type "$MACHINE" \
  --image-family ubuntu-2404-lts-amd64 \
  --image-project ubuntu-os-cloud \
  --boot-disk-size "${DISK_GB}GB" \
  --boot-disk-type pd-balanced \
  --no-service-account \
  --no-scopes

cat <<EOF

Done. Next:
  gcloud compute ssh $NAME --zone $ZONE --project $PROJECT_ID

Stop when idle (disk is still billed):
  gcloud compute instances stop $NAME --zone $ZONE --project $PROJECT_ID
Start again:
  gcloud compute instances start $NAME --zone $ZONE --project $PROJECT_ID

Read docs/cost-and-safety.md before relying on this VM (SSH exposure, budget, teardown).
EOF
