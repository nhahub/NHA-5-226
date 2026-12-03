# Final project presentation outline

The completed project-wide defense presentation is `presentation/Supplier_Performance_Final_Defense.pptx`. This file retains its outline and speaking sequence.

1. **Title and objective**: Supplier Performance Intelligence & Scorecard; aerospace supply-chain analytics.
2. **Problem and audience**: bring delivery, quality, historical inventory exposure and forecast coverage into one analytical view.
3. **Data**: 311,134 rows across parts, purchase orders, quality incidents and supply-chain history; 40 suppliers, 6 sites, 300 parts.
4. **Architecture**: CSV → Python → SQL Server warehouse → Power BI; refer to `02_System_Design_and_ERD.md`.
5. **Delivery**: 29,666 orders; 44.15% on time and 39.74% OTIF.
6. **Quality and inventory**: 368 quality incidents; inventory measures are historical exposure. Estimated scrap material value uses current part costs and USD assumption.
7. **Forecast**: report scenario coverage and WAPE separately; zero matched keys prevents paired comparison.
8. **Validation**: Python reconciliation and regression checks; SQL load/quality checks; supplied SQL screenshot reports PASS. Add actual Power BI refresh and user-acceptance evidence.
9. **Limitations and next steps**: missing shelf life, unavailable PO status and historical costs, permissions and actual stakeholder sign-off.
10. **Demo**: show unfiltered KPI reconciliation, supplier/site filtering and reset, then explain forecast limitation.
