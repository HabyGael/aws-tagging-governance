# AWS Tagging Governance: Find, Stop and Terminate Resources by Tag

🇫🇷 [Version française](README.fr.md)

## The problem
In a shared AWS account, dozens of instances run side by side for different projects and environments. Without a tagging convention, nobody knows who owns what, costs cannot be split by project, and forgotten servers keep running. In this lab (AWS re/Start, lab 188), I used **tags** to find resources, act on them in bulk, and enforce a simple governance rule: **every instance must have an `Environment` tag, or it is terminated**.

## What I did
1. **Queried instances by tag** with the AWS CLI and JMESPath (`Project`, `Environment`, `Version`)
2. **Stopped and restarted** all development instances of a project with a tag filter
3. **Wrote my own Bash script**, [`terminate-noncompliant.sh`](scripts/terminate-noncompliant.sh), to enforce the tagging rule. The lab provided a PHP script; the challenge allowed any other approach, so I wrote it in Bash with the AWS CLI
4. **Worked around a blocked region** with a second script, [`stop-start-by-tags.sh`](scripts/stop-start-by-tags.sh), when the lab's script crashed

## How the tag-or-terminate rule works

![Tag-or-terminate decision flow](diagram.png)

The script compares two lists: **all** instances of the subnet, and those that **have** an `Environment` tag. The difference is the non-compliant instances. Nothing is terminated without a human confirmation.

## Step by step

### 1. Finding resources by tag
A single CLI command with JMESPath returns only the useful information (ID, Availability Zone, Project, Environment, Version) for the instances of one project and one environment:

![Filter by tags](captures/01-filter-by-tags.png)

### 2. Stopping by tag across regions
The lab's `stopinator` script loops over every AWS region and stops the instances that match the tags:

![Stopinator across regions](captures/02-stopinator-regions.png)

### 3. Enforcing the rule with my script
My script lists the 7 instances of the subnet, finds the 5 that have an `Environment` tag, and identifies **2 non-compliant instances**. It asks for confirmation before acting:

![Tag-or-terminate run](captures/05-tag-or-terminate-run.png)

After confirmation, only the 2 non-compliant instances are terminated (`shutting-down`). The 5 compliant ones are untouched:

![Termination result](captures/06-terminate-result.png)

## A real problem I solved
When I did the lab a second time, the `stopinator` script crashed immediately.

| Step | What happened |
|---|---|
| **Symptom** | `UnauthorizedOperation`, status 403, on `ec2:DescribeInstances`, *"with an explicit deny in a service control policy"*, in region `ap-south-1`. No instance was stopped. |
| **Cause** | The script loops over all regions and starts with `ap-south-1`, which the lab account blocks with a **service control policy (SCP)**. The PHP error stops the whole script, so it never reaches `us-east-1`, where my instances are. |
| **Fix** | I targeted only `us-east-1` with the AWS CLI, which I later turned into [`stop-start-by-tags.sh`](scripts/stop-start-by-tags.sh). |
| **Check** | The two development instances went to `Stopping`; the other instances stayed `Running`. |

![SCP explicit deny](captures/03-scp-explicit-deny.png)

![Instances stopping](captures/04-instances-stopping.png)

In that second run, I then ran the tag-or-terminate step on the subnet: two instances ended up `Terminated`, the others kept running.

![Instances terminated](captures/07-instances-terminated.png)

**What I learned:** an explicit `Deny` in an SCP overrides every permission, even for an administrator. And a script that loops over regions should handle errors per region instead of stopping at the first failure.

## Why tags matter

| Use | Example |
|---|---|
| **Cost allocation** | Split the bill by project, department or environment in Cost Explorer |
| **Automation** | Stop development servers every evening, start them every morning |
| **Governance** | Find and remove resources that do not follow the company convention |
| **Access control** | IAM policies that allow actions only on resources with a given tag |

A tag is a **key** (the category, e.g. `Environment`) and a **value** (e.g. `development`). A common convention matters: if one team writes `Dev` and another `development`, filters and scripts silently miss resources.

## Scripts

| Script | What it does |
|---|---|
| [`terminate-noncompliant.sh`](scripts/terminate-noncompliant.sh) | Terminates, after confirmation, the instances of a subnet without an `Environment` tag |
| [`stop-start-by-tags.sh`](scripts/stop-start-by-tags.sh) | Stops or starts the instances matching a `Project` and an `Environment` tag, in one region |

```bash
./scripts/terminate-noncompliant.sh subnet-0123456789abcdef0
./scripts/stop-start-by-tags.sh stop ERPSystem development us-east-1
```

Both scripts pass [ShellCheck](https://www.shellcheck.net/). The screenshots show the version I ran during the lab, which displayed its messages in French.

## What I would do differently in production
- Enforce mandatory tags **before** creation with **tag policies** (AWS Organizations) or an SCP, rather than terminating afterwards
- Detect non-compliant resources continuously with **AWS Config** (`required-tags` rule)
- Run the stop/start schedule with **EventBridge Scheduler** or **AWS Instance Scheduler** instead of by hand
- Never terminate automatically without a grace period: tag the instance first, notify its owner, then terminate
- Handle errors per region in multi-region scripts

---
*Project completed as part of the AWS re/Start program. The lab instructions and the provided PHP scripts belong to AWS; this repository contains my own scripts and results.*
