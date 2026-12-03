# System diagrams and applicability

These diagrams describe the supplied local analytics workflow, not a deployed web application. Confirm the not-applicable decisions with the instructor.

## Use cases

```mermaid
flowchart LR
    procurement["Procurement / executive"] --> overview["Filter supplier performance"]
    quality["Quality analyst"] --> incidents["Review incident and scrap measures"]
    planner["Inventory planner"] --> inventory["Review historical exposure"]
    analyst["Data analyst"] --> validation["Run and reconcile validation checks"]
    analyst --> forecast["Review forecast coverage by scenario"]
```

## Context and data flow

```mermaid
flowchart LR
    files["Four source CSVs"] --> python["Python: profile and clean"]
    python --> clean["Clean source CSVs"]
    clean --> staging["SQL staging"]
    staging --> audit["Load / quality audit"]
    staging --> warehouse["Dimensions and facts"]
    warehouse --> views["Reconciliation views"]
    warehouse --> bi["Power BI model and report"]
    bi --> reader["Analyst / decision maker"]
```

## Sequence and activity

```mermaid
sequenceDiagram
    actor Analyst
    participant Python
    participant SQL as SQL Server
    participant BI as Power BI
    Analyst->>Python: Run notebook and review QA
    Python-->>Analyst: Clean CSVs and reference outputs
    Analyst->>SQL: Configure paths and run build
    SQL-->>Analyst: Audit and reconciliation results
    Analyst->>BI: Configure source, refresh and filter
    BI-->>Analyst: Dashboard results for investigation
```

```mermaid
flowchart TD
    start([Start]) --> profile["Profile sources"] --> clean["Clean and retain source rows"]
    clean --> qa{"Check data quality"}
    qa -->|"Issue"| review["Review and correct source / rules"]
    review --> qa
    qa -->|"Pass"| load["Load dimensions and facts"]
    load --> reconcile["Reconcile totals"] --> dashboard["Review dashboard"] --> finish([End])
```

## Components and execution environment

The components are local CSVs, Python/Jupyter, SQL Server with staging/dw/audit/rpt schemas, and Power BI Desktop. SQL BULK INSERT paths must be accessible from the SQL Server host. No hosted endpoint, API, cloud deployment or CI/CD pipeline is evidenced.

## State and class diagrams

There is no implemented application object lifecycle or object-oriented domain model evidenced in the delivered notebook/warehouse. A state or class diagram would imply design details not established in the project. Treat these as not applicable pending instructor confirmation, rather than inventing them. Dashboard screenshots illustrate implemented UI; independent wireframes and accessibility acceptance are not evidenced.
