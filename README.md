# Supplier Performance Intelligence & Scorecard

**DEPI · Professional Data Analytics**

An end-to-end analytics project that brings supplier delivery, quality, inventory exposure and forecast coverage into one traceable decision-support workflow.

The project uses synthetic aerospace supply-chain data. Its purpose is to help procurement, quality and planning teams identify exceptions for investigation and understand the evidence behind each metric.

## Business questions

- Which suppliers should we investigate for late or incomplete delivery?
- Where do quality incidents and estimated scrap material values warrant follow-up?
- Which parts and sites show historical inventory exposure?
- Can available forecast scenarios be compared on the same observations?

## Workflow

```text
Source CSVs → Python preparation and checks → SQL Server warehouse
                                            → Power BI reporting
```

Python produces clean source-level datasets and analytical reference outputs. SQL Server loads the data into staging and a dimensional warehouse. Power BI provides interactive reporting; SQL reporting views support reconciliation.

## Findings from the supplied dataset

| Measure | Result | Interpretation |
| --- | ---: | --- |
| Purchase orders | 29,666 | One record per purchase order |
| On-time delivery | 44.15% | 13,098 orders received by the promised date |
| On time in full (OTIF) | 39.74% | 11,789 orders met both conditions |
| Quality incidents | 368 | Incident records in the supplied extract |
| Estimated scrap material value | $809,690.47 | Uses current unit cost and a USD reporting assumption; not audited loss |

**Data limitations:** 274 of 300 parts have missing shelf life; inventory consists of historical snapshots; and Baseline and Adjusted forecasts have zero shared Date–Site–Part keys, preventing a paired accuracy comparison. The purchase-order source has no explicit status field.

## Repository guide

| Location | Contents |
| --- | --- |
| [Python](Python/) | Analysis notebook, source and cleaned data, tests and analytical outputs |
| [SQL](SQL/) | SQL Server build, validation, warehouse diagram and documentation |
| [Power BI](Power%20BI/) | Power BI report, saved screenshots and usage guide |
| [docs](docs/) | Project planning, design, evidence, infographic, Final Project Presentation and user guidance |
| Project proposal, phases and timeline | Planning and DEPI project deliverables at repository root |

Keep the internal structure described in each folder's README. Add the files and folders before relying on the links above.

## Getting started

1. Follow the [Python instructions](Python/README.md) to create an environment, run the notebook and execute validation tests.
2. Follow the [SQL instructions](SQL/README.md) to configure cleaned CSV locations, build the warehouse and run validation.
3. Follow the [Power BI instructions](Power%20BI/README.md) to configure the SQL Server connection, refresh and reconcile report totals.

**SQL build caution:** the supplied build drops and recreates `SupplierPerformanceDW`. Use an isolated project database, check the target and inspect each batch for errors.

## Evidence and current status

The Python release reconciliation and OTIF boundary tests returned PASS in a local run on 3 December 2026. A saved SQL validation screenshot documents passing source-count and selected post-deployment checks. The team reported running Power BI; a dated refresh, filter test and user-acceptance sign-off should be recorded separately.


## Responsible publication

Confirm the right to publish source and derived data and check screenshots for identifying information before making this repository public. Do not commit passwords, tokens or other credentials.
