# NRM – Northline Retail Data Migration
**Portfolio case study · Business Project Analysis · Jira · Confluence · SQL**

> Northline Retail is a fictional company and all data is synthetic. I built this case study to practise the work of a business/technical project analyst on a cloud data-migration project. It does not describe a real employer or engagement.

## The scenario
A retailer is moving 20 scheduled data pipelines from an on-premises Hadoop cluster (HDFS/Hive) to Azure Databricks. Merchandising and supply chain teams rely on these pipelines for daily replenishment, store sales and supplier reports, so the migration has to happen without breaking reporting.

## What I did
| Area | Deliverable |
| --- | --- |
| **Planning in Jira** | Scrum project with 2 epics, 12 user stories with Given/When/Then acceptance criteria, 2 sprints with goals (39 story points), dependencies between stories |
| **Defect management** | 4 structured bugs (severity, steps to reproduce, expected vs actual, impact, evidence), each traced to the story where it was found |
| **Documentation in Confluence** | Project home, requirements traced to Jira, current vs future-state process map with gap analysis, job inventory (20 jobs, 3 waves), UAT plan with 8 test cases, decision log, weekly RAG status report |
| **SQL validation** | PostgreSQL scripts that rebuild "legacy" and "cloud" schemas and run 11 reconciliation checks (row counts, control totals, time zone, nulls, duplicates, join integrity); the 4 failures match the 4 Jira bugs |
| **AI requirement** | A user story for AI-generated summaries of failed job logs, with evaluation criteria (accuracy target, hallucination check) and mandatory human review |

## Screenshots

### Sprint board and backlog
![Sprint board](screenshots/01_board.png)
![Backlog with two sprints](screenshots/02_backlog.png)

### A user story with acceptance criteria and dependencies
![NRM-11 user story](screenshots/03_story_NRM-11.png)

### A bug found by SQL reconciliation, with evidence attached
![NRM-15 bug](screenshots/04_bug_NRM-15.png)

### Reconciliation summary: 11 checks, each failure linked to a Jira bug
![SQL reconciliation summary](screenshots/05_sql_recon_summary.png)

### Confluence space connected to the Jira project
![Confluence pages in Jira](screenshots/06_jira_docs_confluence.png)
![Project home](screenshots/07_confluence_project_home.png)
![Job inventory](screenshots/08_confluence_job_inventory.png)
![Weekly status report](screenshots/09_confluence_status_report.png)
![Top risks](screenshots/10_confluence_top_risks.png)

## SQL reconciliation results
| Defect (Jira) | Check that found it | Result |
| --- | --- | --- |
| NRM-15 Missing rows | Row count by load date, then by warehouse | 245 rows missing, all from warehouse WH-07 |
| NRM-16 Time-zone shift | Daily totals by local date | Timestamps stored in UTC; daily totals off by up to 3.2% |
| NRM-17 Duplicate keys | Duplicate purchase_order_id | 37 duplicates from a rerun; open-PO value +0.8% |
| NRM-18 Broken join | POs with no matching supplier | 12 supplier IDs with trailing spaces; blank names in the report |

Run it yourself (PostgreSQL 13+): see [`sql/README_SQL.md`](sql/README_SQL.md).

## Repository contents
```
README.md
screenshots/     Jira, Confluence and SQL result images
sql/             setup script + 5 reconciliation scripts
docs/            Confluence pages exported as PDF
```

## Tools
Jira (Scrum, backlog, sprints, links) · Confluence · PostgreSQL / DBeaver · Git/GitHub · Claude (AI assistant) for drafting and review

**How I used AI:** I worked with Claude as a drafting partner: it proposed the scenario, first drafts of the tickets and pages, and the SQL scripts. I set the goals, built and configured everything in Jira and Confluence, reviewed and edited the content, ran the SQL, checked every result against the Jira bugs, and made the final calls on scope, structure and wording.

## Author
**Matheus Andrade Ribeiro**, PMP · MBA (Duke University) · Business Analysis (Fanshawe College)
LinkedIn: *add your profile link here*
