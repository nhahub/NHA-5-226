# Test plan and evidence

| ID | Test | Expected outcome | Evidence/status |
|---|---|---|---|
| T01 | Count four source datasets | 300, 29,666, 368, 280,800 | `test_release_reconciliation.py` |
| T02 | Validate IDs and part references | Unique keys; no unknown part | Same test |
| T03 | Reconcile delivery by supplier | Counts match exported scorecard | Same test |
| T04 | Partial, exact, excess and late delivery; supplier coverage | Full receipt uses >=; OTIF also requires on-time; missing/extra suppliers fail | `test_delivery_boundaries.py` passed on 3 December 2026 |
| T05 | SQL staging and quality gates | Four row counts pass; no ERROR issues | User-supplied screenshot shows PASS and 274 informational missing shelf-life values |
| T06 | SQL orphan checks | No orphan in checked relationships | User-supplied SQL validation screenshot reports PASS; script does not independently enumerate every possible relationship |
| T07 | Power BI interactions and refresh | Filters work, refreshed KPIs reconcile | User reports successful run; formal recorded cases and refresh evidence to be added |
| T08 | Forecast interpretation | No claim of paired model superiority with zero overlap | Python `forecast_grain_overlap.csv` |

## Bug and resolution

The release reconciliation test used equality for full receipt. It now uses `received_qty >= ordered_qty`, consistent with documented business rules and SQL, and adds boundary cases. Supplier coverage is checked before merging, including missing and extra supplier regression cases. The current dataset contains no over-received orders, so the published baseline figures do not change. See `evidence/README.md`; do not mark unperformed tests as passed.

## Acceptance

Business-owner/user acceptance, performance, permissions and refresh validation need an actual reviewer and recorded outcome. No UAT sign-off was supplied.
