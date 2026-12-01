#!/bin/bash
# stop-start-by-tags.sh
# Stops or starts every EC2 instance that matches a Project and an Environment
# tag, in ONE region only.
# I wrote it when the lab's "stopinator" PHP script crashed: it loops over all
# AWS regions and stopped at the first region blocked by a service control
# policy (ap-south-1), before ever reaching us-east-1.
#
# Usage: ./stop-start-by-tags.sh <stop|start> <project> <environment> [region]
# Example: ./stop-start-by-tags.sh stop ERPSystem development us-east-1

set -euo pipefail

ACTION="${1:-}"
PROJECT="${2:-}"
ENVIRONMENT="${3:-}"
REGION="${4:-us-east-1}"

if [[ "$ACTION" != "stop" && "$ACTION" != "start" ]] || [ -z "$PROJECT" ] || [ -z "$ENVIRONMENT" ]; then
  echo "Usage: $0 <stop|start> <project> <environment> [region]"
  exit 1
fi

# Stopping only makes sense for running instances, starting for stopped ones
if [ "$ACTION" = "stop" ]; then STATE=running; else STATE=stopped; fi

IDS=$(aws ec2 describe-instances --region "$REGION" \
  --filters "Name=tag:Project,Values=$PROJECT" \
            "Name=tag:Environment,Values=$ENVIRONMENT" \
            "Name=instance-state-name,Values=$STATE" \
  --query 'Reservations[].Instances[].InstanceId' \
  --output text)

if [ -z "$IDS" ]; then
  echo "No $STATE instance found for Project=$PROJECT, Environment=$ENVIRONMENT in $REGION."
  exit 0
fi

echo "Instances to $ACTION in $REGION: $IDS"
# shellcheck disable=SC2086  # word splitting is intended: one ID per argument
aws ec2 "${ACTION}-instances" --region "$REGION" --instance-ids $IDS
