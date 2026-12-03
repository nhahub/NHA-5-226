# Project proposal, planning, and requirements

## Problem and objective

Aerospace supply-chain decisions require a consolidated view of supplier delivery, quality, historical inventory exposure, and forecast coverage. This project creates reproducible reference outputs, a governed SQL warehouse, and an interactive Power BI dashboard for analyzing those areas.

## Scope and stakeholders

Scope: four supplied datasets, 40 suppliers, six sites and 300 parts. The analytical audience includes users reviewing supplier performance, inventory exposure, quality and forecasting. Specific stakeholder names, sponsor and approval authority require team confirmation.

## Deliverables and planning

Deliverables: cleaned source CSVs and analysis notebook; SQL Server dimensional model, load and validation scripts; Power BI report; technical documentation; tests; one infographic. DEPI's guide lists phases for planning, literature review, requirements, analysis/design, implementation, and final presentation/testing. These are guideline phases, not evidence of the team's actual dates. Team must record actual milestones, owners, Gantt chart, resource allocation, and completed dates before submission.

## Team assignments

The proposal assigns Ziad Mahmoud Fathy and Mohamed Ahmed Mohsen to Python, Dina Mohamed Ashour and Aya Ehab AbdelTawab to SQL Server, and all four to Power BI. Ziad is listed for project coordination. These are planned assignments; team members should confirm actual contributions and reviewers.

## Requirements

Functional requirements inferred from existing implementation: ingest the four extracts; standardize fields while retaining source records; calculate supplier delivery, quality and inventory measures; validate key data; present interactive report pages; report forecast coverage by scenario.

Non-functional requirements proposed for team acceptance: reproducible local execution; validation errors visible before loading; documented dependencies and source paths; controlled access to data; clear metric definitions and limitations. Performance, accessibility, refresh frequency, recovery objectives and security requirements need stakeholder acceptance and have not been tested against formal targets.

User stories: a procurement analyst filters supplier delivery and reviews OTIF; a quality analyst identifies incidents and estimated scrap material value; an inventory analyst reviews historical exposure by part and site; an analyst reviews forecast error within a scenario.

## Risk register

| Risk | Effect | Control or next step |
|---|---|---|
| Missing shelf life for 274 of 300 parts | Shelf-life analysis is incomplete | Preserve NULL; obtain source values before using this metric |
| Baseline and Adjusted lack matched keys | Misleading accuracy comparison | Show results by scenario and disclose zero overlap |
| No PO cancellation/status field | Eligibility cannot be established for expanded data | Confirm handling of cancelled, open and split orders |
| Current part costs applied to historical incidents | Scrap value is an estimate | Label estimate and obtain effective-dated costs |
| Rebuild script drops the warehouse | Data loss if run on a shared database | Use a dedicated disposable database and backup |
| Publication rights unclear | Unauthorized disclosure | Confirm rights or use a private repository |

## Project KPIs

Analytical results: 29,666 orders, 13,098 on time (44.15%), 11,789 OTIF (39.74%), 368 incidents. These describe the supplied extract, not project-success targets. The team should agree and record separate project-success targets.

## Literature review and evaluation

The supplied Phases 1–3 document includes a literature review and references, including Ho et al. (2010), Abdolshah (2013), and the ASCM SCOR model. The user reports that the instructor approved the proposal idea; written feedback and the official grading criteria were not supplied. Record them when available without inventing evidence.
