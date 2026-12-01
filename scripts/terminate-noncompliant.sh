#!/bin/bash
# terminate-noncompliant.sh
# Tag-or-terminate: finds the EC2 instances of a subnet that do NOT have an
# "Environment" tag and terminates them after confirmation.
# Written in Bash with the AWS CLI instead of the PHP script provided in the lab.
#
# Usage: ./terminate-noncompliant.sh <subnet-id>

set -euo pipefail

SUBNET_ID="${1:-}"
if [ -z "$SUBNET_ID" ]; then
  echo "Usage: $0 <subnet-id>"
  exit 1
fi
echo "Target subnet: $SUBNET_ID"

# 1. Every running or stopped instance in the subnet
ALL=$(aws ec2 describe-instances \
  --filters "Name=subnet-id,Values=$SUBNET_ID" \
            "Name=instance-state-name,Values=running,stopped" \
  --query 'Reservations[].Instances[].InstanceId' \
  --output text | tr '\t' '\n' | sort)

echo
echo "All instances in the subnet:"
echo "$ALL"

# 2. The instances that DO have an Environment tag (any value)
TAGGED=$(aws ec2 describe-instances \
  --filters "Name=subnet-id,Values=$SUBNET_ID" \
            "Name=instance-state-name,Values=running,stopped" \
            "Name=tag-key,Values=Environment" \
  --query 'Reservations[].Instances[].InstanceId' \
  --output text | tr '\t' '\n' | sort)

echo
echo "Instances with an Environment tag:"
echo "$TAGGED"

# 3. Non-compliant instances = all instances minus the tagged ones
NONCOMPLIANT=$(comm -23 <(echo "$ALL") <(echo "$TAGGED") | sed '/^$/d')

echo
if [ -z "$NONCOMPLIANT" ]; then
  echo "All instances are compliant. Nothing to terminate."
  exit 0
fi
echo "NON-compliant instances (no Environment tag):"
echo "$NONCOMPLIANT"

# 4. Human confirmation before any destructive action
echo
read -r -p "Terminate these instances? (y/n) " ANSWER
if [ "$ANSWER" != "y" ]; then
  echo "Cancelled. No instance was terminated."
  exit 0
fi

# shellcheck disable=SC2086  # word splitting is intended: one ID per argument
aws ec2 terminate-instances --instance-ids $NONCOMPLIANT
