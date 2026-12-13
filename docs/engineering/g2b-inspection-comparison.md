# Compare check-in and check-out findings

From the inspection list for an agreement, open **Compare check-in and check-out**. Select a saved report of each type, then choose **Compare findings**. Use the inspection list’s pagination when a report is on a later page.

The app fetches both reports through the existing authenticated inspection detail route. It verifies the selected IDs, report types, and agreement, then groups the findings by room and item. Matching ignores case and whitespace differences. The comparison shows both conditions and notes for each match. A repeated room/item pair is shown as multiple findings for manual review. An unpaired observation is shown on its original side.

The view compares saved text findings. It uses the original reports and does not modify their findings, acknowledgments, or evidence.
