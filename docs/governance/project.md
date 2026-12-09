# Ajerni Engineering Project

Use one organization project named **Ajerni Engineering**. Track requirements in the [traceability matrix](../requirements/traceability.md) and use one GitHub item per issue. The [seed CSV](project-backlog.csv) describes all 37 requirements and links eight backlog issues plus the governance issue. Several rows share an issue. Add each distinct issue URL once. Split grouped issues into smaller issues as their scope is ready for implementation.

| View | Layout and scope |
| --- | --- |
| Product backlog | Table with open items sorted by Priority, then Milestone. Show Module, Owner, Dependencies and requirement IDs. |
| Development | Board grouped by Status across Backlog, Ready, In progress, Review, Blocked and Done. A reviewed PR and accepted test evidence are needed for Done. |
| Workstreams | Table grouped by Module. Use owner filters for Marwan, Awni and Bushra. |
| Milestones | Roadmap using approved start and target date fields. Group by milestone and leave dates empty until the team agrees. |
| Risks and debt | Table filtered to security, CI, data stewardship and blocked items. Show the decision or owner responsible for the next action. |

Use GitHub's built-in Assignees and Milestone. Add single-select fields for Status, Priority and Module, and text fields for Owner, Requirements and Dependencies. A completed grouped issue means every requirement scoped into that issue is accepted. Link the PR and verification inside each issue.

Marwan owns backend, migrations, integration and release. Awni owns mobile and bilingual UX. Bushra owns acceptance, privacy, evaluation and graduation evidence. Use their authenticated GitHub accounts only when making actual assignments.

The five repository milestones and [issues #74–82](https://github.com/marwan-workspace/ajerni/issues) are live. The active CLI credentials lack GitHub Projects scope, so Project creation and item sync are pending. With organization-authorized Projects access, create the Project, add its issue URLs, set fields from the seed and verify each view before enabling automation. [GitHub Projects guide](https://docs.github.com/en/issues/planning-and-tracking-with-projects/learning-about-projects/about-projects)
