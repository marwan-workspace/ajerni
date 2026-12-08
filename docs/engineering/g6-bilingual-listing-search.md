# Arabic and English listing search

Open **Search in your own words** in Browse listings, enter an Arabic or English phrase, and select **Suggest filters**. Review the suggestions in the regular search form. Select **Search** to request the results. Existing filters and a selected map radius remain intact. A price requires a rent or sale choice because the API compares different JOD fields for these purposes.

The baseline runs on-device. It recognizes a bounded Jordanian city and neighborhood vocabulary, supported amenities, Arabic and Persian numerals, and explicit JOD upper bounds, lower bounds, or ranges. The app sends ordinary typed listing filters to the existing public API. It does not send the search phrase to a model provider or store it in saved searches.

Arabic location names can use attached prepositions, such as بعمّان or بإربد. The interpreter handles common requests to rent and explicit Arabic maximum-price phrasing while preserving manual filters.

The repository test set compares the exact extracted fields on English, Arabic, and mixed-number phrases. It covers negotiable cases such as two cities, negative amenities, reversed or conflicting budgets, unsupported currencies, unstated price bounds, and explicit distance already selected by the user. The tests describe baseline behavior. They do not measure production search relevance or provider performance.

Known Arabic and English neighborhood aliases use the same public search key while the original owner-entered label remains unchanged. A spoken JOD amount without an explicit numeric bound prompts the user to review the budget. The neighborhood and city vocabularies remain bounded. Keep manual search available for unsupported locations, property types, and language patterns. Extend recorded fixtures before widening the parser or making effectiveness claims.
